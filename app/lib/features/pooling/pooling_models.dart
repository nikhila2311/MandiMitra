/// Rows of the Module 8 tables (supabase/migrations/003_pooling.sql).
library;

const kVehicleTypes = ['tractor', 'auto', 'mini_truck', 'lorry', 'other'];

enum TripStatus { open, full, completed, cancelled }

enum RequestStatus { pending, accepted, rejected, cancelled }

T _enum<T extends Enum>(List<T> values, Object? name, T fallback) =>
    values.firstWhere((v) => v.name == name, orElse: () => fallback);

double _d(Object? v) => (v as num?)?.toDouble() ?? 0;
double? _dn(Object? v) => (v as num?)?.toDouble();

/// 'HH:MM[:SS]' <-> minutes since midnight.
int parseTime(String s) {
  final p = s.split(':');
  return int.parse(p[0]) * 60 + int.parse(p[1]);
}

String formatTime(int minutes) =>
    '${(minutes ~/ 60).toString().padLeft(2, '0')}:${(minutes % 60).toString().padLeft(2, '0')}';

String formatDate(DateTime d) =>
    '${d.year.toString().padLeft(4, '0')}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

DateTime dateOnly(DateTime d) => DateTime(d.year, d.month, d.day);

class Mandi {
  const Mandi({required this.id, required this.name, required this.district, required this.state,
      this.lat, this.lng, this.geocodeStatus, this.nameTe});
  final int id;
  final String name, district, state;

  /// Telugu-script name (mandis.name_te, migration 014); null = use [name].
  final String? nameTe;
  final double? lat, lng;
  final String? geocodeStatus;

  /// Coordinates checked (geocode ok / set by hand).
  bool get locationVerified =>
      lat != null && lng != null && (geocodeStatus == 'ok' || geocodeStatus == 'manual');

  factory Mandi.fromJson(Map<String, dynamic> j) => Mandi(
        id: (j['id'] as num).toInt(),
        name: j['name'] as String,
        district: (j['district'] as String?) ?? '',
        state: (j['state'] as String?) ?? '',
        lat: _dn(j['lat']),
        lng: _dn(j['lng']),
        geocodeStatus: j['geocode_status'] as String?,
        nameTe: j['name_te'] as String?,
      );

  Map<String, dynamic> toJson() => {
        'id': id, 'name': name, 'district': district, 'state': state,
        'lat': lat, 'lng': lng, 'geocode_status': geocodeStatus, 'name_te': nameTe,
      };

  String get label => '$name ($district)';
}

class Trip {
  const Trip({
    this.id = 0,
    required this.ownerId,
    this.ownerName = '',
    required this.crop,
    required this.quantityQ,
    required this.mandiId,
    this.mandiName = '',
    required this.travelDate,
    required this.windowStart,
    required this.windowEnd,
    required this.pickupVillage,
    this.pickupLat,
    this.pickupLng,
    this.vehicleType = 'tractor',
    required this.capacityQ,
    this.costRs,
    this.acceptedQ = 0,
    this.status = TripStatus.open,
    this.notes,
  });

  final int id;
  final String ownerId, ownerName, crop;
  final double quantityQ;
  final int mandiId;
  final String mandiName;
  final DateTime travelDate;

  /// Minutes since midnight.
  final int windowStart, windowEnd;
  final String pickupVillage;
  final double? pickupLat, pickupLng;
  final String vehicleType;
  final double capacityQ;

  /// null = vehicle not hired yet.
  final int? costRs;

  /// Sum of accepted requests (kept by a DB trigger; visible to non-members).
  final double acceptedQ;
  final TripStatus status;
  final String? notes;

  bool get isClosed => status == TripStatus.cancelled || status == TripStatus.completed;

