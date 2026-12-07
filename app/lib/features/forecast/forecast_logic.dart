/// "Sell now or wait?" - pure logic (unit-tested). Estimates only, never advice.
library;

// ------------------------------------------------------------------ data

/// 'direction' -> range + sell/wait verdict; 'range' -> likely range only (no verdict);
/// 'none' -> "No reliable forecast" (crop x horizon failed the backtest gate).
enum ForecastTier { direction, range, none }

ForecastTier tierFrom(Object? s) => switch (s) {
  'direction' => ForecastTier.direction,
  'range' => ForecastTier.range,
  _ => ForecastTier.none,
};

DateTime? _date(Object? v) => v == null ? null : DateTime.parse(v as String);
double? _num(Object? v) => v == null ? null : (v as num).toDouble();

/// One row of `forecast_for` (009_forecasts.sql): a horizon's forecast (when
/// published and recent) plus the crop's backtest metrics for that horizon.
class HorizonForecast {
  const HorizonForecast({
    required this.horizonDays,
    this.madeOn,
    this.low,
    this.mid,
    this.high,
    this.lastPrice,
    this.lastPriceDate,
    this.tier = ForecastTier.none,
    this.modelVersion,
    this.n,
    this.maeModel,
    this.maeBaseline,
    this.improvementPct,
    this.hitRate,
    this.coverage,
    this.avgWidthPct,
    this.metricsTier = ForecastTier.none,
  });

  final int horizonDays;
  final DateTime? madeOn;
  final double? low, mid, high, lastPrice;
  final DateTime? lastPriceDate;

  /// Effective tier: none unless a published forecast exists for this horizon.
  final ForecastTier tier;
  final String? modelVersion;
  final int? n;
  final double? maeModel, maeBaseline, improvementPct, hitRate, coverage, avgWidthPct;
  final ForecastTier metricsTier;

  /// A number we may show: published, with all values present and ordered.
  bool get usable =>
      tier != ForecastTier.none &&
      low != null &&
      mid != null &&
      high != null &&
      lastPrice != null &&
      lastPrice! > 0 &&
      low! <= mid! &&
      mid! <= high!;

  /// The interval shown and used for verdicts: never narrower than ± half the
  /// crop × horizon typical error (MAE), so a flat series can't show "₹2,441–₹2,441".
  HorizonForecast withMinWidth() {
    if (!usable || maeModel == null || maeModel! <= 0) return this;
    final half = maeModel! / 2;
    final lo = low! < mid! - half ? low! : mid! - half;
    final hi = high! > mid! + half ? high! : mid! + half;
    if (lo == low && hi == high) return this;
    return HorizonForecast(
      horizonDays: horizonDays, madeOn: madeOn, low: lo, mid: mid, high: hi, lastPrice: lastPrice,
      lastPriceDate: lastPriceDate, tier: tier, modelVersion: modelVersion, n: n, maeModel: maeModel,
      maeBaseline: maeBaseline, improvementPct: improvementPct, hitRate: hitRate, coverage: coverage,
      avgWidthPct: avgWidthPct, metricsTier: metricsTier,
    );
  }

  /// The model's own interval is narrower than the typical error (widened when shown).
  bool get tooNarrow => usable && maeModel != null && maeModel! > 0 && (high! - low!) < maeModel!;

  factory HorizonForecast.fromJson(Map<String, dynamic> j) {
    final hasForecast = j['mid'] != null;
    return HorizonForecast(
      horizonDays: (j['horizon_days'] as num).toInt(),
      madeOn: _date(j['made_on']),
      low: _num(j['low']),
      mid: _num(j['mid']),
      high: _num(j['high']),
      lastPrice: _num(j['last_price']),
      lastPriceDate: _date(j['last_price_date']),
      tier: hasForecast ? tierFrom(j['tier']) : ForecastTier.none,
      modelVersion: j['model_version'] as String?,
      n: (j['n'] as num?)?.toInt(),
      maeModel: _num(j['mae_model']),
      maeBaseline: _num(j['mae_baseline']),
      improvementPct: _num(j['improvement_pct']),
      hitRate: _num(j['hit_rate']),
      coverage: _num(j['coverage']),
      avgWidthPct: _num(j['avg_width_pct']),
      metricsTier: tierFrom(j['metrics_tier']),
    );
  }

  String? _day(DateTime? d) => d == null
      ? null
      : '${d.year.toString().padLeft(4, '0')}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

  Map<String, dynamic> toJson() => {
    'horizon_days': horizonDays,
    'made_on': _day(madeOn),
    'low': low,
    'mid': mid,
    'high': high,
    'last_price': lastPrice,
    'last_price_date': _day(lastPriceDate),
    'tier': tier == ForecastTier.none ? null : tier.name,
    'model_version': modelVersion,
    'n': n,
    'mae_model': maeModel,
    'mae_baseline': maeBaseline,
    'improvement_pct': improvementPct,
    'hit_rate': hitRate,
    'coverage': coverage,
    'avg_width_pct': avgWidthPct,
    'metrics_tier': metricsTier.name,
  };
}

