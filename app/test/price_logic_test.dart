import 'package:flutter_test/flutter_test.dart';
import 'package:mandimitra/features/prices/price_logic.dart';
import 'package:mandimitra/features/prices/price_models.dart';

import 'helpers.dart';

void main() {
  group('Indian number format', () {
    test('rupees with lakh grouping', () {
      expect(formatRupees(27500), '₹27,500');
      expect(formatRupees(125000), '₹1,25,000');
      expect(formatRupees(15500), '₹15,500');
      expect(formatRupees(999), '₹999');
      expect(formatRupees(1000), '₹1,000');
      expect(formatRupees(0), '₹0');
      expect(formatRupees(10000000), '₹1,00,00,000');
      expect(formatRupees(27499.6), '₹27,500'); // rounds to whole rupees
      expect(formatIndian(-125000), '-1,25,000');
    });

    test('range text', () {
      expect(formatRange(15500, 27500), '₹15,500 – ₹27,500');
      expect(formatRange(27500, 27500), '₹27,500');
    });

    test('day and timestamp', () {
      expect(formatDay(DateTime(2026, 12, 4)), '04-12-2026');
      expect(formatStamp(DateTime(2026, 12, 5, 18, 5)), '18:05, 05-12-2026');
    });
  });

  group('freshness', () {
    final now = DateTime(2026, 12, 6, 21, 30);
    test('today / yesterday / n days old', () {
      expect(Freshness.of(DateTime(2026, 12, 6), now).kind, FreshnessKind.today);
      expect(Freshness.of(DateTime(2026, 12, 5), now).kind, FreshnessKind.yesterday);
      final f = Freshness.of(DateTime(2026, 12, 4), now);
      expect((f.kind, f.days), (FreshnessKind.daysOld, 2));
    });

    test('stale only when older than 7 days', () {
      expect(Freshness.of(DateTime(2026, 11, 29), now).stale, isFalse); // 7 days
      expect(Freshness.of(DateTime(2026, 11, 28), now).stale, isTrue); // 8 days
    });

    test('future date (clock skew) counts as today; month boundary', () {
      expect(daysOld(DateTime(2026, 12, 7), now), 0);
      expect(daysOld(DateTime(2026, 11, 30), DateTime(2026, 12, 1, 0, 5)), 1);
    });
  });

  group('sorting', () {
    final d = DateTime(2026, 12, 4);
    final near = priceRow(mandiId: 1, mandi: 'Near', date: d, modal: 20000, km: 5);
    final mid = priceRow(mandiId: 2, mandi: 'Mid', date: d, modal: 30000, km: 40);
    final far = priceRow(mandiId: 3, mandi: 'Far', date: d, modal: 25000, km: 90);
    final unknown = priceRow(mandiId: 4, mandi: 'Unknown', date: d, modal: 99000, km: null);

    test('nearest: distance ascending, unverified last', () {
      expect(sortRows([unknown, far, near, mid], PriceSort.nearest).map((r) => r.mandiName),
          ['Near', 'Mid', 'Far', 'Unknown']);
    });

    test('highest price: modal descending, unverified still last', () {
      expect(sortRows([near, unknown, far, mid], PriceSort.highestPrice).map((r) => r.mandiName),
          ['Mid', 'Far', 'Near', 'Unknown']);
    });
  });

  group('"All varieties" grouping', () {
    final d = DateTime(2026, 12, 4);
    final rows = [
      priceRow(mandiId: 1, mandi: 'Guntur', variety: 'Red', modal: 27500, date: d, km: 2),
      priceRow(mandiId: 1, mandi: 'Guntur', variety: 'White', modal: 15500, date: d, km: 2),
      priceRow(mandiId: 1, mandi: 'Guntur', variety: 'Red', grade: 'Non-FAQ', modal: 21000, date: d, km: 2),
      priceRow(mandiId: 1, mandi: 'Guntur', variety: 'Guntur', modal: 27000, date: d, km: 2),
      priceRow(mandiId: 1, mandi: 'Guntur', variety: 'Red Top', modal: 25500, date: d, km: 2),
      priceRow(mandiId: 1, mandi: 'Guntur', variety: '1st Sort', modal: 20000, date: d, km: 2),
      priceRow(mandiId: 2, mandi: 'Khammam', variety: 'Red', modal: 29000, date: d, km: 180),
    ];

    test('one group per mandi with range and variety count', () {
      final g = groupByMandi(rows, PriceSort.nearest);
      expect(g.map((x) => x.first.mandiName), ['Guntur', 'Khammam']);
      expect(g[0].rangeText, '₹15,500 – ₹27,500');
      expect(g[0].varietyCount, 5); // Red counted once across grades
      expect(g[0].rows.first.modalPrice, 27500); // highest first
      expect(g[1].rangeText, '₹29,000');
    });

    test('highest-price sort orders groups by their top price', () {
      expect(groupByMandi(rows, PriceSort.highestPrice).map((x) => x.first.mandiName), ['Khammam', 'Guntur']);
    });
  });

  test('home summary: nearest and best within 100 km, unverified ignored', () {
    final d = DateTime(2026, 12, 4);
    final s = summarize([
      priceRow(mandiId: 1, mandi: 'Guntur', modal: 27500, date: d, km: 2),
      priceRow(mandiId: 2, mandi: 'Vijayawada', modal: 28000, date: d, km: 55),
      priceRow(mandiId: 3, mandi: 'Khammam', modal: 30000, date: d, km: 120),
      priceRow(mandiId: 4, mandi: 'Unverified', modal: 40000, date: d, km: null),
    ]);
    expect(s.nearest!.mandiName, 'Guntur');
    expect(s.best!.mandiName, 'Vijayawada');
    expect(summarize(const <PriceRow>[]).nearest, isNull);
  });

  test('chart crop: the farmer crop if it has data here, else most recent crop here', () {
    final rows = [
      priceRow(crop: 'red_chilli', date: DateTime(2026, 12, 4)),
      priceRow(crop: 'cotton', variety: 'Bunny', date: DateTime(2026, 12, 5)),
    ];
    expect(pickChartCrop(rows, 'red_chilli'), 'red_chilli');
    expect(pickChartCrop(rows, 'paddy'), 'cotton'); // no paddy here -> newest data
    expect(pickChartCrop(const [], 'paddy'), 'paddy'); // nothing at all -> keep (empty message)
  });

  test('crop order: profile crops first', () {
    expect(orderedCrops(['onion', 'cotton'], ['red_chilli', 'cotton', 'paddy', 'onion']),
        ['onion', 'cotton', 'red_chilli', 'paddy']);
  });

  test('PriceRow JSON round trip (offline cache)', () {
    final r = priceRow(date: DateTime(2026, 12, 4), km: null, min: null);
    final back = PriceRow.fromJson(r.toJson());
    expect((back.mandiName, back.variety, back.grade, back.arrivalDate, back.modalPrice, back.distanceKm, back.minPrice),
        (r.mandiName, r.variety, r.grade, r.arrivalDate, r.modalPrice, null, null));
  });

  test('haversine matches the database (P -> 0.5 deg north ~ 55.6 km)', () {
    expect(haversineKm(17.0, 80.0, 17.5, 80.0), closeTo(55.6, 0.2));
  });
}
