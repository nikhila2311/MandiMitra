/// Pure net-return calculation and mandi ranking (no Flutter, no Supabase) -
/// unit tested, including the PLAN.md reference example.
///
/// Rounding: every cost line is worked out exactly and rounded to whole rupees
/// once, at the end; net = gross - the rounded lines, so the breakdown a farmer
/// sees always adds up to the rupee.
library;

import 'dart:math' as math;

import '../pooling/pooling_logic.dart' show splitCost;

/// Straight line -> road (same factor as the road-distances Edge Function).
const kRoadFactor = 1.3;

/// Average lorry speed for estimated travel times.
const kEstimateKmph = 40.0;

/// A price older than this many days gets a warning on the Compare tab.
const kCompareStaleDays = 3;

// ------------------------------------------------------------------ settings

/// Per-mandi selling costs. Percentages are of the sale value; the rest per quintal.
class CostSettings {
  const CostSettings({
    this.commissionPct = 0,
    this.marketFeePct = 0,
    this.hamaliPerQ = 0,
    this.weighingPerQ = 0,
    this.miscPerQ = 0,
  });

  final double commissionPct, marketFeePct, hamaliPerQ, weighingPerQ, miscPerQ;

  static const keys = ['commission_pct', 'market_fee_pct', 'hamali_per_q', 'weighing_per_q', 'misc_per_q'];

  double operator [](String key) => switch (key) {
        'commission_pct' => commissionPct,
        'market_fee_pct' => marketFeePct,
        'hamali_per_q' => hamaliPerQ,
        'weighing_per_q' => weighingPerQ,
        'misc_per_q' => miscPerQ,
        _ => throw ArgumentError.value(key, 'key'),
      };

  factory CostSettings.fromJson(Map<String, dynamic> j) => CostSettings(
        commissionPct: _d(j['commission_pct']) ?? 0,
        marketFeePct: _d(j['market_fee_pct']) ?? 0,
        hamaliPerQ: _d(j['hamali_per_q']) ?? 0,
        weighingPerQ: _d(j['weighing_per_q']) ?? 0,
        miscPerQ: _d(j['misc_per_q']) ?? 0,
      );

  Map<String, dynamic> toJson() => {for (final k in keys) k: this[k]};

  /// The farmer's own values (from "Edit costs") on top of these defaults.
  /// Unknown keys, non-numbers and negatives are ignored.
  CostSettings withOverrides(Map<String, dynamic> o) {
    double pick(String k) {
      final v = _d(o[k]);
      return v != null && v >= 0 ? v : this[k];
    }

    return CostSettings(
      commissionPct: pick('commission_pct'),
      marketFeePct: pick('market_fee_pct'),
      hamaliPerQ: pick('hamali_per_q'),
      weighingPerQ: pick('weighing_per_q'),
      miscPerQ: pick('misc_per_q'),
    );
  }
}

double? _d(Object? v) => v is num && v.isFinite ? v.toDouble() : (v is String ? double.tryParse(v) : null);

/// A vehicle type (`public.vehicle_types`). [ratePerKm] is per road km to the
/// mandi, with the empty return trip priced in.
class VehicleType {
  const VehicleType({
    required this.code,
    required this.nameEn,
    required this.nameTe,
    required this.capacityQ,
    required this.ratePerKm,
    this.minCharge = 0,
    this.avgSpeedKmh = kEstimateKmph,
  });

  final String code, nameEn, nameTe;
  final double capacityQ, ratePerKm, minCharge;

  /// Average loaded speed for travel times (placeholder in vehicle_types).
  final double avgSpeedKmh;

  String name(String languageCode) => languageCode == 'te' ? nameTe : nameEn;

  /// "tractor" / "ట్రాక్టర్" for "about 3 h by tractor".
  String shortName(String languageCode) {
    final te = languageCode == 'te';
    if (code.startsWith('tractor')) return te ? 'ట్రాక్టర్' : 'tractor';
    if (code.startsWith('mini')) return te ? 'మినీ ట్రక్' : 'mini truck';
    if (code.startsWith('tempo')) return te ? 'టెంపో' : 'tempo';
    if (code.startsWith('lorry')) return te ? 'లారీ' : 'lorry';
    return name(languageCode);
  }

  VehicleType withRate(double rate) => VehicleType(
      code: code, nameEn: nameEn, nameTe: nameTe, capacityQ: capacityQ, ratePerKm: rate, minCharge: minCharge,
      avgSpeedKmh: avgSpeedKmh);

