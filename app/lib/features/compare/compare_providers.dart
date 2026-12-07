import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/locale.dart' show sharedPrefsProvider;
import '../auth/session.dart';
import '../pooling/pooling_providers.dart' show clockProvider;
import '../prices/price_models.dart';
import '../prices/price_providers.dart';
import '../prices/price_repository.dart';
import 'compare_logic.dart';
import 'compare_repository.dart';

/// Distance options on Compare (straight line); null = all of AP + TS.
const kCompareRadii = <int?>[200, 300, 500, null];
const kDefaultCompareRadiusKm = 200;

/// Variety chips on Compare come from at least this radius (shares the Mandis-tab cache).
const kCompareVarietyRadiusKm = 300;

/// Radius for the variety chips: the chosen distance, but never under 300 km.
int? compareVarietyRadius(int? radiusKm) =>
    radiusKm == null ? null : (radiusKm < kCompareVarietyRadiusKm ? kCompareVarietyRadiusKm : radiusKm);

/// The next larger distance option ("Compare farther mandis"); null when already All.
(int?,)? widerRadius(int? radiusKm) {
  if (radiusKm == null) return null;
  final i = kCompareRadii.indexOf(radiusKm);
  return i < 0 || i + 1 >= kCompareRadii.length ? (null,) : (kCompareRadii[i + 1],);
}

// ------------------------------------------------------------------ distance

/// Chosen distance, remembered per user on this phone (-1 stored = All AP+TS).
class CompareRadius extends Notifier<int?> {
  String get _key => 'compare_radius:${ref.read(sessionProvider).userId ?? '-'}';

  @override
  int? build() {
    ref.watch(sessionProvider.select((s) => s.userId));
    final v = ref.read(sharedPrefsProvider).getInt(_key);
    if (v == null) return kDefaultCompareRadiusKm;
    if (v < 0) return null;
    return kCompareRadii.contains(v) ? v : kDefaultCompareRadiusKm;
  }

  Future<void> set(int? km) async {
    state = km;
    await ref.read(sharedPrefsProvider).setInt(_key, km ?? -1);
  }
}

final compareRadiusProvider = NotifierProvider<CompareRadius, int?>(CompareRadius.new);

// ------------------------------------------------------------------ location

/// "Use current location" on Compare (not saved). null = profile location.
class CompareLocation extends Notifier<(double, double)?> {
  @override
  (double, double)? build() {
    ref.watch(sessionProvider.select((s) => s.userId));
    return null;
  }

  void set((double, double)? v) => state = v;
}

final compareLocationProvider = NotifierProvider<CompareLocation, (double, double)?>(CompareLocation.new);

/// Where the trip starts: the GPS point if chosen, else the profile (or phone) location.
final compareOriginProvider = FutureProvider<(double, double)?>((ref) async {
  final gps = ref.watch(compareLocationProvider);
  if (gps != null) return gps;
  return ref.watch(originProvider.future);
});

// ------------------------------------------------------------------ variety

/// Variety compared: the remembered one (shared with the Mandis tab), else the
/// most common nearby. Compare always uses one variety: prices of different
/// varieties are not comparable.
final compareVarietyProvider = FutureProvider.family<String?, String>((ref, crop) async {
  final remembered = ref.watch(rememberedVarietyProvider(crop));
  if (remembered != null) return remembered;
  final radius = compareVarietyRadius(ref.watch(compareRadiusProvider));
  try {
    final v = await ref.watch(varietiesProvider((crop: crop, radiusKm: radius)).future);
    return v.value.isEmpty ? null : v.value.first.variety;
  } catch (_) {
    return null;
  }
});

// ------------------------------------------------------------------ quantity

/// Quantity box text, saved per user on this phone.
class CompareQuantity extends Notifier<String> {
  String get _key => 'compare_qty:${ref.read(sessionProvider).userId ?? '-'}';

  @override
  String build() {
    ref.watch(sessionProvider.select((s) => s.userId));
    return ref.read(sharedPrefsProvider).getString(_key) ?? '';
  }

