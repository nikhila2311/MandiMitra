import 'package:flutter_test/flutter_test.dart';
import 'package:mandimitra/features/forecast/forecast_logic.dart';

HorizonForecast fc({
  int h = 3,
  double low = 1990,
  double mid = 2100,
  double high = 2200,
  double today = 2000,
  ForecastTier tier = ForecastTier.direction,
}) =>
    HorizonForecast(
        horizonDays: h, low: low, mid: mid, high: high, lastPrice: today, tier: tier,
        madeOn: DateTime(2026, 12, 6), lastPriceDate: DateTime(2026, 12, 6), metricsTier: tier);

/// storage ₹2/q/day + 0.05%/day of ₹2,000 (= ₹1) -> ₹3 per quintal per day
const cheap = HoldingCosts(storagePerQDay: 2, spoilagePctPerDay: 0.05);

void main() {
  group('holding cost maths', () {
    test('q × days × (storage + price × spoilage%)', () {
      const c = HoldingCosts(storagePerQDay: 2, spoilagePctPerDay: 3);
      expect(holdingCost(today: 2000, days: 5, quantityQ: 10, costs: c), 10 * 5 * (2 + 60));
      expect(holdingCost(today: 2000, days: 3, quantityQ: 10, costs: cheap), closeTo(90, 1e-9));
      expect(holdingCost(today: 2000, days: 0, quantityQ: 10, costs: c), 0);
      expect(holdingCost(today: 2000, days: 3, quantityQ: 0, costs: c), 0);
    });

    test('expected gain = (mid − today) × q − holding', () {
      expect(expectedGain(mid: 2100, today: 2000, days: 3, quantityQ: 10, costs: cheap), closeTo(910, 1e-9));
      expect(expectedGain(mid: 1950, today: 2000, days: 1, quantityQ: 2, costs: cheap), closeTo(-106, 1e-9));
    });

    test('perishables default to higher spoilage', () {
      for (final p in ['tomato', 'onion']) {
        for (final c in ['paddy', 'cotton', 'red_chilli', 'groundnut']) {
          expect(HoldingCosts.defaultsFor(p).spoilagePctPerDay, greaterThan(HoldingCosts.defaultsFor(c).spoilagePctPerDay));
        }
      }
      expect(kPerishableCrops, {'tomato', 'onion'});
      expect(HoldingCosts.defaultsFor('paddy').needMoneyNow, isFalse);
    });
  });

  group('verdict rules', () {
    test('waiting may help: gain > 0 and low >= today × 0.97', () {
      final v = verdictFor(fc(), cheap, quantityQ: 10);
      expect(v.verdict, SellVerdict.waitMayHelp);
      expect(v.gain, closeTo(910, 1e-9));
      expect(v.holding, closeTo(90, 1e-9));
    });

    test('low exactly at today × 0.97 still counts as "not far below"', () {
      expect(verdictFor(fc(low: 1940), cheap, quantityQ: 10).verdict, SellVerdict.waitMayHelp);
      expect(verdictFor(fc(low: 1939.99), cheap, quantityQ: 10).verdict, SellVerdict.uncertain);
    });

    test('selling now looks reasonable: gain <= 0', () {
      // mid +5 over 7 days costs 7 × 3 = 21 per quintal
      expect(verdictFor(fc(h: 7, mid: 2005, low: 1995), cheap, quantityQ: 10).verdict, SellVerdict.sellNowReasonable);
      // exactly zero gain -> sell now
      expect(verdictFor(fc(h: 3, mid: 2009, low: 1995), cheap, quantityQ: 10).verdict, SellVerdict.sellNowReasonable);
      // price expected to fall
      expect(verdictFor(fc(mid: 1950, low: 1900, high: 2050), cheap).verdict, SellVerdict.sellNowReasonable);
    });

    test('uncertain: gain > 0 but low end far below today', () {
      expect(verdictFor(fc(low: 1800, mid: 2100, high: 2400), cheap, quantityQ: 10).verdict, SellVerdict.uncertain);
    });

    test('higher holding cost flips "wait" to "sell now"', () {
      expect(verdictFor(fc(), cheap, quantityQ: 10).verdict, SellVerdict.waitMayHelp);
      final dear = cheap.copyWith(storagePerQDay: 40); // 3 days × (40 + 1) = 123 > 100 per q
      expect(verdictFor(fc(), dear, quantityQ: 10).verdict, SellVerdict.sellNowReasonable);
      final rotting = cheap.copyWith(spoilagePctPerDay: 2); // 3 × (2 + 40) = 126 > 100
      expect(verdictFor(fc(), rotting, quantityQ: 10).verdict, SellVerdict.sellNowReasonable);
    });

    test('"I need the money now" says sell now on direction rows, info kept', () {
      final money = cheap.copyWith(needMoneyNow: true);
      for (final f in [fc(), fc(low: 1800), fc(mid: 1950, low: 1900)]) {
        final v = verdictFor(f, money, quantityQ: 10);
        expect(v.verdict, SellVerdict.sellNow);
        expect(v.gain, isNotNull);
      }
    });

    test('range-only rows never get a verdict, even with "I need the money now"', () {
      final money = cheap.copyWith(needMoneyNow: true);
      for (final f in [fc(tier: ForecastTier.range), fc(tier: ForecastTier.range, mid: 1900, low: 1800)]) {
        expect(verdictFor(f, money, quantityQ: 10).verdict, SellVerdict.rangeOnly);
      }
      // headline with money-now: direction rows -> sell now; only range rows -> range only
      HorizonVerdict m(HorizonForecast f) => verdictFor(f, money, quantityQ: 10);
      expect(summaryVerdict([m(fc(h: 5, tier: ForecastTier.range)), m(fc(h: 1))])!.verdict, SellVerdict.sellNow);
      expect(summaryVerdict([m(fc(h: 5, tier: ForecastTier.range))])!.verdict, SellVerdict.rangeOnly);
    });

    test('range tier: likely range only, never a sell/wait verdict', () {
      expect(verdictFor(fc(tier: ForecastTier.range), cheap, quantityQ: 10).verdict, SellVerdict.rangeOnly);
      expect(verdictFor(fc(tier: ForecastTier.range, mid: 1900, low: 1800), cheap).verdict, SellVerdict.rangeOnly);
    });

    test('unpublished or missing -> no forecast (never a number), even with money-now', () {
      const missing = HorizonForecast(horizonDays: 1, metricsTier: ForecastTier.direction);
      expect(missing.usable, isFalse);
      for (final c in [cheap, cheap.copyWith(needMoneyNow: true)]) {
        expect(verdictFor(missing, c).verdict, SellVerdict.noForecast);
        expect(verdictFor(missing, c).gain, isNull);
        expect(verdictFor(fc(tier: ForecastTier.none), c).verdict, SellVerdict.noForecast);
      }
      // malformed (crossed) range is never shown
      expect(verdictFor(fc(low: 2200, mid: 2100, high: 2000), cheap).verdict, SellVerdict.noForecast);
    });

    test('per quintal when quantity unknown (same sign)', () {
      final v = verdictFor(fc(), cheap);
      expect(v.gain, closeTo(91, 1e-9));
      expect(v.verdict, SellVerdict.waitMayHelp);
    });
  });

  group('summary', () {
    HorizonVerdict v(HorizonForecast f, [HoldingCosts c = cheap]) => verdictFor(f, c, quantityQ: 10);

    test('largest "wait" gain wins', () {
      final s = summaryVerdict([v(fc(h: 1, mid: 2050)), v(fc(h: 3, mid: 2150)), v(fc(h: 5, low: 1800))]);
      expect(s!.verdict, SellVerdict.waitMayHelp);
      expect(s.forecast.horizonDays, 3);
    });

    test('no "wait": sell now (no clear benefit in waiting) beats uncertain; range only last; none -> null', () {
      // Kothabommali paddy: 1/3 days sell now, 5 days uncertain -> sell now reasonable
      expect(summaryVerdict([v(fc(h: 1, mid: 1950, low: 1900)), v(fc(h: 3, mid: 1990, low: 1900)), v(fc(h: 5, low: 1800))])!
          .verdict, SellVerdict.sellNowReasonable);
      expect(summaryVerdict([v(fc(h: 3, low: 1800)), v(fc(h: 5, tier: ForecastTier.range))])!.verdict,
          SellVerdict.uncertain);
      // a "wait" still wins over sell now
      expect(summaryVerdict([v(fc(h: 1, mid: 1950, low: 1900)), v(fc(h: 3))])!.verdict, SellVerdict.waitMayHelp);
      expect(summaryVerdict([v(fc(h: 1, tier: ForecastTier.range)), v(fc(h: 3, mid: 1950, low: 1900))])!.verdict,
          SellVerdict.sellNowReasonable);
      expect(summaryVerdict([v(fc(h: 1, tier: ForecastTier.range))])!.verdict, SellVerdict.rangeOnly);
      expect(summaryVerdict([v(const HorizonForecast(horizonDays: 1))]), isNull);
    });

    test('money-now headline', () {
      final money = cheap.copyWith(needMoneyNow: true);
      expect(summaryVerdict([v(fc(), money), v(fc(h: 5), money)])!.verdict, SellVerdict.sellNow);
    });
  });

  group('json', () {
    test('forecast_for row without a forecast -> tier none, metrics kept', () {
      final f = HorizonForecast.fromJson({
        'horizon_days': 3, 'made_on': null, 'low': null, 'mid': null, 'high': null, 'last_price': null,
        'last_price_date': null, 'tier': null, 'model_version': null, 'n': 7579, 'mae_model': 62.0,
        'mae_baseline': 66.0, 'improvement_pct': 5.8, 'hit_rate': 0.59, 'coverage': 0.85, 'avg_width_pct': 6.4,
        'metrics_tier': 'none', 'trained_at': '2026-12-06T10:00:00+00:00',
      });
      expect(f.tier, ForecastTier.none);
      expect(f.usable, isFalse);
      expect(f.maeModel, 62);
    });

    test('published row round-trips (offline cache)', () {
      final f = HorizonForecast.fromJson({
        'horizon_days': 1, 'made_on': '2026-12-06', 'low': 1950, 'mid': 2010.5, 'high': 2080, 'last_price': 2000,
        'last_price_date': '2026-12-05', 'tier': 'direction', 'model_version': 'v1', 'n': 100, 'mae_model': 53,
        'mae_baseline': 57, 'improvement_pct': 7, 'hit_rate': null, 'coverage': 0.86, 'avg_width_pct': 5.6,
        'metrics_tier': 'direction',
      });
      expect(f.usable, isTrue);
      expect(f.lastPriceDate, DateTime(2026, 12, 5));
      final back = HorizonForecast.fromJson(f.toJson());
      expect(back.toJson(), f.toJson());
      expect(back.tier, ForecastTier.direction);
    });
  });

  group('too-narrow intervals', () {
    HorizonForecast row({double low = 2441, double mid = 2441, double high = 2441, double? mae = 53}) => HorizonForecast(
        horizonDays: 1, low: low, mid: mid, high: high, lastPrice: 2441, tier: ForecastTier.direction,
        metricsTier: ForecastTier.direction, maeModel: mae);

    test('Pendurthi paddy ₹2,441–₹2,441 is shown as at least ± MAE/2 around the middle', () {
      final f = row();
      expect(f.tooNarrow, isTrue);
      final w = f.withMinWidth();
      expect(w.low, closeTo(2414.5, 1e-9));
      expect(w.high, closeTo(2467.5, 1e-9));
      expect(w.mid, 2441);
    });

    test('only the narrow side is widened; wide intervals are untouched', () {
      final one = row(low: 2400, mid: 2441, high: 2445).withMinWidth();
      expect(one.low, 2400);
      expect(one.high, closeTo(2467.5, 1e-9));
      final wide = row(low: 2380, mid: 2441, high: 2500);
      expect(wide.tooNarrow, isFalse);
      expect(identical(wide.withMinWidth(), wide), isTrue);
      expect(row(mae: null).withMinWidth().low, 2441); // no metrics -> unchanged
    });

    test('widened low feeds the verdict (no "wait" from a fake-tight floor)', () {
      // raw low 2040 -> "wait"; widened to ± ₹150 -> low 1890 < 0.97 × 2000 -> uncertain
      final f = HorizonForecast(horizonDays: 1, low: 2040, mid: 2040, high: 2040, lastPrice: 2000,
          tier: ForecastTier.direction, metricsTier: ForecastTier.direction, maeModel: 300);
      expect(verdictFor(f, cheap).verdict, SellVerdict.waitMayHelp);
      expect(verdictFor(f.withMinWidth(), cheap).verdict, SellVerdict.uncertain); // low 1890 < 1940
    });

    test('steady price: last 7 reports equal', () {
      expect(steadyPrice([2300, 2441, 2441, 2441, 2441, 2441, 2441, 2441]), 2441);
      expect(steadyPrice([2441, 2441, 2441, 2441, 2441, 2441]), isNull); // too few
      expect(steadyPrice([2441, 2441, 2441, 2450, 2441, 2441, 2441]), isNull);
    });
  });

  group('no forecast reason', () {
    const none = HorizonForecast(horizonDays: 1);
    const published = HorizonForecast(horizonDays: 3, metricsTier: ForecastTier.range);
    test('no variety > crop not reliable > out of date > not enough history', () {
      expect(noForecastReason(hasVariety: false, rows: [published]), NoForecastReason.noVariety);
      expect(noForecastReason(rows: [none, none]), NoForecastReason.notReliable);
      expect(noForecastReason(rows: const []), NoForecastReason.notReliable);
      // Kuber cotton: cotton is published (range), series never forecast
      expect(noForecastReason(rows: [none, published]), NoForecastReason.notEnoughHistory);
      expect(noForecastReason(rows: [none, published], lastMadeOn: DateTime(2026, 11, 20)), NoForecastReason.outOfDate);
    });
  });

  test('bundle round-trips; old cache (bare list) still reads', () {
    final b = ForecastBundle(rows: [fc(h: 1)], lastMadeOn: DateTime(2026, 11, 20), steadyPrice: 2441);
    final back = ForecastBundle.fromJson(b.toJson());
    expect(back.rows.single.toJson(), b.rows.single.toJson());
    expect(back.lastMadeOn, DateTime(2026, 11, 20));
    expect(back.steadyPrice, 2441);
    final old = ForecastBundle.fromJson([fc(h: 1).toJson()]);
    expect(old.rows.single.horizonDays, 1);
    expect(old.steadyPrice, isNull);
  });

  test('bar scale covers all lows, highs and today', () {
    final s = barScale([fc(low: 1900, high: 2300, today: 2000), fc(h: 5, low: 1950, high: 2400)])!;
    expect(s.$1, lessThan(1900));
    expect(s.$2, greaterThan(2400));
    expect(barScale([const HorizonForecast(horizonDays: 1)]), isNull);
  });
}