  factory VehicleType.fromJson(Map<String, dynamic> j) => VehicleType(
        code: j['code'] as String,
        nameEn: j['name_en'] as String,
        nameTe: j['name_te'] as String,
        capacityQ: _d(j['capacity_q'])!,
        ratePerKm: _d(j['rate_per_km'])!,
        minCharge: _d(j['min_charge']) ?? 0,
        // older cached rows (before 007) have no speed
        avgSpeedKmh: (_d(j['avg_speed_kmh']) ?? 0) > 0 ? _d(j['avg_speed_kmh'])! : kEstimateKmph,
      );

  Map<String, dynamic> toJson() => {
        'code': code, 'name_en': nameEn, 'name_te': nameTe,
        'capacity_q': capacityQ, 'rate_per_km': ratePerKm, 'min_charge': minCharge,
        'avg_speed_kmh': avgSpeedKmh,
      };
}

/// How the produce gets to the mandi.
sealed class Transport {
  const Transport();
}

/// Hire a whole vehicle; as many trips as needed.
class OwnVehicle extends Transport {
  const OwnVehicle(this.vehicle);
  final VehicleType vehicle;
}

/// The farmer types the transport cost (same for every mandi).
class FixedTransport extends Transport {
  const FixedTransport(this.rupees);
  final int rupees;
}

/// Share a vehicle with others: pay for my share of the load (Module 8's
/// splitCost). [totalLoadQ] is everyone's produce together (null = the vehicle
/// full: its capacity, or enough whole vehicles for my quantity).
class SharedTruck extends Transport {
  const SharedTruck(this.vehicle, {this.totalLoadQ});
  final VehicleType vehicle;
  final double? totalLoadQ;
}

/// A driver's quote for one mandi: the total price for the vehicle. With
/// [totalLoadQ] the vehicle is shared and I pay my part of the quote.
class QuotedTransport extends Transport {
  const QuotedTransport(this.rupees, {this.totalLoadQ});
  final int rupees;
  final double? totalLoadQ;
  bool get shared => totalLoadQ != null;
}

/// Default total load when sharing: the vehicle full (whole vehicles for my quantity).
double defaultSharedLoad(double quantityQ, VehicleType v) => tripsNeeded(quantityQ, v.capacityQ) * v.capacityQ;

/// My part of [totalRs] when I bring [quantityQ] of [totalLoadQ] quintals, in whole
/// rupees, rounded down for me exactly like pooling's splitCost.
/// Throws [ArgumentError] when the total load is less than my quantity.
int myShareOf(int totalRs, double quantityQ, double totalLoadQ) {
  if (!totalLoadQ.isFinite || totalLoadQ + 1e-9 < quantityQ) {
    throw ArgumentError.value(totalLoadQ, 'totalLoadQ', 'must be at least my quantity');
  }
  final others = totalLoadQ - quantityQ;
  if (others < 1e-9) return totalRs;
  return splitCost(totalRs, {'me': quantityQ, 'others': others}, owner: 'others')['me']!;
}

// ------------------------------------------------------------------ calculation

class NetBreakdown {
  const NetBreakdown({
    required this.quantityQ,
    required this.price,
    required this.gross,
    required this.transport,
    required this.trips,
    required this.hamali,
    required this.weighing,
    required this.misc,
    required this.commission,
    required this.marketFee,
    required this.net,
    required this.netPerQ,
    required this.low,
    required this.high,
    this.ownVehicleTransport,
    this.ownVehicleNet,
  });

  final double quantityQ, price;
  final int gross, transport, hamali, weighing, misc, commission, marketFee, net, netPerQ;

  /// Vehicle trips (own vehicle), or vehicles used (shared). 0 for a fixed cost.
  final int trips;

  /// Net if the sale price were the day's min / max price (same costs).
  final int low, high;

  /// Shared truck only: the same vehicle hired whole, for comparison.
  final int? ownVehicleTransport, ownVehicleNet;

  int get totalCosts => transport + hamali + weighing + misc + commission + marketFee;
}