  factory Trip.fromJson(Map<String, dynamic> j) {
    final m = j['mandis'] as Map<String, dynamic>?;
    return Trip(
      id: (j['id'] as num).toInt(),
      ownerId: j['owner_id'] as String,
      ownerName: (j['owner_name'] as String?) ?? '',
      crop: j['crop'] as String,
      quantityQ: _d(j['quantity_q']),
      mandiId: (j['mandi_id'] as num).toInt(),
      mandiName: m == null ? '' : '${m['name']} (${m['district']})',
      travelDate: DateTime.parse(j['travel_date'] as String),
      windowStart: parseTime(j['window_start'] as String),
      windowEnd: parseTime(j['window_end'] as String),
      pickupVillage: j['pickup_village'] as String,
      pickupLat: _dn(j['pickup_lat']),
      pickupLng: _dn(j['pickup_lng']),
      vehicleType: (j['vehicle_type'] as String?) ?? 'other',
      capacityQ: _d(j['vehicle_capacity_q']),
      costRs: (j['vehicle_cost_rs'] as num?)?.toInt(),
      acceptedQ: _d(j['accepted_q']),
      status: _enum(TripStatus.values, j['status'], TripStatus.open),
      notes: j['notes'] as String?,
    );
  }

  /// Columns the app writes (owner_name, accepted_q, status, created_at are set by the DB).
  Map<String, dynamic> toInsertJson() => {
        'owner_id': ownerId,
        'crop': crop,
        'quantity_q': quantityQ,
        'mandi_id': mandiId,
        'travel_date': formatDate(travelDate),
        'window_start': formatTime(windowStart),
        'window_end': formatTime(windowEnd),
        'pickup_village': pickupVillage.trim(),
        'pickup_lat': pickupLat,
        'pickup_lng': pickupLng,
        'vehicle_type': vehicleType,
        'vehicle_capacity_q': capacityQ,
        'vehicle_cost_rs': costRs,
        'notes': (notes == null || notes!.trim().isEmpty) ? null : notes!.trim(),
      };
}

class TripRequest {
  const TripRequest({
    this.id = 0,
    required this.tripId,
    required this.requesterId,
    this.requesterName = '',
    required this.quantityQ,
    required this.pickupVillage,
    this.pickupLat,
    this.pickupLng,
    this.message,
    this.status = RequestStatus.pending,
    this.trip,
  });

  final int id, tripId;
  final String requesterId, requesterName;
  final double quantityQ;
  final String pickupVillage;
  final double? pickupLat, pickupLng;
  final String? message;
  final RequestStatus status;

  /// Embedded trip (in "my requests" lists).
  final Trip? trip;

  factory TripRequest.fromJson(Map<String, dynamic> j) => TripRequest(
        id: (j['id'] as num).toInt(),
        tripId: (j['trip_id'] as num).toInt(),
        requesterId: j['requester_id'] as String,
        requesterName: (j['requester_name'] as String?) ?? '',
        quantityQ: _d(j['quantity_q']),
        pickupVillage: j['pickup_village'] as String,
        pickupLat: _dn(j['pickup_lat']),
        pickupLng: _dn(j['pickup_lng']),
        message: j['message'] as String?,
        status: _enum(RequestStatus.values, j['status'], RequestStatus.pending),
        trip: j['trips'] is Map<String, dynamic> ? Trip.fromJson(j['trips']) : null,
      );
}

class TripContact {
  const TripContact({required this.tripId, required this.userId, required this.phone});
  final int tripId;
  final String userId, phone;

  factory TripContact.fromJson(Map<String, dynamic> j) => TripContact(
        tripId: (j['trip_id'] as num).toInt(),
        userId: j['user_id'] as String,
        phone: j['phone'] as String,
      );
}

/// Everything the trip detail screen shows. Rows are already filtered by RLS.
class TripDetail {
  const TripDetail({required this.trip, this.requests = const [], this.contacts = const []});
  final Trip trip;
  final List<TripRequest> requests;
  final List<TripContact> contacts;

  List<TripRequest> get accepted =>
      requests.where((r) => r.status == RequestStatus.accepted).toList();
  List<TripRequest> get pending =>
      requests.where((r) => r.status == RequestStatus.pending).toList();

  TripRequest? requestOf(String userId) {
    for (final r in requests) {
      if (r.requesterId == userId) return r;
    }
    return null;
  }

  /// Owner, or a requester whose request is accepted.
  bool isConfirmedMember(String userId) =>
      userId == trip.ownerId || accepted.any((r) => r.requesterId == userId);
}
