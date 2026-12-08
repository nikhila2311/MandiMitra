import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'status_models.dart';

/// Live mandi status + tips (012_mandi_status.sql). All writes go through RPCs that
/// raise 'code: detail' refusals; those come back as [StatusException].
abstract class MandiStatusRepository {
  Future<MandiStatus> status(int mandiId);

  /// Only mandis with a live status are in the map.
  Future<Map<int, MandiStatus>> statusMany(List<int> mandiIds);
  Future<List<MandiReport>> reports(int mandiId);
  Future<List<MandiPost>> posts(int mandiId);
  Future<MandiPlace?> place(int mandiId);

  Future<void> submitReport(int mandiId, double lat, double lng, ReportDraft d);
  Future<void> vote(int reportId, bool stillTrue, double lat, double lng);
  Future<void> createPost(int mandiId, String text, String? crop);
  Future<void> deletePost(int postId);

  /// true when this flag hid the post.
  Future<bool> flagPost(int postId, FlagReason reason);

  /// Realtime: ids of mandis whose reports / votes / tips changed ([mandiId] null = any).
  Stream<int> activity({int? mandiId});
}

class SupabaseMandiStatusRepository implements MandiStatusRepository {
  SupabaseMandiStatusRepository(this._db);
  final SupabaseClient _db;
  static const _timeout = Duration(seconds: 20);

  List<Map<String, dynamic>> _rows(Object? data) => (data as List).cast<Map<String, dynamic>>();

  Future<T> _run<T>(Future<T> Function() f) async {
    try {
      return await f().timeout(_timeout);
    } catch (e) {
      throw mapStatusError(e);
    }
  }

  @override
  Future<MandiStatus> status(int mandiId) => _run(() async {
        final rows = _rows(await _db.rpc('mandi_status', params: {'p_mandi_id': mandiId}));
        return rows.isEmpty ? MandiStatus(mandiId: mandiId) : MandiStatus.fromJson(rows.first);
      });

  @override
  Future<Map<int, MandiStatus>> statusMany(List<int> mandiIds) => _run(() async {
        if (mandiIds.isEmpty) return const <int, MandiStatus>{};
        final rows = _rows(await _db.rpc('mandi_status_many', params: {'p_mandi_ids': mandiIds}));
        return {for (final r in rows.map(MandiStatus.fromJson)) r.mandiId: r};
      });

  @override
  Future<List<MandiReport>> reports(int mandiId) => _run(() async =>
      _rows(await _db.rpc('mandi_reports_recent', params: {'p_mandi_id': mandiId})).map(MandiReport.fromJson).toList());

  @override
  Future<List<MandiPost>> posts(int mandiId) => _run(() async =>
      _rows(await _db.rpc('mandi_posts_recent', params: {'p_mandi_id': mandiId})).map(MandiPost.fromJson).toList());

  @override
  Future<MandiPlace?> place(int mandiId) => _run(() async {
        final r = await _db.from('mandis').select('id, name, lat, lng, geocode_status').eq('id', mandiId).maybeSingle();
        return r == null ? null : MandiPlace.fromJson(r);
      });

  @override
  Future<void> submitReport(int mandiId, double lat, double lng, ReportDraft d) => _run(() async {
        final note = d.note.trim();
        await _db.rpc('submit_mandi_report', params: {
          'p_mandi_id': mandiId,
          'p_lat': lat,
          'p_lng': lng,
          'p_crowd_level': d.crowd!.db,
          'p_market_open': d.marketOpen,
          'p_vehicles_waiting': d.vehiclesWaiting,
          'p_unload_wait_min': d.unloadWaitMin,
          'p_buyers_active': d.buyersActive,
          'p_note': note.isEmpty ? null : note,
        });
      });

  @override
  Future<void> vote(int reportId, bool stillTrue, double lat, double lng) => _run(() async {
        await _db.rpc('vote_mandi_report',
            params: {'p_report_id': reportId, 'p_still_true': stillTrue, 'p_lat': lat, 'p_lng': lng});
      });

  @override
  Future<void> createPost(int mandiId, String text, String? crop) => _run(() async {
        await _db.rpc('create_mandi_post', params: {'p_mandi_id': mandiId, 'p_text': text.trim(), 'p_crop': crop});
      });

  @override
  Future<void> deletePost(int postId) => _run(() async {
        await _db.rpc('delete_mandi_post', params: {'p_post_id': postId});
      });

  @override
  Future<bool> flagPost(int postId, FlagReason reason) => _run(() async {
        final r = await _db.rpc('flag_mandi_post', params: {'p_post_id': postId, 'p_reason': reason.db});
        return r == true;
      });

  @override
  Stream<int> activity({int? mandiId}) {
    RealtimeChannel? channel;
    final ctrl = StreamController<int>();
    ctrl.onListen = () {
      channel = _db
          .channel('mandi-activity-${mandiId ?? 'all'}-${DateTime.now().microsecondsSinceEpoch}')
          .onPostgresChanges(
            event: PostgresChangeEvent.all,
            schema: 'public',
            table: 'mandi_activity',
            filter: mandiId == null
                ? null
                : PostgresChangeFilter(type: PostgresChangeFilterType.eq, column: 'mandi_id', value: mandiId),
            callback: (p) {
              final id = (p.newRecord['mandi_id'] ?? p.oldRecord['mandi_id']) as num?;
              if (id != null && !ctrl.isClosed) ctrl.add(id.toInt());
            },
          )
          .subscribe();
    };
    ctrl.onCancel = () async {
      final c = channel;
      if (c != null) await _db.removeChannel(c);
      await ctrl.close();
    };
    return ctrl.stream;
  }
}

final mandiStatusRepositoryProvider = Provider<MandiStatusRepository>(
  (ref) => SupabaseMandiStatusRepository(Supabase.instance.client),
);