/// Net return for selling [quantityQ] quintals at one mandi.
///
/// [price] is the modal price (Rs/q); [minPrice]/[maxPrice] give the range.
/// [roadKm] is required for [OwnVehicle] and [SharedTruck].
/// Throws [ArgumentError] for a quantity <= 0 or a price <= 0: a mandi without a
/// recent price must be listed as "no recent price", never priced at Rs 0.
NetBreakdown calculateNetReturn({
  required double quantityQ,
  required double price,
  double? minPrice,
  double? maxPrice,
  double? roadKm,
  required CostSettings costs,
  required Transport transport,
}) {
  if (!quantityQ.isFinite || quantityQ <= 0) {
    throw ArgumentError.value(quantityQ, 'quantityQ', 'must be more than 0');
  }
  if (!price.isFinite || price <= 0) throw ArgumentError.value(price, 'price', 'must be more than 0');
  if ((transport is OwnVehicle || transport is SharedTruck) && (roadKm == null || !roadKm.isFinite || roadKm < 0)) {
    throw ArgumentError.value(roadKm, 'roadKm', 'needed for a vehicle');
  }
  if ((transport is FixedTransport && transport.rupees < 0) || (transport is QuotedTransport && transport.rupees < 0)) {
    throw ArgumentError.value(transport, 'transport', 'price must be >= 0');
  }

  final (transportRs, trips) = _transport(quantityQ, roadKm, transport);
  final hamali = (quantityQ * costs.hamaliPerQ).round();
  final weighing = (quantityQ * costs.weighingPerQ).round();
  final misc = (quantityQ * costs.miscPerQ).round();
  final fixedCosts = transportRs + hamali + weighing + misc;

  // gross, commission and fee depend on the price: worked out per price
  ({int gross, int commission, int fee, int net}) at(double p) {
    final exact = quantityQ * p;
    final gross = exact.round();
    final commission = (exact * costs.commissionPct / 100).round();
    final fee = (exact * costs.marketFeePct / 100).round();
    return (gross: gross, commission: commission, fee: fee, net: gross - fixedCosts - commission - fee);
  }

  final m = at(price);
  final lo = at(_valid(minPrice) ?? price).net, hi = at(_valid(maxPrice) ?? price).net;

  int? ownT, ownNet;
  if (transport is SharedTruck) {
    ownT = _transport(quantityQ, roadKm, OwnVehicle(transport.vehicle)).$1;
    ownNet = m.net + transportRs - ownT;
  }

  return NetBreakdown(
    quantityQ: quantityQ,
    price: price,
    gross: m.gross,
    transport: transportRs,
    trips: trips,
    hamali: hamali,
    weighing: weighing,
    misc: misc,
    commission: m.commission,
    marketFee: m.fee,
    net: m.net,
    netPerQ: (m.net / quantityQ).round(),
    low: math.min(lo, hi),
    high: math.max(lo, hi),
    ownVehicleTransport: ownT,
    ownVehicleNet: ownNet,
  );
}

double? _valid(double? p) => p != null && p.isFinite && p > 0 ? p : null;

/// Cost of one trip: distance x rate, but never below the minimum charge.
double tripCost(VehicleType v, double km) => math.max(km * v.ratePerKm, v.minCharge);

/// The vehicle that makes the trip (null for a typed-in transport cost or quote).
VehicleType? vehicleOf(Transport t) => switch (t) {
      OwnVehicle(:final vehicle) => vehicle,
      SharedTruck(:final vehicle) => vehicle,
      FixedTransport() || QuotedTransport() => null,
    };

/// Travel minutes for [km]: at the vehicle's average speed when there is one,
/// else the routing service's (car) time.
double travelMinutes(double km, double carMinutes, Transport t) {
  final v = vehicleOf(t);
  return v == null || v.avgSpeedKmh <= 0 ? carMinutes : km / v.avgSpeedKmh * 60;
}

/// Trips needed for [quantityQ] (a hair of tolerance so 40.0/40 is 1 trip).
int tripsNeeded(double quantityQ, double capacityQ) => (quantityQ / capacityQ - 1e-9).ceil();

(int, int) _transport(double q, double? km, Transport t) {
  switch (t) {
    case FixedTransport(:final rupees):
      return (rupees, 0);
    case OwnVehicle(:final vehicle):
      final trips = tripsNeeded(q, vehicle.capacityQ);
      return ((trips * tripCost(vehicle, km!)).round(), trips);
    case SharedTruck(:final vehicle, :final totalLoadQ):
      final load = totalLoadQ ?? defaultSharedLoad(q, vehicle);
      final vehicles = tripsNeeded(load, vehicle.capacityQ);
      final total = (vehicles * tripCost(vehicle, km!)).round();
      return (myShareOf(total, q, load), vehicles);
    case QuotedTransport(:final rupees, :final totalLoadQ):
      return (totalLoadQ == null ? rupees : myShareOf(rupees, q, totalLoadQ), 0);
  }
}

// ------------------------------------------------------------------ candidates

enum DistanceKind {
  /// Road distance from OpenRouteService (or set by hand).
  road,

  /// Server could not route: straight line x 1.3.
  estimate,

  /// Not fetched (offline): straight line x 1.3 worked out on the phone.
  approx,
}