/// What the card shows for one mandi + crop + variety: the 4 horizon rows, plus
/// what's needed to explain a missing forecast and a flat price.
class ForecastBundle {
  const ForecastBundle({required this.rows, this.lastMadeOn, this.steadyPrice});
  final List<HorizonForecast> rows;

  /// Newest forecast ever made for this series (any age); null = never forecast.
  /// Only looked up when no row has a forecast.
  final DateTime? lastMadeOn;

  /// Same modal on the last [kSteadyReports] reports -> that price.
  final double? steadyPrice;

  Map<String, dynamic> toJson() => {
    'rows': [for (final f in rows) f.toJson()],
    'last_made_on': lastMadeOn?.toIso8601String().substring(0, 10),
    'steady_price': steadyPrice,
  };

  /// Also reads the older cache format (a bare list of rows).
  factory ForecastBundle.fromJson(Object? j) {
    if (j is List) return ForecastBundle(rows: [for (final x in j) HorizonForecast.fromJson(x as Map<String, dynamic>)]);
    final m = j as Map<String, dynamic>;
    return ForecastBundle(
      rows: [for (final x in m['rows'] as List) HorizonForecast.fromJson(x as Map<String, dynamic>)],
      lastMadeOn: _date(m['last_made_on']),
      steadyPrice: _num(m['steady_price']),
    );
  }
}

/// "Steady" = this many most recent reports, all with the same modal price.
const kSteadyReports = 7;

/// [modals] newest last (one per report day). -> the price if the last
/// [kSteadyReports] are all equal, else null.
double? steadyPrice(List<double> modals) {
  if (modals.length < kSteadyReports) return null;
  final last = modals.sublist(modals.length - kSteadyReports);
  return last.every((m) => m == last.first) ? last.first : null;
}

/// Why the card says "No reliable forecast".
enum NoForecastReason {
  /// no variety known for this crop at this mandi
  noVariety,

  /// every horizon of this crop failed the backtest (tier none)
  notReliable,

  /// the crop is published but this series was never forecast (too few reports)
  notEnoughHistory,

  /// it was forecast before, but not in the last few days (mandi stopped reporting)
  outOfDate,
}

NoForecastReason noForecastReason({bool hasVariety = true, List<HorizonForecast> rows = const [], DateTime? lastMadeOn}) {
  if (!hasVariety) return NoForecastReason.noVariety;
  if (rows.every((f) => f.metricsTier == ForecastTier.none)) return NoForecastReason.notReliable;
  if (lastMadeOn != null) return NoForecastReason.outOfDate;
  return NoForecastReason.notEnoughHistory;
}

// ------------------------------------------------------------------ holding costs

/// Placeholder defaults (rough guesses; the farmer edits them).
/// Storage ₹ per quintal per day (godown rent, interest on money not received).
const kDefaultStoragePerQDay = <String, double>{
  'tomato': 5,
  'onion': 3,
  'red_chilli': 3,
  'cotton': 2,
  'paddy': 2,
  'groundnut': 2,
};

/// Spoilage / weight loss, % of the crop's value per day. Higher for perishables.
const kDefaultSpoilagePctPerDay = <String, double>{
  'tomato': 3.0,
  'onion': 0.5,
  'red_chilli': 0.1,
  'cotton': 0.05,
  'paddy': 0.05,
  'groundnut': 0.1,
};

/// Crops that rot fast: the card shows an extra spoilage warning.
const kPerishableCrops = {'tomato', 'onion'};

class HoldingCosts {
  const HoldingCosts({required this.storagePerQDay, required this.spoilagePctPerDay, this.needMoneyNow = false});

  factory HoldingCosts.defaultsFor(String crop) => HoldingCosts(
    storagePerQDay: kDefaultStoragePerQDay[crop] ?? 2,
    spoilagePctPerDay: kDefaultSpoilagePctPerDay[crop] ?? 0.1,
  );

  final double storagePerQDay;
  final double spoilagePctPerDay;
  final bool needMoneyNow;

  HoldingCosts copyWith({double? storagePerQDay, double? spoilagePctPerDay, bool? needMoneyNow}) => HoldingCosts(
    storagePerQDay: storagePerQDay ?? this.storagePerQDay,
    spoilagePctPerDay: spoilagePctPerDay ?? this.spoilagePctPerDay,
    needMoneyNow: needMoneyNow ?? this.needMoneyNow,
  );

