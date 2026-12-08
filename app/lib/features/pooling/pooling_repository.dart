import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'pooling_models.dart';

/// Errors the database rules raise (trigger messages start with these codes).
enum PoolingErrorCode { ownTrip, tripNotOpen, overCapacity, notAllowed, tripClosed, notFound }

class PoolingException implements Exception {
  const PoolingException(this.code);
  final PoolingErrorCode code;
  @override
  String toString() => 'PoolingException(${code.name})';
}

/// Maps a Postgres/PostgREST error to a [PoolingException], or returns [e] unchanged.
Object mapPoolingError(Object e) {
  final msg = e is PostgrestException ? e.message : e.toString();
  const codes = {
    'own_trip': PoolingErrorCode.ownTrip,
    'trip_not_open': PoolingErrorCode.tripNotOpen,
    'over_capacity': PoolingErrorCode.overCapacity,
    'trips_within_capacity': PoolingErrorCode.overCapacity,
    'not_allowed': PoolingErrorCode.notAllowed,
    'trip_closed': PoolingErrorCode.tripClosed,
    'row-level security': PoolingErrorCode.notAllowed,
  };
  for (final e in codes.entries) {
    if (msg.contains(e.key)) return PoolingException(e.value);
  }
  return e;
}

class PoolingOverview {
  const PoolingOverview({this.myTrips = const [], this.myRequests = const [], this.pendingByTrip = const {}});
  final List<Trip> myTrips;
  final List<TripRequest> myRequests;
  final Map<int, int> pendingByTrip;
}

/// A request I send (or re-send) for a trip.
class SeatRequest {
  const SeatRequest({
    required this.tripId,
    required this.quantityQ,
    required this.pickupVillage,
    this.pickupLat,
    this.pickupLng,
    this.message,
    required this.phone,
  });
  final int tripId;
  final double quantityQ;
  final String pickupVillage;
  final double? pickupLat, pickupLng;
  final String? message;
  final String phone;
}

abstract class PoolingRepository {
  Future<List<Mandi>> mandis();
  Future<PoolingOverview> overview(String userId);
  Future<List<Trip>> openTrips({required int mandiId, required DateTime date});
  Future<TripDetail> tripDetail(int tripId);

  /// Inserts the trip and my contact phone; returns the new trip id.
  Future<int> postTrip(Trip trip, String phone);
  Future<void> requestSeat(String userId, SeatRequest r);
  Future<void> setRequestStatus(int requestId, RequestStatus status);
  Future<void> setTripStatus(int tripId, TripStatus status);

  /// Emits whenever a trip or request I can see changes (Supabase Realtime).
  Stream<int> changes();
}

const _tripCols = '*, mandis(name, district)';

class SupabasePoolingRepository implements PoolingRepository {
  SupabasePoolingRepository(this._db);
  final SupabaseClient _db;

  Future<T> _run<T>(Future<T> Function() f) async {
    try {
      return await f();
    } catch (e) {
      throw mapPoolingError(e);
    }
  }

  @override
  Future<List<Mandi>> mandis() => _run(() async {
        final rows = await _db.from('mandis').select('id, name, district, state, lat, lng, geocode_status, name_te').order('name');
        return rows.map(Mandi.fromJson).toList();
      });

  @override
  Future<PoolingOverview> overview(String userId) => _run(() async {
        final trips = (await _db
                .from('trips')
                .select(_tripCols)
                .eq('owner_id', userId)
                .order('travel_date', ascending: false)
                .limit(50))
            .map(Trip.fromJson)
            .toList();
        final reqs = (await _db
                .from('trip_requests')
                .select('*, trips($_tripCols)')
                .eq('requester_id', userId)
                .order('created_at', ascending: false)
                .limit(50))
            .map(TripRequest.fromJson)
            .toList();
        final pending = <int, int>{};
        if (trips.isNotEmpty) {
          final rows = await _db
              .from('trip_requests')
              .select('trip_id')
              .inFilter('trip_id', trips.map((t) => t.id).toList())
              .eq('status', 'pending');
          for (final r in rows) {
            final id = (r['trip_id'] as num).toInt();
            pending[id] = (pending[id] ?? 0) + 1;
          }
        }
        return PoolingOverview(myTrips: trips, myRequests: reqs, pendingByTrip: pending);
      });