  Future<void> set(String v) async {
    state = v;
    await ref.read(sharedPrefsProvider).setString(_key, v);
  }
}

final compareQuantityProvider = NotifierProvider<CompareQuantity, String>(CompareQuantity.new);

// ------------------------------------------------------------------ defaults

final vehicleTypesProvider = FutureProvider<Cached<List<VehicleType>>>((ref) {
  return trackOffline(ref, () => ref.read(priceCacheProvider).load(
        key: PriceCache.key(['vehicle_types']),
        fetch: () => ref.read(compareRepositoryProvider).vehicles(),
        encode: (v) => [for (final x in v) x.toJson()],
        decode: (j) => [for (final x in j as List) VehicleType.fromJson(x as Map<String, dynamic>)],
        now: ref.read(clockProvider),
      ));
});

/// Defaults for the farmer's state and this crop (placeholders until field data).
final costDefaultsProvider = FutureProvider.family<Cached<CostSettings>, String>((ref, crop) {
  final st = ref.watch(sessionProvider.select((s) => s.profile?.state ?? ''));
  final state = st.isEmpty ? 'Andhra Pradesh' : st;
  return trackOffline(ref, () => ref.read(priceCacheProvider).load(
        key: PriceCache.key(['cost_defaults', state, crop]),
        fetch: () => ref.read(compareRepositoryProvider).costDefaults(state: state, crop: crop),
        encode: (v) => v.toJson(),
        decode: (j) => CostSettings.fromJson(j as Map<String, dynamic>),
        now: ref.read(clockProvider),
      ));
});

// ------------------------------------------------------------------ farmer's settings

enum TransportMode { own, fixed, shared }

/// The farmer's transport choice + cost edits, read from profile.costOverrides.
class CompareSettings {
  const CompareSettings(this.overrides);
  final Map<String, Object?> overrides;

  TransportMode get mode => TransportMode.values.firstWhere(
      (m) => m.name == overrides['transport_mode'], orElse: () => TransportMode.own);

  String? get vehicleCode => overrides['vehicle'] as String?;

  int? get fixedRs => (overrides['fixed_transport_rs'] as num?)?.round();

  /// Shared truck: everyone's load together (null = the vehicle full).
  double? get sharedTotalQ {
    final v = overrides['shared_total_q'];
    return v is num && v > 0 ? v.toDouble() : null;
  }

  static String rateKey(String vehicleCode) => 'rate_per_km:$vehicleCode';

  /// The chosen vehicle (default: the first) with the farmer's rate/km if set.
  VehicleType? vehicle(List<VehicleType> all) {
    if (all.isEmpty) return null;
    final v = all.firstWhere((x) => x.code == vehicleCode, orElse: () => all.first);
    final r = overrides[rateKey(v.code)];
    return r is num && r >= 0 ? v.withRate(r.toDouble()) : v;
  }

  CostSettings costs(CostSettings defaults) => defaults.withOverrides(Map<String, dynamic>.from(overrides));

  /// null when the choice is incomplete (no vehicles, or no fixed cost typed).
  Transport? transport(List<VehicleType> all) {
    switch (mode) {
      case TransportMode.fixed:
        final rs = fixedRs;
        return rs == null || rs < 0 ? null : FixedTransport(rs);
      case TransportMode.own:
        final v = vehicle(all);
        return v == null ? null : OwnVehicle(v);
      case TransportMode.shared:
        final v = vehicle(all);
        return v == null ? null : SharedTruck(v, totalLoadQ: sharedTotalQ);
    }
  }

  CompareSettings copyWith(Map<String, Object?> changes) {
    final m = {...overrides, ...changes}..removeWhere((_, v) => v == null);
    return CompareSettings(m);
  }

  /// Back to the defaults for costs and rates (transport choice is kept).
  CompareSettings resetCosts() => CompareSettings({
        for (final e in overrides.entries)
          if (!CostSettings.keys.contains(e.key) && !e.key.startsWith('rate_per_km:')) e.key: e.value,
      });
}

