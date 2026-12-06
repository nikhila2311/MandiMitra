/// Pure truck-pooling logic (no Flutter, no Supabase) - unit tested.
library;

import 'dart:math' as math;

import 'pooling_models.dart';

/// Splits [totalCost] rupees in proportion to each member's quantity, in whole
/// rupees. Shares always sum exactly to [totalCost]: each share is rounded down and
/// the leftover rupees go to [owner] (or the first member if [owner] is absent).
/// Quantities are taken to 0.01 q precision, so the arithmetic is exact.
Map<K, int> splitCost<K>(int totalCost, Map<K, double> quantities, {K? owner}) {
  if (totalCost < 0) throw ArgumentError.value(totalCost, 'totalCost', 'must be >= 0');
  if (quantities.isEmpty) return {};
  if (quantities.values.any((q) => q < 0 || q.isNaN)) {
    throw ArgumentError('quantities must be >= 0');
  }
  final hundredths = {for (final e in quantities.entries) e.key: (e.value * 100).round()};
  final sum = hundredths.values.fold<int>(0, (a, b) => a + b);
  if (sum == 0) throw ArgumentError('total quantity is 0');
  final shares = {for (final e in hundredths.entries) e.key: totalCost * e.value ~/ sum};
  final remainder = totalCost - shares.values.fold<int>(0, (a, b) => a + b);
  final payer = (owner != null && shares.containsKey(owner)) ? owner : shares.keys.first;
  shares[payer] = shares[payer]! + remainder;
  return shares;
}

/// Space left in the vehicle: capacity - owner's quantity - accepted requests.
double remainingCapacity(Trip trip, Iterable<TripRequest> acceptedRequests) =>
    trip.capacityQ -
    trip.quantityQ -
    acceptedRequests
        .where((r) => r.status == RequestStatus.accepted)
        .fold<double>(0, (a, r) => a + r.quantityQ);

/// Same, from the trip's own `accepted_q` (what non-members can see).
double remainingOf(Trip trip) => trip.capacityQ - trip.quantityQ - trip.acceptedQ;

/// Great-circle distance in km.
double haversineKm(double lat1, double lng1, double lat2, double lng2) {
  const r = 6371.0;
  double rad(double d) => d * math.pi / 180;
  final dLat = rad(lat2 - lat1), dLng = rad(lng2 - lng1);
  final a = math.pow(math.sin(dLat / 2), 2) +
      math.cos(rad(lat1)) * math.cos(rad(lat2)) * math.pow(math.sin(dLng / 2), 2);
  return 2 * r * math.asin(math.min(1, math.sqrt(a)));
}

bool windowsOverlap(int aStart, int aEnd, int bStart, int bEnd) => aStart < bEnd && bStart < aEnd;

/// What a farmer looking for a shared trip needs.
class PoolNeed {
  const PoolNeed({
    required this.userId,
    required this.crop,
    required this.quantityQ,
    required this.mandiId,
    required this.date,
    required this.windowStart,
    required this.windowEnd,
    this.lat,
    this.lng,
  });
  final String userId, crop;
  final double quantityQ;
  final int mandiId;
  final DateTime date;
  final int windowStart, windowEnd;
  final double? lat, lng;
}

class TripMatch {
  const TripMatch(this.trip, this.distanceKm, this.remainingQ);
  final Trip trip;
  final double distanceKm;
  final double remainingQ;
}

/// Open trips that fit [need]: same mandi and date, overlapping time windows,
/// pickup within [radiusKm], enough space left; not my own. Nearest first.
/// Trips (or a need) without pickup coordinates can't be distance-checked and
/// are left out.
List<TripMatch> findMatches(PoolNeed need, Iterable<Trip> trips, {double radiusKm = 15}) {
  if (need.lat == null || need.lng == null) return const [];
  final day = dateOnly(need.date);
  final out = <TripMatch>[];
  for (final t in trips) {
    if (t.status != TripStatus.open || t.ownerId == need.userId) continue;
    if (t.mandiId != need.mandiId || dateOnly(t.travelDate) != day) continue;
    if (!windowsOverlap(need.windowStart, need.windowEnd, t.windowStart, t.windowEnd)) continue;
    if (t.pickupLat == null || t.pickupLng == null) continue;
    final km = haversineKm(need.lat!, need.lng!, t.pickupLat!, t.pickupLng!);
    if (km > radiusKm) continue;
    final left = remainingOf(t);
    if (left + 1e-9 < need.quantityQ) continue;
    out.add(TripMatch(t, km, left));
  }
  out.sort((a, b) => a.distanceKm.compareTo(b.distanceKm));
  return out;
}