/// A mandi to compare (`compare_candidates` row + road distance once known).
class Candidate {
  const Candidate({
    required this.mandiId,
    required this.mandiName,
    required this.district,
    this.state = '',
    this.lat,
    this.lng,
    required this.variety,
    this.grade = '',
    required this.arrivalDate,
    required this.modalPrice,
    this.minPrice,
    this.maxPrice,
    this.daysOld = 0,
    required this.straightKm,
    this.roadKm,
    this.roadMinutes,
    this.roadEstimated = false,
  });

  final int mandiId;
  final String mandiName, district, state, variety, grade;
  final double? lat, lng;
  final DateTime arrivalDate;
  final double? modalPrice, minPrice, maxPrice;
  final int daysOld;
  final double straightKm;
  final double? roadKm, roadMinutes;

  /// The server's straight-line estimate (routing service unavailable).
  final bool roadEstimated;

  Candidate withRoad(double? km, double? minutes, {bool estimated = false}) => Candidate(
        mandiId: mandiId, mandiName: mandiName, district: district, state: state, lat: lat, lng: lng,
        variety: variety, grade: grade, arrivalDate: arrivalDate, modalPrice: modalPrice,
        minPrice: minPrice, maxPrice: maxPrice, daysOld: daysOld, straightKm: straightKm,
        roadKm: km, roadMinutes: minutes, roadEstimated: estimated,
      );

  /// Distance used for transport: road km, else straight line x 1.3 ("approx.").
  ({double km, double minutes, DistanceKind kind}) get distance {
    if (roadKm != null) {
      return (
        km: roadKm!,
        minutes: roadMinutes ?? roadKm! / kEstimateKmph * 60,
        kind: roadEstimated ? DistanceKind.estimate : DistanceKind.road,
      );
    }
    final km = (straightKm * kRoadFactor * 10).round() / 10;
    return (km: km, minutes: km / kEstimateKmph * 60, kind: DistanceKind.approx);
  }

  bool get stale => daysOld > kCompareStaleDays;

  factory Candidate.fromJson(Map<String, dynamic> j) => Candidate(
        mandiId: (j['mandi_id'] as num).toInt(),
        mandiName: j['mandi_name'] as String,
        district: (j['district'] as String?) ?? '',
        state: (j['state'] as String?) ?? '',
        lat: _d(j['lat']),
        lng: _d(j['lng']),
        variety: (j['variety'] as String?) ?? '',
        grade: (j['grade'] as String?) ?? '',
        arrivalDate: DateTime.parse(j['arrival_date'] as String),
        modalPrice: _d(j['modal_price']),
        minPrice: _d(j['min_price']),
        maxPrice: _d(j['max_price']),
        daysOld: (j['days_old'] as num?)?.toInt() ?? 0,
        straightKm: _d(j['straight_km']) ?? 0,
        roadKm: _d(j['road_km']),
        roadMinutes: _d(j['road_minutes']),
        roadEstimated: j['road_estimated'] == true,
      );

  Map<String, dynamic> toJson() => {
        'mandi_id': mandiId, 'mandi_name': mandiName, 'district': district, 'state': state,
        'lat': lat, 'lng': lng, 'variety': variety, 'grade': grade,
        'arrival_date': arrivalDate.toIso8601String().substring(0, 10),
        'modal_price': modalPrice, 'min_price': minPrice, 'max_price': maxPrice,
        'days_old': daysOld, 'straight_km': straightKm,
        'road_km': roadKm, 'road_minutes': roadMinutes, 'road_estimated': roadEstimated,
      };
}

/// Nearby mandi with no price in the last 14 days (`compare_no_recent`).
class NoRecentPrice {
  const NoRecentPrice({required this.mandiId, required this.mandiName, required this.district, this.lastDate});
  final int mandiId;
  final String mandiName, district;
  final DateTime? lastDate;

  factory NoRecentPrice.fromJson(Map<String, dynamic> j) => NoRecentPrice(
        mandiId: (j['mandi_id'] as num).toInt(),
        mandiName: j['mandi_name'] as String,
        district: (j['district'] as String?) ?? '',
        lastDate: j['last_date'] == null ? null : DateTime.parse(j['last_date'] as String),
      );

  Map<String, dynamic> toJson() => {
        'mandi_id': mandiId, 'mandi_name': mandiName, 'district': district,
        'last_date': lastDate?.toIso8601String().substring(0, 10),
      };
}

// ------------------------------------------------------------------ ranking

class CompareResult {
  const CompareResult({
    required this.candidate,
    required this.breakdown,
    required this.km,
    required this.minutes,
    required this.kind,
    required this.moreThanNearest,
    required this.extraMinutes,
    required this.isNearest,
    required this.transport,
  });

