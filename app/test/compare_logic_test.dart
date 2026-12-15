import 'package:flutter_test/flutter_test.dart';
import 'package:mandimitra/features/compare/compare_logic.dart';
import 'package:mandimitra/features/compare/compare_providers.dart' show compareVarietyRadius, widerRadius;

const lorry = VehicleType(code: 'lorry_10w', nameEn: 'Lorry', nameTe: 'లారీ', capacityQ: 160, ratePerKm: 60, minCharge: 5000,
    avgSpeedKmh: 50);
const tractor = VehicleType(code: 'tractor', nameEn: 'Tractor', nameTe: 'ట్రాక్టర్', capacityQ: 40, ratePerKm: 35, minCharge: 1500,
    avgSpeedKmh: 30);

Candidate cand(int id, String name, double price, double km, {double? min, double? max, int daysOld = 0,
        double? roadMinutes}) =>
    Candidate(
      mandiId: id, mandiName: name, district: name, variety: 'Red', grade: 'FAQ',
      arrivalDate: DateTime(2026, 12, 5), modalPrice: price, minPrice: min, maxPrice: max,
      daysOld: daysOld, straightKm: km / 1.3, roadKm: km, roadMinutes: roadMinutes ?? km * 1.5,
    );

void main() {
  group('PLAN.md reference example (50 q red chilli, commission 1%)', () {
    // loading/other = hamali + weighing + misc; given per mandi as a total for 50 q
    final rows = [
      (name: 'Nellore', price: 9000.0, transport: 3000, loading: 2000, net: 440500),
      (name: 'Guntur', price: 10000.0, transport: 9000, loading: 3000, net: 483000),
      (name: 'Vijayawada', price: 9700.0, transport: 6000, loading: 2500, net: 471650),
    ];

    test('each net matches exactly, with an exact breakdown', () {
      for (final r in rows) {
        final b = calculateNetReturn(
          quantityQ: 50,
          price: r.price,
          costs: CostSettings(commissionPct: 1, hamaliPerQ: r.loading / 50),
          transport: FixedTransport(r.transport),
        );
        expect(b.gross, (50 * r.price).round(), reason: r.name);
        expect(b.transport, r.transport);
        expect(b.hamali + b.weighing + b.misc, r.loading);
        expect(b.commission, (50 * r.price / 100).round());
        expect(b.marketFee, 0);
        expect(b.net, r.net, reason: r.name);
        expect(b.gross - b.totalCosts, b.net);
      }
    });

    test('ranking: Guntur best, +Rs 42,500 vs Nellore (the nearest)', () {
      // Nellore nearest; per-mandi transport differs, so compare one at a time
      final results = <String, int>{};
      for (final r in rows) {
        results[r.name] = calculateNetReturn(
          quantityQ: 50, price: r.price,
          costs: CostSettings(commissionPct: 1, hamaliPerQ: r.loading / 50),
          transport: FixedTransport(r.transport),
        ).net;
      }
      final best = results.entries.reduce((a, b) => a.value >= b.value ? a : b);
      expect(best.key, 'Guntur');
      expect(best.value - results['Nellore']!, 42500);
    });

    test('same example through compareMandis (shared costs, fixed transport per km)', () {
      // A vehicle at Rs 100/km over 30/90/60 km reproduces transport 3,000/9,000/6,000
      const v = VehicleType(code: 'v', nameEn: 'v', nameTe: 'v', capacityQ: 100, ratePerKm: 100);
      final c = compareMandis([
        cand(1, 'Nellore', 9000, 30),
        cand(2, 'Guntur', 10000, 90),
        cand(3, 'Vijayawada', 9700, 60),
      ], quantityQ: 50, costs: const CostSettings(commissionPct: 1, hamaliPerQ: 40), transport: const OwnVehicle(v));
      // loading here is 2,000 everywhere: Nellore 440,500; Guntur 484,000; Vijayawada 472,150
      expect([for (final r in c.ranked) r.candidate.mandiName], ['Guntur', 'Vijayawada', 'Nellore']);
      expect([for (final r in c.ranked) r.breakdown.net], [484000, 472150, 440500]);
      expect(c.best!.moreThanNearest, 43500);
      expect(c.nearest!.candidate.mandiName, 'Nellore');
      expect(c.nearest!.moreThanNearest, 0);
      expect(c.best!.extraMinutes, 90); // 135 min vs 45 min
    });
  });

  group('edge cases', () {
    test('zero, negative and invalid quantity are rejected', () {
      for (final q in [0.0, -5.0, double.nan, double.infinity]) {
        expect(
            () => calculateNetReturn(quantityQ: q, price: 9000, costs: const CostSettings(),
                transport: const FixedTransport(0)),
            throwsArgumentError, reason: '$q');
      }
      expect(parseCompareQuantity('0'), isNull);
      expect(parseCompareQuantity('-2'), isNull);
      expect(parseCompareQuantity('abc'), isNull);
      expect(parseCompareQuantity('10000'), isNull);
      expect(parseCompareQuantity(' 12.5 '), 12.5);
      expect(parseCompareQuantity('1,200'), 1200);
    });

    test('a price of 0 / missing is never used: mandi goes to "no recent price"', () {
      expect(() => calculateNetReturn(quantityQ: 10, price: 0, costs: const CostSettings(),
          transport: const FixedTransport(0)), throwsArgumentError);
      final noPrice = Candidate(mandiId: 9, mandiName: 'Empty', district: 'X', variety: 'Red',
          arrivalDate: DateTime(2026, 12, 1), modalPrice: null, straightKm: 5, roadKm: 6);
      final c = compareMandis([cand(1, 'A', 9000, 10), noPrice],
          quantityQ: 10, costs: const CostSettings(), transport: const FixedTransport(0),
          noRecent: [NoRecentPrice(mandiId: 7, mandiName: 'Old', district: 'Y', lastDate: DateTime(2026, 11, 1))]);
      expect([for (final r in c.ranked) r.candidate.mandiName], ['A']);
      expect([for (final n in c.noPrice) n.mandiName], ['Empty', 'Old']);
      expect(c.ranked.every((r) => r.breakdown.gross > 0), isTrue);
    });

    test('no candidates -> empty ranking, no crash', () {
      final c = compareMandis(const [], quantityQ: 10, costs: const CostSettings(), transport: const FixedTransport(0));
      expect(c.ranked, isEmpty);
      expect(c.best, isNull);
      expect(c.nearest, isNull);
    });

    test('multiple trips when the quantity is more than the vehicle holds', () {
      // 90 q on a 40 q tractor = 3 trips x 100 km x Rs 35 = Rs 10,500
      final b = calculateNetReturn(quantityQ: 90, price: 5000, roadKm: 100, costs: const CostSettings(),
          transport: const OwnVehicle(tractor));
      expect(b.trips, 3);
      expect(b.transport, 10500);
      // exactly full: 80 q = 2 trips, not 3
      expect(calculateNetReturn(quantityQ: 80, price: 5000, roadKm: 100, costs: const CostSettings(),
          transport: const OwnVehicle(tractor)).trips, 2);
    });

    test('minimum charge applies on short trips', () {
      // 10 km x Rs 35 = 350 < 1,500 minimum
      final b = calculateNetReturn(quantityQ: 20, price: 5000, roadKm: 10, costs: const CostSettings(),
          transport: const OwnVehicle(tractor));
      expect(b.transport, 1500);
      // 2 trips on a short route: 2 x 1,500
      expect(calculateNetReturn(quantityQ: 50, price: 5000, roadKm: 10, costs: const CostSettings(),
          transport: const OwnVehicle(tractor)).transport, 3000);
    });

    test('very far mandi: big transport cost can make the net negative (still shown)', () {
      final b = calculateNetReturn(quantityQ: 1, price: 2000, roadKm: 600, costs: const CostSettings(),
          transport: const OwnVehicle(lorry));
      expect(b.transport, 36000);
      expect(b.net, 2000 - 36000);
    });

    test('fixed transport cost path ignores distance and vehicle', () {
      final b = calculateNetReturn(quantityQ: 25, price: 8000, costs: const CostSettings(),
          transport: const FixedTransport(4321));
      expect((b.transport, b.trips), (4321, 0));
      expect(() => calculateNetReturn(quantityQ: 25, price: 8000, costs: const CostSettings(),
          transport: const FixedTransport(-1)), throwsArgumentError);
    });

    test('a vehicle needs a distance', () {
      expect(() => calculateNetReturn(quantityQ: 5, price: 8000, costs: const CostSettings(),
          transport: const OwnVehicle(lorry)), throwsArgumentError);
    });

    test('shared truck: pay my share of the load, and show the own-vehicle number too', () {
      // 40 q on a 160 q lorry, 100 km x Rs 60 = Rs 6,000 per lorry -> my share 1/4 = Rs 1,500
      final b = calculateNetReturn(quantityQ: 40, price: 10000, roadKm: 100, costs: const CostSettings(),
          transport: const SharedTruck(lorry));
      expect(b.transport, 1500);
      expect(b.trips, 1);
      expect(b.ownVehicleTransport, 6000);
      expect(b.ownVehicleNet, b.net - 4500);
      // a far mandi becomes worth it when sharing
      final near = calculateNetReturn(quantityQ: 40, price: 9800, roadKm: 10, costs: const CostSettings(),
          transport: const SharedTruck(lorry));
      expect(near.transport, 1250); // min charge 5,000 shared 1/4
      // Rs 9,820 at 100 km vs Rs 9,800 at 10 km: sharing makes the far mandi worth it
      final far = calculateNetReturn(quantityQ: 40, price: 9820, roadKm: 100, costs: const CostSettings(),
          transport: const SharedTruck(lorry));
      expect(far.net, 392800 - 1500);
      expect(near.net, 392000 - 1250);
      expect(far.net > near.net, isTrue);
      expect(far.ownVehicleNet! < near.ownVehicleNet!, isTrue); // ...but not with a whole lorry
    });

    test('shared truck share is whole rupees and rounded down for me', () {
      // 1 q of 160 -> 6,000/160 = 37.5 -> 37
      final b = calculateNetReturn(quantityQ: 1, price: 10000, roadKm: 100, costs: const CostSettings(),
          transport: const SharedTruck(lorry));
      expect(b.transport, 37);
    });

    test('shared truck with more than a full load: full vehicles + a share of the last', () {
      // 200 q: 1 full lorry (6,000) + 40/160 of the next (1,500)
      final b = calculateNetReturn(quantityQ: 200, price: 10000, roadKm: 100, costs: const CostSettings(),
          transport: const SharedTruck(lorry));
      expect((b.transport, b.trips), (7500, 2));
      expect(b.ownVehicleTransport, 12000);
    });

    test('breakdown always adds up exactly (fractional quantities and percentages)', () {
      const costs = CostSettings(commissionPct: 2.25, marketFeePct: 1.1, hamaliPerQ: 17.5, weighingPerQ: 3.3,
          miscPerQ: 4.75);
      for (final q in [0.5, 1.0, 12.37, 33.33, 99.99, 160.01]) {
        for (final price in [1234.5, 9876.0, 27500.0]) {
          for (final t in <Transport>[const OwnVehicle(tractor), const SharedTruck(lorry), const FixedTransport(777)]) {
            final b = calculateNetReturn(quantityQ: q, price: price, roadKm: 37.3, costs: costs, transport: t);
            expect(b.gross - b.transport - b.hamali - b.weighing - b.misc - b.commission - b.marketFee, b.net,
                reason: 'q=$q price=$price $t');
            expect(b.netPerQ, (b.net / q).round());
          }
        }
      }
    });

    test('low/high range from min/max price, always ordered', () {
      final b = calculateNetReturn(quantityQ: 10, price: 10000, minPrice: 9000, maxPrice: 11000,
          costs: const CostSettings(commissionPct: 1), transport: const FixedTransport(1000));
      expect(b.low, 90000 - 1000 - 900);
      expect(b.high, 110000 - 1000 - 1100);
      expect(b.low <= b.net && b.net <= b.high, isTrue);
      // min/max swapped in the data -> still low <= high
      final s = calculateNetReturn(quantityQ: 10, price: 10000, minPrice: 11000, maxPrice: 9000,
          costs: const CostSettings(), transport: const FixedTransport(0));
      expect(s.low <= s.high, isTrue);
      expect((s.low, s.high), (90000, 110000));
      // missing min/max -> range collapses to the modal net
      final n = calculateNetReturn(quantityQ: 10, price: 10000, minPrice: null, maxPrice: 0,
          costs: const CostSettings(), transport: const FixedTransport(0));
      expect((n.low, n.high), (n.net, n.net));
    });

    test('ties in net: nearer mandi ranks first', () {
      final c = compareMandis([cand(1, 'Far', 10000, 50), cand(2, 'Near', 10000, 50 - 1e-6)],
          quantityQ: 10, costs: const CostSettings(), transport: const FixedTransport(0));
      expect(c.ranked.first.candidate.mandiName, 'Near');
    });
  });

  group('distances', () {
    test('road km used when known, else straight line x 1.3 marked approx', () {
      final road = cand(1, 'A', 9000, 50, roadMinutes: 70);
      expect(road.distance, (km: 50.0, minutes: 70.0, kind: DistanceKind.road));
      final approx = Candidate(mandiId: 2, mandiName: 'B', district: 'B', variety: 'Red',
          arrivalDate: DateTime(2026, 12, 5), modalPrice: 9000, straightKm: 40);
      expect(approx.distance.km, 52.0);
      expect(approx.distance.minutes, 78.0);
      expect(approx.distance.kind, DistanceKind.approx);
      expect(approx.withRoad(55, 80, estimated: true).distance.kind, DistanceKind.estimate);
    });

    test('stale after 3 days', () {
      expect(cand(1, 'A', 9000, 5, daysOld: 3).stale, isFalse);
      expect(cand(1, 'A', 9000, 5, daysOld: 4).stale, isTrue);
    });

    test('candidate JSON round trip (offline cache)', () {
      final c = cand(1, 'Guntur', 10000, 62.5, min: 9500, max: 10500, daysOld: 2).withRoad(62.5, 80);
      final back = Candidate.fromJson(c.toJson());
      expect(back.toJson(), c.toJson());
    });

    test('cost overrides on top of defaults; bad values ignored', () {
      const d = CostSettings(commissionPct: 1, marketFeePct: 1, hamaliPerQ: 15, weighingPerQ: 3, miscPerQ: 5);
      final o = d.withOverrides({'commission_pct': 2.5, 'hamali_per_q': 0, 'misc_per_q': -4, 'weighing_per_q': 'x'});
      expect(o.toJson(), {'commission_pct': 2.5, 'market_fee_pct': 1.0, 'hamali_per_q': 0.0, 'weighing_per_q': 3.0,
          'misc_per_q': 5.0});
    });

    test('directions link and duration split', () {
      expect(directionsUrl(16.3, 80.44, 16.51, 80.62).toString(),
          'https://www.google.com/maps/dir/?api=1&origin=16.3%2C80.44&destination=16.51%2C80.62&travelmode=driving');
      expect(splitDuration(80.4), (hours: 1, minutes: 20));
      expect(splitDuration(45), (hours: 0, minutes: 45));
    });
  });

  group('travel time by vehicle', () {
    test('vehicle average speed, else the routing (car) time', () {
      expect(travelMinutes(89.8, 69, const OwnVehicle(tractor)), closeTo(179.6, 1e-9)); // ~3 h
      expect(travelMinutes(89.8, 69, const SharedTruck(lorry)), closeTo(89.8 / 50 * 60, 1e-9));
      expect(travelMinutes(89.8, 69, const FixedTransport(500)), 69);
      expect(splitDuration(179.6), (hours: 3, minutes: 0));
    });

    test('ranking: extra travel uses the vehicle time', () {
      final c = compareMandis([cand(1, 'Near', 9000, 30, roadMinutes: 25), cand(2, 'Far', 10000, 90, roadMinutes: 70)],
          quantityQ: 10, costs: const CostSettings(), transport: const OwnVehicle(tractor));
      final far = c.ranked.firstWhere((r) => r.candidate.mandiName == 'Far');
      expect(far.minutes, 180);
      expect(far.extraMinutes, 120); // 180 - 60 at 30 km/h (car times would say 45)
    });

    test('speed read from vehicle_types; old cache without it falls back to 40 km/h', () {
      final v = VehicleType.fromJson({'code': 'lorry_10w', 'name_en': 'L', 'name_te': 'L', 'capacity_q': 160,
          'rate_per_km': 60, 'min_charge': 5000, 'avg_speed_kmh': 50});
      expect(v.avgSpeedKmh, 50);
      expect(VehicleType.fromJson(v.toJson()).avgSpeedKmh, 50);
      final old = VehicleType.fromJson({'code': 'x', 'name_en': 'X', 'name_te': 'X', 'capacity_q': 10, 'rate_per_km': 1});
      expect(old.avgSpeedKmh, kEstimateKmph);
      expect(v.withRate(70).avgSpeedKmh, 50);
      expect((v.shortName('en'), v.shortName('te')), ('lorry', 'లారీ'));
    });
  });

  group('shared total load and driver quotes', () {
    test('quote Rs 9,000 shared, my 30 q of 80 q -> Rs 3,375 (splitCost rounding)', () {
      expect(myShareOf(9000, 30, 80), 3375);
      final b = calculateNetReturn(quantityQ: 30, price: 10000, costs: const CostSettings(),
          transport: const QuotedTransport(9000, totalLoadQ: 80));
      expect((b.transport, b.net), (3375, 300000 - 3375));
    });

    test('quote not shared -> the full Rs 9,000', () {
      final b = calculateNetReturn(quantityQ: 30, price: 10000, costs: const CostSettings(),
          transport: const QuotedTransport(9000));
      expect(b.transport, 9000);
      expect(const QuotedTransport(9000).shared, isFalse);
    });

    test('total load less than my quantity is rejected', () {
      expect(() => myShareOf(9000, 30, 20), throwsArgumentError);
      expect(() => calculateNetReturn(quantityQ: 30, price: 10000, costs: const CostSettings(),
          transport: const QuotedTransport(9000, totalLoadQ: 29.9)), throwsArgumentError);
      expect(() => calculateNetReturn(quantityQ: 30, price: 10000, roadKm: 100, costs: const CostSettings(),
          transport: const SharedTruck(lorry, totalLoadQ: 25)), throwsArgumentError);
      // exactly my quantity = I pay it all
      expect(myShareOf(9000, 30, 30), 9000);
    });

    test('rounding matches pooling splitCost (my share rounded down)', () {
      expect(myShareOf(1000, 1, 3), 333); // 333.33 -> 333
      expect(myShareOf(1000, 2, 3), 666); // 666.67 -> 666 (others pay the leftover)
    });

    test('shared truck with a total load: share of the vehicle cost', () {
      // lorry 100 km = Rs 6,000; 40 q of 100 q -> Rs 2,400
      final b = calculateNetReturn(quantityQ: 40, price: 10000, roadKm: 100, costs: const CostSettings(),
          transport: const SharedTruck(lorry, totalLoadQ: 100));
      expect((b.transport, b.trips), (2400, 1));
      // fewer farmers join -> my share goes up
      final fewer = calculateNetReturn(quantityQ: 40, price: 10000, roadKm: 100, costs: const CostSettings(),
          transport: const SharedTruck(lorry, totalLoadQ: 60));
      expect(fewer.transport, 4000);
      // total load above capacity needs 2 lorries: 200 q of 300 q -> 2/3 of 12,000
      expect(calculateNetReturn(quantityQ: 200, price: 10000, roadKm: 100, costs: const CostSettings(),
          transport: const SharedTruck(lorry, totalLoadQ: 300)).transport, 8000);
      expect(defaultSharedLoad(40, lorry), 160);
      expect(defaultSharedLoad(200, lorry), 320);
    });

    test('a quote applies to its own mandi only', () {
      final c = compareMandis([cand(1, 'A', 9000, 30), cand(2, 'B', 10000, 90)],
          quantityQ: 30, costs: const CostSettings(), transport: const OwnVehicle(tractor),
          quotes: {2: const QuotedTransport(9000, totalLoadQ: 80)});
      final a = c.ranked.firstWhere((r) => r.candidate.mandiId == 1);
      final b = c.ranked.firstWhere((r) => r.candidate.mandiId == 2);
      expect((a.quoted, b.quoted), (false, true));
      expect(b.breakdown.transport, 3375);
      expect(a.breakdown.transport, 1500); // tractor minimum charge (30 km x 35 = 1,050)
    });
  });

  test('distance options: next wider (200 -> 300 -> 500 -> All -> none); variety radius >= 300', () {
    expect(widerRadius(200), (300,));
    expect(widerRadius(300), (500,));
    expect(widerRadius(500), (null,));
    expect(widerRadius(null), isNull);
    expect(compareVarietyRadius(200), 300);
    expect(compareVarietyRadius(500), 500);
    expect(compareVarietyRadius(null), isNull);
  });
}