final compareSettingsProvider = Provider<CompareSettings>((ref) =>
    CompareSettings(ref.watch(sessionProvider.select((s) => s.profile?.costOverrides ?? const {}))));

// ------------------------------------------------------------------ quotes

/// Driver quotes per mandi ("I have a quote for this mandi"). Kept for this
/// session only (not saved), cleared on sign-out.
class CompareQuotes extends Notifier<Map<int, QuotedTransport>> {
  @override
  Map<int, QuotedTransport> build() {
    ref.watch(sessionProvider.select((s) => s.userId));
    return const {};
  }

  void set(int mandiId, QuotedTransport? q) {
    final m = {...state};
    if (q == null) {
      m.remove(mandiId);
    } else {
      m[mandiId] = q;
    }
    state = Map.unmodifiable(m);
  }
}

final compareQuotesProvider = NotifierProvider<CompareQuotes, Map<int, QuotedTransport>>(CompareQuotes.new);

// ------------------------------------------------------------------ candidates

class CompareData {
  const CompareData({required this.candidates, required this.noRecent});
  final List<Candidate> candidates;
  final List<NoRecentPrice> noRecent;

  Map<String, dynamic> toJson() => {
        'candidates': [for (final c in candidates) c.toJson()],
        'no_recent': [for (final n in noRecent) n.toJson()],
      };

  factory CompareData.fromJson(Map<String, dynamic> j) => CompareData(
        candidates: [for (final c in j['candidates'] as List) Candidate.fromJson(c as Map<String, dynamic>)],
        noRecent: [for (final n in (j['no_recent'] as List?) ?? const []) NoRecentPrice.fromJson(n as Map<String, dynamic>)],
      );
}

/// [radiusKm] null = all of AP + TS.
typedef CompareQuery = ({String crop, String variety, double lat, double lng, int? radiusKm});

double _km(int? radiusKm) => radiusKm?.toDouble() ?? kAllRadiusKm;

/// Candidate mandis with road distances. Road distances the database has not
/// cached yet come from the road-distances Edge Function; if that fails they stay
/// unknown and the app uses straight line x 1.3 ("approx."). The last result per
/// crop + variety is kept on the phone (with its distances) for offline use.
final compareDataProvider = FutureProvider.family<Cached<CompareData>, CompareQuery>((ref, q) {
  return trackOffline(ref, () => ref.read(priceCacheProvider).load(
        key: PriceCache.key(['compare', q.crop, q.variety, q.radiusKm]),
        fetch: () => fetchCompareData(ref.read(compareRepositoryProvider), q),
        encode: (v) => v.toJson(),
        decode: (j) => CompareData.fromJson(j as Map<String, dynamic>),
        now: ref.read(clockProvider),
      ));
});

Future<CompareData> fetchCompareData(CompareRepository repo, CompareQuery q) async {
  var cands = await repo.candidates(
      lat: q.lat, lng: q.lng, crop: q.crop, variety: q.variety, radiusKm: _km(q.radiusKm));
  final missing = [for (final c in cands) if (c.roadKm == null) c.mandiId];
  if (missing.isNotEmpty) {
    try {
      final road = {
        for (final r in await repo.roadDistances(lat: q.lat, lng: q.lng, mandiIds: missing)) r.mandiId: r,
      };
      cands = [
        for (final c in cands)
          if (road[c.mandiId]?.km != null)
            c.withRoad(road[c.mandiId]!.km, road[c.mandiId]!.minutes,
                estimated: road[c.mandiId]!.provider == 'estimate')
          else
            c,
      ];
    } catch (_) {/* distances stay "approx." */}
  }
  List<NoRecentPrice> noRecent;
  try {
    noRecent = await repo.noRecent(
        lat: q.lat, lng: q.lng, crop: q.crop, variety: q.variety, radiusKm: _km(q.radiusKm));
  } catch (_) {
    noRecent = const [];
  }
  return CompareData(candidates: cands, noRecent: noRecent);
}
