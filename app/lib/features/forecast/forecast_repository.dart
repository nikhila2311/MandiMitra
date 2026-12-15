import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../core/locale.dart';
import '../auth/session.dart';
import '../pooling/pooling_providers.dart' show clockProvider;
import '../prices/price_models.dart' show Cached;
import '../prices/price_providers.dart';
import '../prices/price_repository.dart';
import 'forecast_logic.dart';

/// Forecast reads (009_forecasts.sql `forecast_for`). Signed-in users only.
abstract class ForecastRepository {
  Future<List<HorizonForecast>> forecastFor({required int mandiId, required String crop, required String variety});

  /// made_on of the newest forecast ever written for this series (null = never).
  Future<DateTime?> lastForecastDate({required int mandiId, required String crop, required String variety});
}

class SupabaseForecastRepository implements ForecastRepository {
  SupabaseForecastRepository(this._db);
  final SupabaseClient _db;
  static const _timeout = Duration(seconds: 20);

  @override
  Future<List<HorizonForecast>> forecastFor({
    required int mandiId,
    required String crop,
    required String variety,
  }) async {
    final data = await _db
        .rpc('forecast_for', params: {'p_mandi_id': mandiId, 'p_crop': crop, 'p_variety': variety})
        .timeout(_timeout);
    return (data as List).cast<Map<String, dynamic>>().map(HorizonForecast.fromJson).toList();
  }

  @override
  Future<DateTime?> lastForecastDate({required int mandiId, required String crop, required String variety}) async {
    final data = await _db
        .from('forecasts')
        .select('made_on')
        .eq('mandi_id', mandiId)
        .eq('crop', crop)
        .eq('variety', variety)
        .order('made_on', ascending: false)
        .limit(1)
        .timeout(_timeout);
    final rows = (data as List).cast<Map<String, dynamic>>();
    return rows.isEmpty ? null : DateTime.parse(rows.first['made_on'] as String);
  }
}

/// Rows from forecast_for, plus (only when needed) the date of the last forecast
/// ever made (no row has one) and the recent price history (an interval had to be
/// widened: is the price flat?).
Future<ForecastBundle> fetchForecastBundle(ForecastRepository repo, PriceRepository prices, ForecastQuery q) async {
  final rows = await repo.forecastFor(mandiId: q.mandiId, crop: q.crop, variety: q.variety);
  DateTime? lastMadeOn;
  if (!rows.any((f) => f.usable) && rows.any((f) => f.metricsTier != ForecastTier.none)) {
    lastMadeOn = await repo.lastForecastDate(mandiId: q.mandiId, crop: q.crop, variety: q.variety);
  }
  double? steady;
  if (rows.any((f) => f.tooNarrow)) {
    try {
      final h = await prices.history(mandiId: q.mandiId, crop: q.crop, variety: q.variety, days: 30);
      steady = steadyPrice([for (final p in [...h]..sort((a, b) => a.date.compareTo(b.date))) p.modal]);
    } catch (_) {/* the note is optional */}
  }
  return ForecastBundle(rows: rows, lastMadeOn: lastMadeOn, steadyPrice: steady);
}

final forecastRepositoryProvider = Provider<ForecastRepository>(
  (ref) => SupabaseForecastRepository(Supabase.instance.client),
);

typedef ForecastQuery = ({int mandiId, String crop, String variety});

/// Latest forecast for a mandi + crop + variety; the last good answer is kept on
/// the phone (with its date) and shown when offline.
final forecastProvider = FutureProvider.family<Cached<ForecastBundle>, ForecastQuery>((ref, q) {
  return trackOffline(
    ref,
    () => ref
        .read(priceCacheProvider)
        .load(
          key: PriceCache.key(['forecast', q.mandiId, q.crop, q.variety]),
          fetch: () => fetchForecastBundle(ref.read(forecastRepositoryProvider), ref.read(priceRepositoryProvider), q),
          encode: (v) => v.toJson(),
          decode: ForecastBundle.fromJson,
          now: ref.read(clockProvider),
        ),
  );
});

/// Holding costs per crop, remembered per user on this phone. "I need the money
/// now" is one switch for all crops.
class HoldingCostsNotifier extends Notifier<HoldingCosts> {
  HoldingCostsNotifier(this.crop);
  final String crop;

  String get _uid => ref.read(sessionProvider).userId ?? '-';
  String get _storageKey => 'hold_storage:$_uid:$crop';
  String get _spoilKey => 'hold_spoil:$_uid:$crop';
  String get _moneyKey => 'hold_money_now:$_uid';

  @override
  HoldingCosts build() {
    ref.watch(sessionProvider.select((s) => s.userId));
    final sp = ref.read(sharedPrefsProvider);
    final d = HoldingCosts.defaultsFor(crop);
    return HoldingCosts(
      storagePerQDay: sp.getDouble(_storageKey) ?? d.storagePerQDay,
      spoilagePctPerDay: sp.getDouble(_spoilKey) ?? d.spoilagePctPerDay,
      needMoneyNow: sp.getBool(_moneyKey) ?? false,
    );
  }

  Future<void> set(HoldingCosts c) async {
    state = c;
    final sp = ref.read(sharedPrefsProvider);
    await sp.setDouble(_storageKey, c.storagePerQDay);
    await sp.setDouble(_spoilKey, c.spoilagePctPerDay);
    await sp.setBool(_moneyKey, c.needMoneyNow);
    // the money-now switch is shared: refresh the other crops' state
    for (final other in kHoldingCrops) {
      if (other != crop) ref.invalidate(holdingCostsProvider(other));
    }
  }

  Future<void> reset() async {
    final sp = ref.read(sharedPrefsProvider);
    await sp.remove(_storageKey);
    await sp.remove(_spoilKey);
    ref.invalidateSelf();
  }
}

const kHoldingCrops = ['red_chilli', 'cotton', 'paddy', 'groundnut', 'tomato', 'onion'];

final holdingCostsProvider = NotifierProvider.family<HoldingCostsNotifier, HoldingCosts, String>(
  HoldingCostsNotifier.new,
);
