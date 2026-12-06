import 'package:flutter_test/flutter_test.dart';
import 'package:mandimitra/features/pooling/pooling_logic.dart';
import 'package:mandimitra/features/pooling/pooling_models.dart';

// Guntur market yard and nearby villages (approx.)
const gunturLat = 16.3067, gunturLng = 80.4365;
const pedakakani = (16.3431, 80.4900); // ~7 km from Guntur
const tenali = (16.2430, 80.6400); // ~23 km
const narasaraopet = (16.2350, 80.0490); // ~42 km

final day = DateTime(2026, 12, 10);

Trip trip({
  int id = 1,
  String owner = 'o1',
  int mandi = 7,
  DateTime? date,
  int from = 6 * 60,
  int to = 12 * 60,
  (double, double)? at = pedakakani,
  double qty = 40,
  double cap = 100,
  double accepted = 0,
  int? cost = 6000,
  TripStatus status = TripStatus.open,
}) =>
    Trip(
      id: id, ownerId: owner, ownerName: 'Owner $id', crop: 'red_chilli', quantityQ: qty, mandiId: mandi,
      travelDate: date ?? day, windowStart: from, windowEnd: to, pickupVillage: 'V$id',
      pickupLat: at?.$1, pickupLng: at?.$2, capacityQ: cap, costRs: cost, acceptedQ: accepted, status: status,
    );

