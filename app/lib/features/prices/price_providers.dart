import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/crops.dart';
import '../../core/locale.dart';
import '../auth/session.dart';
import '../pooling/pooling_providers.dart' show clockProvider;
import '../profile/location_service.dart';
import 'price_logic.dart';
import 'price_models.dart';
import 'price_repository.dart';

final priceCacheProvider = Provider<PriceCache>((ref) => PriceCache(ref.watch(sharedPrefsProvider)));

/// Ties a price query to the session's offline state: refetch when the connection
/// returns; tell the session when a fetch fell back to the offline cache.
Future<Cached<T>> trackOffline<T>(Ref ref, Future<Cached<T>> Function() load) async {
  ref.listen(sessionProvider.select((s) => s.offline), (was, now) {
    if (was == true && now == false) ref.invalidateSelf();
  });
  final r = await load();
  if (r.offline) Future.microtask(() => ref.read(sessionProvider.notifier).markOffline());
  return r;
}

/// Where distances are measured from: the profile location, else the phone's GPS
/// (asked once), else null (no distances, no radius filter).
final originProvider = FutureProvider<(double, double)?>((ref) async {
  final loc = ref.watch(sessionProvider.select((s) => (s.profile?.lat, s.profile?.lng)));
  if (loc.$1 != null && loc.$2 != null) return (loc.$1!, loc.$2!);
  final r = await ref.read(locationServiceProvider).current();
  if (r.outcome == LocationOutcome.ok && r.lat != null && r.lng != null) return (r.lat!, r.lng!);
  return null;
});

/// Crops in selector order: the farmer's crops first.
final cropOrderProvider = Provider<List<String>>((ref) {
  final mine = ref.watch(sessionProvider.select((s) => s.profile?.crops ?? const <String>[]));
  return orderedCrops(mine, kCrops);
});

/// Crop picked on the Mandis tab (null = first in [cropOrderProvider]).
class SelectedCrop extends Notifier<String?> {
  @override
  String? build() => null;
  void set(String crop) => state = crop;
}

final selectedCropProvider = NotifierProvider<SelectedCrop, String?>(SelectedCrop.new);

final currentCropProvider = Provider<String>(
    (ref) => ref.watch(selectedCropProvider) ?? ref.watch(cropOrderProvider).first);

/// Remembered variety for a crop (null = "All varieties").
final rememberedVarietyProvider = Provider.family<String?, String>((ref, crop) =>
    ref.watch(sessionProvider.select((s) => s.profile?.cropVarieties[crop])));

class SortChoice extends Notifier<PriceSort> {
  @override
  PriceSort build() => PriceSort.nearest;
  void set(PriceSort s) => state = s;
}

final priceSortProvider = NotifierProvider<SortChoice, PriceSort>(SortChoice.new);

/// Distance filter choices on the Mandis tab; null = all of AP + TS.
const kRadiusChoices = <int?>[50, 100, 150, 300, null];
const kDefaultRadiusKm = 150;

/// Radius sent to the database for "All AP+TS" (covers both states from anywhere in them).
const kAllRadiusKm = 2000.0;

/// Distance filter, remembered per user on this phone.
class RadiusChoice extends Notifier<int?> {
  String get _key => 'price_radius_km:${ref.read(sessionProvider).userId ?? '-'}';

  @override
  int? build() {
    ref.watch(sessionProvider.select((s) => s.userId));
    final v = ref.read(sharedPrefsProvider).getInt(_key);
    if (v == null) return kDefaultRadiusKm;
    return v == 0 ? null : (kRadiusChoices.contains(v) ? v : kDefaultRadiusKm);
  }

  Future<void> set(int? km) async {
    state = km;
    await ref.read(sharedPrefsProvider).setInt(_key, km ?? 0);
  }
}

final radiusProvider = NotifierProvider<RadiusChoice, int?>(RadiusChoice.new);

typedef CropRadius = ({String crop, int? radiusKm});

final varietiesProvider = FutureProvider.family<Cached<List<VarietyCount>>, CropRadius>((ref, q) async {
  final crop = q.crop;
  final o = await ref.watch(originProvider.future);
  return trackOffline(ref, () => ref.read(priceCacheProvider).load(
        key: PriceCache.key(['varieties', crop, q.radiusKm]),
        fetch: () => ref.read(priceRepositoryProvider).varieties(
            crop: crop, lat: o?.$1, lng: o?.$2, radiusKm: q.radiusKm?.toDouble() ?? kAllRadiusKm),
        encode: (v) => [for (final x in v) x.toJson()],
        decode: (j) => [for (final x in j as List) VarietyCount.fromJson(x as Map<String, dynamic>)],
        now: ref.read(clockProvider),
      ));
});

/// [radiusKm] null = all of AP + TS.
typedef PriceQuery = ({String crop, String? variety, int? radiusKm});

/// Latest prices near the farmer for a crop (+ variety; null = all varieties).
/// The database also returns mandis whose location is not verified (distance null).
final nearbyPricesProvider = FutureProvider.family<Cached<List<PriceRow>>, PriceQuery>((ref, q) async {
  final o = await ref.watch(originProvider.future);
  return trackOffline(ref, () => ref.read(priceCacheProvider).load(
        key: PriceCache.key(['nearby', q.crop, q.variety, q.radiusKm]),
        fetch: () => ref.read(priceRepositoryProvider).nearby(
              crop: q.crop,
              variety: q.variety,
              lat: o?.$1,
              lng: o?.$2,
              radiusKm: q.radiusKm?.toDouble() ?? kAllRadiusKm,
              limit: q.radiusKm == null ? 500 : 200,
            ),
        encode: (v) => [for (final r in v) r.toJson()],
        decode: (j) => [for (final x in j as List) PriceRow.fromJson(x as Map<String, dynamic>)],
        now: ref.read(clockProvider),
      ));
});

final mandiLatestProvider = FutureProvider.family<Cached<List<PriceRow>>, int>((ref, mandiId) {
  return trackOffline(ref, () => ref.read(priceCacheProvider).load(
        key: PriceCache.key(['mandi', mandiId]),
        fetch: () => ref.read(priceRepositoryProvider).mandiLatest(mandiId),
        encode: (v) => [for (final r in v) r.toJson()],
        decode: (j) => [for (final x in j as List) PriceRow.fromJson(x as Map<String, dynamic>)],
        now: ref.read(clockProvider),
      ));
});

typedef HistoryQuery = ({int mandiId, String crop, String? variety});

final historyProvider = FutureProvider.family<Cached<List<HistoryPoint>>, HistoryQuery>((ref, q) {
  return trackOffline(ref, () => ref.read(priceCacheProvider).load(
        // 'history2': since 011 one grade per day (older saved copies averaged grades)
        key: PriceCache.key(['history2', q.mandiId, q.crop, q.variety]),
        fetch: () =>
            ref.read(priceRepositoryProvider).history(mandiId: q.mandiId, crop: q.crop, variety: q.variety),
        encode: (v) => [for (final p in v) p.toJson()],
        decode: (j) => [for (final x in j as List) HistoryPoint.fromJson(x as Map<String, dynamic>)],
        now: ref.read(clockProvider),
      ));
});