  @override
  Future<List<Trip>> openTrips({required int mandiId, required DateTime date}) => _run(() async {
        final rows = await _db
            .from('trips')
            .select(_tripCols)
            .eq('status', 'open')
            .eq('mandi_id', mandiId)
            .eq('travel_date', formatDate(date));
        return rows.map(Trip.fromJson).toList();
      });

  @override
  Future<TripDetail> tripDetail(int tripId) => _run(() async {
        final t = await _db.from('trips').select(_tripCols).eq('id', tripId).maybeSingle();
        if (t == null) throw const PoolingException(PoolingErrorCode.notFound);
        final reqs = await _db.from('trip_requests').select().eq('trip_id', tripId).order('created_at');
        final contacts = await _db.from('trip_contacts').select().eq('trip_id', tripId);
        return TripDetail(
          trip: Trip.fromJson(t),
          requests: reqs.map(TripRequest.fromJson).toList(),
          contacts: contacts.map(TripContact.fromJson).toList(),
        );
      });

  @override
  Future<int> postTrip(Trip trip, String phone) => _run(() async {
        final row = await _db.from('trips').insert(trip.toInsertJson()).select('id').single();
        final id = (row['id'] as num).toInt();
        await _db.from('trip_contacts').upsert({'trip_id': id, 'user_id': trip.ownerId, 'phone': phone});
        return id;
      });

  @override
  Future<void> requestSeat(String userId, SeatRequest r) => _run(() async {
        final fields = {
          'quantity_q': r.quantityQ,
          'pickup_village': r.pickupVillage.trim(),
          'pickup_lat': r.pickupLat,
          'pickup_lng': r.pickupLng,
          'message': (r.message == null || r.message!.trim().isEmpty) ? null : r.message!.trim(),
        };
        final existing = await _db
            .from('trip_requests')
            .select('id, status')
            .eq('trip_id', r.tripId)
            .eq('requester_id', userId)
            .maybeSingle();
        if (existing == null) {
          await _db.from('trip_requests').insert({...fields, 'trip_id': r.tripId, 'requester_id': userId});
        } else {
          // re-send a cancelled request, or edit a pending one
          await _db
              .from('trip_requests')
              .update({...fields, 'status': 'pending'}).eq('id', (existing['id'] as num).toInt());
        }
        await _db.from('trip_contacts').upsert({'trip_id': r.tripId, 'user_id': userId, 'phone': r.phone});
      });

  @override
  Future<void> setRequestStatus(int requestId, RequestStatus status) => _run(() async {
        await _db.from('trip_requests').update({'status': status.name}).eq('id', requestId);
      });

  @override
  Future<void> setTripStatus(int tripId, TripStatus status) => _run(() async {
        await _db.from('trips').update({'status': status.name}).eq('id', tripId);
      });

  @override
  Stream<int> changes() {
    late final RealtimeChannel channel;
    var n = 0;
    final ctrl = StreamController<int>();
    void bump(PostgresChangePayload _) {
      if (!ctrl.isClosed) ctrl.add(++n);
    }

    ctrl.onListen = () {
      channel = _db
          .channel('pooling-${DateTime.now().microsecondsSinceEpoch}')
          .onPostgresChanges(event: PostgresChangeEvent.all, schema: 'public', table: 'trips', callback: bump)
          .onPostgresChanges(
              event: PostgresChangeEvent.all, schema: 'public', table: 'trip_requests', callback: bump)
          .subscribe();
    };
    ctrl.onCancel = () async {
      await _db.removeChannel(channel);
      await ctrl.close();
    };
    return ctrl.stream;
  }
}

final poolingRepositoryProvider = Provider<PoolingRepository>(
  (ref) => SupabasePoolingRepository(Supabase.instance.client),
);