void main() {
  group('splitCost', () {
    test('Rs 9,000 truck, 50 q + 30 q -> 5,625 + 3,375 (PLAN.md)', () {
      expect(splitCost(9000, {'Ramesh': 50.0, 'Suresh': 30.0}, owner: 'Ramesh'),
          {'Ramesh': 5625, 'Suresh': 3375});
    });

    test('rounding remainder goes to the owner; shares sum exactly', () {
      final s = splitCost(1000, {'A': 1.0, 'B': 1.0, 'C': 1.0}, owner: 'B');
      expect(s, {'A': 333, 'B': 334, 'C': 333});
      expect(s.values.reduce((a, b) => a + b), 1000);
    });

    test('shares always sum to the total (many awkward splits)', () {
      for (final total in [1, 7, 999, 1001, 4567, 12345, 100000]) {
        for (final q in [
          {'a': 1.0, 'b': 2.0, 'c': 4.0},
          {'a': 33.33, 'b': 66.67},
          {'a': 0.5, 'b': 0.25, 'c': 0.25, 'd': 12.75},
          {'a': 10.0},
        ]) {
          final s = splitCost(total, q, owner: 'a');
          expect(s.values.reduce((x, y) => x + y), total, reason: '$total $q');
          expect(s.values.every((v) => v >= 0), isTrue);
        }
      }
    });

    test('no owner given -> remainder on first member; edge cases', () {
      expect(splitCost(10, {'x': 1.0, 'y': 2.0}), {'x': 4, 'y': 6});
      expect(splitCost(0, {'x': 1.0, 'y': 2.0}), {'x': 0, 'y': 0});
      expect(splitCost(500, <String, double>{}), isEmpty);
      expect(() => splitCost(10, {'x': 0.0}), throwsArgumentError);
      expect(() => splitCost(-1, {'x': 1.0}), throwsArgumentError);
    });
  });

  group('remainingCapacity', () {
    test('capacity - own quantity - accepted requests only', () {
      final t = trip(qty: 40, cap: 100);
      TripRequest r(double q, RequestStatus s) =>
          TripRequest(tripId: 1, requesterId: 'r$q', quantityQ: q, pickupVillage: 'x', status: s);
      expect(remainingCapacity(t, []), 60);
      expect(
          remainingCapacity(t, [
            r(20, RequestStatus.accepted),
            r(15, RequestStatus.accepted),
            r(50, RequestStatus.pending),
            r(10, RequestStatus.rejected),
            r(5, RequestStatus.cancelled),
          ]),
          25);
      expect(remainingOf(trip(qty: 40, cap: 100, accepted: 35)), 25);
    });
  });

  group('findMatches', () {
    final needDay = PoolNeed(
      userId: 'me', crop: 'red_chilli', quantityQ: 30, mandiId: 7, date: day,
      windowStart: 8 * 60, windowEnd: 10 * 60, lat: gunturLat, lng: gunturLng,
    );

    test('excludes wrong mandi/date/window/far/over capacity/closed/own/no coords; sorts by distance', () {
      final trips = [
        trip(id: 1, at: tenali, cap: 100), // valid but ~23 km > 15 -> excluded
        trip(id: 2, at: pedakakani), // valid, ~7 km
        trip(id: 3, mandi: 8), // different mandi
        trip(id: 4, date: DateTime(2026, 12, 11)), // different date
        trip(id: 5, from: 10 * 60, to: 12 * 60), // touches 10:00 only -> no overlap
        trip(id: 6, at: narasaraopet), // too far
        trip(id: 7, qty: 40, cap: 100, accepted: 40), // only 20 q left < 30
        trip(id: 8, status: TripStatus.full),
        trip(id: 9, owner: 'me'), // my own trip
        trip(id: 10, at: null), // no pickup coordinates
        trip(id: 11, at: (gunturLat + 0.01, gunturLng), qty: 70, cap: 100), // exactly 30 left, ~1 km
      ];
      final m = findMatches(needDay, trips);
      expect(m.map((x) => x.trip.id).toList(), [11, 2]);
      expect(m.first.distanceKm, lessThan(m.last.distanceKm));
      expect(m.last.distanceKm, closeTo(6.7, 1.0));
      expect(m.first.remainingQ, 30);
    });

    test('wider radius brings the 23 km trip in; time-of-day on the date is ignored', () {
      final m = findMatches(needDay, [trip(id: 1, at: tenali, date: DateTime(2026, 12, 10, 17))], radiusKm: 30);
      expect(m.single.trip.id, 1);
    });

    test('no location for me -> nothing can be distance-checked', () {
      final noLoc = PoolNeed(userId: 'me', crop: 'red_chilli', quantityQ: 1, mandiId: 7, date: day,
          windowStart: 0, windowEnd: 600);
      expect(findMatches(noLoc, [trip()]), isEmpty);
    });

    test('estimated share for a joiner', () {
      // owner 40 + others 20 + me 30 of Rs 6,000 -> me 2,000
      expect(estimatedShare(trip(qty: 40, accepted: 20, cost: 6000), 30), 2000);
      expect(estimatedShare(trip(cost: null), 30), isNull);
    });
  });

  group('post-trip form validation', () {
    Set<TripFormError> v({String q = '40', String cap = '100', int from = 360, int to = 720,
            String cost = '', String phone = '9848022338', int? mandi = 7, String village = 'Pedakakani'}) =>
        validateTripForm(quantity: q, capacity: cap, windowStart: from, windowEnd: to, cost: cost,
            phone: phone, mandiId: mandi, village: village);

    test('valid form has no errors (cost optional)', () {
      expect(v(), isEmpty);
      expect(v(cost: '6,000'), isEmpty);
    });
    test('quantity must be > 0', () {
      for (final q in ['0', '-5', '', 'abc']) {
        expect(v(q: q), contains(TripFormError.quantityInvalid), reason: q);
      }
    });
    test('capacity must be >= own quantity', () {
      expect(v(q: '50', cap: '40'), {TripFormError.capacityBelowQuantity});
      expect(v(q: '50', cap: '50'), isEmpty);
      expect(v(cap: '0'), {TripFormError.capacityInvalid});
    });
    test('window end must be after start', () {
      expect(v(from: 600, to: 600), {TripFormError.windowOrder});
      expect(v(from: 700, to: 600), {TripFormError.windowOrder});
    });
    test('cost, phone, mandi, village', () {
      expect(v(cost: '-1'), {TripFormError.costInvalid});
      expect(v(cost: '12.5'), {TripFormError.costInvalid});
      expect(v(phone: '12345'), {TripFormError.phoneInvalid});
      expect(v(mandi: null), {TripFormError.mandiRequired});
      expect(v(village: '  '), {TripFormError.villageRequired});
    });
    test('phone normalisation', () {
      expect(normalizePhone('+91 98480 22338'), '9848022338');
      expect(normalizePhone('098480-22338'), '9848022338');
      expect(normalizePhone('919848022338'), '9848022338');
      expect(normalizePhone('5848022338'), isNull);
      expect(normalizePhone(''), isNull);
    });
  });

  test('mandis sorted nearest first, unknown coordinates last', () {
    const ms = [
      Mandi(id: 1, name: 'Narasaraopet', district: 'Palnadu', state: 'AP', lat: 16.235, lng: 80.049),
      Mandi(id: 2, name: 'Anantapur', district: 'Ananthapuramu', state: 'AP'),
      Mandi(id: 3, name: 'Guntur', district: 'Guntur', state: 'AP', lat: gunturLat, lng: gunturLng),
    ];
    expect(sortMandisByDistance(ms, pedakakani.$1, pedakakani.$2).map((m) => m.id), [3, 1, 2]);
    expect(sortMandisByDistance(ms, null, null).map((m) => m.id), [2, 3, 1]);
  });

  test('time and date helpers', () {
    expect(parseTime('06:30:00'), 390);
    expect(formatTime(390), '06:30');
    expect(formatDate(DateTime(2026, 1, 5)), '2026-01-05');
    expect(windowsOverlap(360, 720, 700, 800), isTrue);
    expect(windowsOverlap(360, 720, 720, 800), isFalse);
  });
}