  /// How transport was priced for this mandi (a [QuotedTransport] = the farmer's quote).
  final Transport transport;
  bool get quoted => transport is QuotedTransport;

  final Candidate candidate;
  final NetBreakdown breakdown;
  final double km, minutes;
  final DistanceKind kind;

  /// Net minus the nearest mandi's net (negative = less).
  final int moreThanNearest;

  /// Extra travel time versus the nearest mandi (minutes, may be negative).
  final int extraMinutes;
  final bool isNearest;
}

class Comparison {
  const Comparison({required this.ranked, required this.noPrice});

  /// Best net first.
  final List<CompareResult> ranked;

  /// Candidates without a usable price, plus mandis with no recent price.
  final List<NoRecentPrice> noPrice;

  CompareResult? get best => ranked.isEmpty ? null : ranked.first;
  CompareResult? get nearest {
    for (final r in ranked) {
      if (r.isNearest) return r;
    }
    return null;
  }
}

/// Works out every candidate's net, ranks by net (ties: nearer first) and
/// compares each with the nearest mandi. Candidates without a price are moved to
/// [Comparison.noPrice] instead of being shown at Rs 0.
Comparison compareMandis(
  List<Candidate> candidates, {
  required double quantityQ,
  required CostSettings costs,
  required Transport transport,
  List<NoRecentPrice> noRecent = const [],
  Map<int, QuotedTransport> quotes = const {},
}) {
  final priced = <(Candidate, NetBreakdown)>[];
  final noPrice = <NoRecentPrice>[];
  for (final c in candidates) {
    final p = c.modalPrice;
    if (p == null || !p.isFinite || p <= 0) {
      noPrice.add(NoRecentPrice(mandiId: c.mandiId, mandiName: c.mandiName, district: c.district,
          lastDate: c.arrivalDate));
      continue;
    }
    final d = c.distance;
    priced.add((
      c,
      calculateNetReturn(quantityQ: quantityQ, price: p, minPrice: c.minPrice, maxPrice: c.maxPrice,
          roadKm: d.km, costs: costs, transport: quotes[c.mandiId] ?? transport),
    ));
  }
  for (final n in noRecent) {
    if (!noPrice.any((x) => x.mandiId == n.mandiId)) noPrice.add(n);
  }
  if (priced.isEmpty) return Comparison(ranked: const [], noPrice: noPrice);

  int byKm((Candidate, NetBreakdown) a, (Candidate, NetBreakdown) b) {
    final c = a.$1.distance.km.compareTo(b.$1.distance.km);
    return c != 0 ? c : a.$1.mandiId.compareTo(b.$1.mandiId);
  }

  final nearest = priced.reduce((a, b) => byKm(a, b) <= 0 ? a : b);
  double mins(Candidate c) => travelMinutes(c.distance.km, c.distance.minutes, transport);
  final nearestMin = mins(nearest.$1);
  priced.sort((a, b) {
    final c = b.$2.net.compareTo(a.$2.net);
    return c != 0 ? c : byKm(a, b);
  });
  return Comparison(
    ranked: [
      for (final (c, b) in priced)
        CompareResult(
          candidate: c,
          breakdown: b,
          km: c.distance.km,
          minutes: mins(c),
          kind: c.distance.kind,
          moreThanNearest: b.net - nearest.$2.net,
          extraMinutes: (mins(c) - nearestMin).round(),
          isNearest: identical(c, nearest.$1),
          transport: quotes[c.mandiId] ?? transport,
        ),
    ],
    noPrice: noPrice,
  );
}

/// Validates the quantity box: a number of quintals, more than 0, at most 9999.
double? parseCompareQuantity(String? s) {
  final v = double.tryParse((s ?? '').trim().replaceAll(',', ''));
  if (v == null || !v.isFinite || v <= 0 || v > 9999) return null;
  return v;
}

/// Google Maps directions from the farmer to the mandi.
Uri directionsUrl(double? fromLat, double? fromLng, double toLat, double toLng) => Uri.https(
      'www.google.com',
      '/maps/dir/',
      {
        'api': '1',
        if (fromLat != null && fromLng != null) 'origin': '$fromLat,$fromLng',
        'destination': '$toLat,$toLng',
        'travelmode': 'driving',
      },
    );

/// "1 h 20 min" / "45 min" (language-neutral numbers; units come from l10n).
({int hours, int minutes}) splitDuration(double minutes) {
  final m = minutes.round();
  return (hours: m ~/ 60, minutes: m % 60);
}