  @override
  bool operator ==(Object other) =>
      other is HoldingCosts &&
      other.storagePerQDay == storagePerQDay &&
      other.spoilagePctPerDay == spoilagePctPerDay &&
      other.needMoneyNow == needMoneyNow;

  @override
  int get hashCode => Object.hash(storagePerQDay, spoilagePctPerDay, needMoneyNow);
}

/// Cost of keeping [quantityQ] quintals for [days] days:
/// q × days × (storage ₹/q/day + today's price × spoilage %/day).
double holdingCost({required double today, required int days, required double quantityQ, required HoldingCosts costs}) {
  if (days <= 0 || quantityQ <= 0) return 0;
  return quantityQ * days * (costs.storagePerQDay + today * costs.spoilagePctPerDay / 100);
}

/// (mid − today) × quantity − holding cost.
double expectedGain({
  required double mid,
  required double today,
  required int days,
  required double quantityQ,
  required HoldingCosts costs,
}) => (mid - today) * quantityQ - holdingCost(today: today, days: days, quantityQ: quantityQ, costs: costs);

// ------------------------------------------------------------------ verdicts

/// The low end may be at most this far below today for "waiting may help".
const kLowFloorFactor = 0.97;

enum SellVerdict {
  /// expected gain > 0 and low >= today × 0.97
  waitMayHelp,

  /// expected gain <= 0
  sellNowReasonable,

  /// gain > 0 but the low end is well below today
  uncertain,

  /// "I need the money now" is on
  sellNow,

  /// 'range' tier: likely range only, no clear up or down trend
  rangeOnly,

  /// unpublished / no forecast
  noForecast,
}

class HorizonVerdict {
  const HorizonVerdict(this.forecast, this.verdict, {this.gain, this.holding});
  final HorizonForecast forecast;
  final SellVerdict verdict;

  /// Expected gain for the quantity (or per quintal); null without a usable forecast.
  final double? gain;
  final double? holding;
}

/// Verdict for one horizon. [quantityQ] null = per quintal (the sign of the gain
/// doesn't depend on quantity, only the amount shown).
HorizonVerdict verdictFor(HorizonForecast f, HoldingCosts costs, {double? quantityQ}) {
  if (!f.usable) return HorizonVerdict(f, SellVerdict.noForecast);
  final q = quantityQ != null && quantityQ > 0 ? quantityQ : 1.0;
  final today = f.lastPrice!;
  final hold = holdingCost(today: today, days: f.horizonDays, quantityQ: q, costs: costs);
  final gain = (f.mid! - today) * q - hold;
  final SellVerdict v;
  // range tier never gets a verdict, not even "sell now" for "I need the money now"
  if (f.tier == ForecastTier.range) {
    v = SellVerdict.rangeOnly;
  } else if (costs.needMoneyNow) {
    v = SellVerdict.sellNow;
  } else if (gain <= 0) {
    v = SellVerdict.sellNowReasonable;
  } else if (f.low! >= today * kLowFloorFactor) {
    v = SellVerdict.waitMayHelp;
  } else {
    v = SellVerdict.uncertain;
  }
  return HorizonVerdict(f, v, gain: gain, holding: hold);
}

/// The card's headline from the per-horizon verdicts:
/// money now > best "wait" (largest gain) > sell now reasonable ("no clear benefit in
/// waiting") > uncertain > range only > none.
HorizonVerdict? summaryVerdict(List<HorizonVerdict> vs) {
  final usable = vs.where((v) => v.verdict != SellVerdict.noForecast).toList();
  if (usable.isEmpty) return null;
  HorizonVerdict? first(SellVerdict s) {
    for (final v in usable) {
      if (v.verdict == s) return v;
    }
    return null;
  }

  final money = first(SellVerdict.sellNow);
  if (money != null) return money;
  final waits = usable.where((v) => v.verdict == SellVerdict.waitMayHelp).toList()
    ..sort((a, b) => b.gain!.compareTo(a.gain!));
  if (waits.isNotEmpty) return waits.first;
  return first(SellVerdict.sellNowReasonable) ?? first(SellVerdict.uncertain) ?? first(SellVerdict.rangeOnly);
}

/// Shared scale for the range bars: min/max over all usable lows, highs and today.
(double, double)? barScale(List<HorizonForecast> fs) {
  final vals = <double>[
    for (final f in fs.where((f) => f.usable)) ...[f.low!, f.high!, f.lastPrice!],
  ];
  if (vals.isEmpty) return null;
  var lo = vals.reduce((a, b) => a < b ? a : b), hi = vals.reduce((a, b) => a > b ? a : b);
  if (hi - lo < 1) {
    lo -= 1;
    hi += 1;
  }
  final pad = (hi - lo) * 0.05;
  return (lo - pad, hi + pad);
}