/// My share if I join [trip] with [myQuantity], given who is already on it.
/// null if the vehicle cost is not known yet.
int? estimatedShare(Trip trip, double myQuantity) {
  final cost = trip.costRs;
  if (cost == null) return null;
  const owner = 'owner', others = 'others', me = 'me';
  return splitCost(cost, {
    owner: trip.quantityQ,
    if (trip.acceptedQ > 0) others: trip.acceptedQ,
    me: myQuantity,
  }, owner: owner)[me];
}

// ---------------------------------------------------------------- form validation

enum TripFormError {
  quantityInvalid,
  capacityInvalid,
  capacityBelowQuantity,
  windowOrder,
  costInvalid,
  phoneInvalid,
  mandiRequired,
  villageRequired,
}

double? parseQuantity(String? s) {
  final v = double.tryParse((s ?? '').trim().replaceAll(',', ''));
  return (v == null || v.isNaN || v.isInfinite) ? null : v;
}

/// '+91 98480 22338' / '098480-22338' -> '9848022338'; null if not a 10-digit mobile.
String? normalizePhone(String? s) {
  var d = (s ?? '').replaceAll(RegExp(r'[\s\-()]'), '');
  if (d.startsWith('+91')) d = d.substring(3);
  if (d.length == 11 && d.startsWith('0')) d = d.substring(1);
  if (d.length == 12 && d.startsWith('91')) d = d.substring(2);
  return RegExp(r'^[6-9]\d{9}$').hasMatch(d) ? d : null;
}

TripFormError? validateQuantity(String? s) {
  final q = parseQuantity(s);
  return (q == null || q <= 0 || q > 9999) ? TripFormError.quantityInvalid : null;
}

TripFormError? validateCapacity(String? capacity, String? quantity) {
  final c = parseQuantity(capacity);
  if (c == null || c <= 0 || c > 9999) return TripFormError.capacityInvalid;
  final q = parseQuantity(quantity);
  if (q != null && c < q) return TripFormError.capacityBelowQuantity;
  return null;
}

TripFormError? validateWindow(int start, int end) =>
    end > start ? null : TripFormError.windowOrder;

TripFormError? validateCost(String? s) {
  final t = (s ?? '').trim().replaceAll(',', '');
  if (t.isEmpty) return null; // optional: not hired yet
  final v = int.tryParse(t);
  return (v == null || v < 0) ? TripFormError.costInvalid : null;
}

TripFormError? validatePhone(String? s) =>
    normalizePhone(s) == null ? TripFormError.phoneInvalid : null;

Set<TripFormError> validateTripForm({
  required String? quantity,
  required String? capacity,
  required int windowStart,
  required int windowEnd,
  required String? cost,
  required String? phone,
  required int? mandiId,
  required String? village,
}) =>
    {
      validateQuantity(quantity),
      validateCapacity(capacity, quantity),
      validateWindow(windowStart, windowEnd),
      validateCost(cost),
      validatePhone(phone),
      mandiId == null ? TripFormError.mandiRequired : null,
      (village == null || village.trim().isEmpty) ? TripFormError.villageRequired : null,
    }.whereType<TripFormError>().toSet();

/// Mandis sorted nearest-first from (lat, lng); ones without coordinates last, by name.
List<Mandi> sortMandisByDistance(List<Mandi> mandis, double? lat, double? lng) {
  double? km(Mandi m) => (lat == null || lng == null || m.lat == null || m.lng == null)
      ? null
      : haversineKm(lat, lng, m.lat!, m.lng!);
  final withKm = [for (final m in mandis) (m, km(m))];
  withKm.sort((a, b) {
    final x = a.$2, y = b.$2;
    if (x != null && y != null) return x.compareTo(y);
    if (x != null) return -1;
    if (y != null) return 1;
    return a.$1.name.compareTo(b.$1.name);
  });
  return [for (final e in withKm) e.$1];
}
