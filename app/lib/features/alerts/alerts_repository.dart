import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'alert_models.dart';

/// Rule limit hit on the server (another phone added rules meanwhile).
class RuleLimitException implements Exception {
  const RuleLimitException();
}

/// Module 9 tables (010_alerts.sql). RLS: the signed-in farmer's rows only.
abstract class AlertsRepository {
  Future<List<AlertRule>> fetchRules(String userId);

  /// Insert-or-update by id. Null when the server kept a newer edit (last write
  /// wins). Throws [RuleLimitException] past 10 rules.
  Future<AlertRule?> upsertRule(AlertRule r);
  Future<void> deleteRule(String id);

  /// Null = never saved (defaults apply).
  Future<NotificationPrefs?> fetchPrefs(String userId);
  Future<void> savePrefs(String userId, NotificationPrefs p);

  /// Newest first.
  Future<List<AppNotification>> fetchInbox(String userId, {int limit = 100});
  Future<void> markRead(List<int> ids, DateTime at);

  Future<void> registerToken(String token, {required String platform, String? appVersion});
  Future<void> deleteToken(String token);

  /// Emits when one of my notifications is added or changed (Realtime).
  Stream<void> inboxChanges(String userId);
}

const _ruleCols = '*, mandis(name)';

class SupabaseAlertsRepository implements AlertsRepository {
  SupabaseAlertsRepository(this._db);
  final SupabaseClient _db;
  static const _timeout = Duration(seconds: 20);

  @override
  Future<List<AlertRule>> fetchRules(String userId) async {
    final rows = await _db
        .from('alert_rules')
        .select(_ruleCols)
        .eq('user_id', userId)
        .order('created_at')
        .timeout(_timeout);
    return [for (final r in rows) AlertRule.fromJson({...r, 'synced': true})];
  }

  @override
  Future<AlertRule?> upsertRule(AlertRule r) async {
    try {
      final rows =
          await _db.from('alert_rules').upsert(r.toDb(), onConflict: 'id').select(_ruleCols).timeout(_timeout);
      return rows.isEmpty ? null : AlertRule.fromJson({...rows.first, 'synced': true});
    } on PostgrestException catch (e) {
      if (e.message.contains('rule_limit')) throw const RuleLimitException();
      rethrow;
    }
  }

  @override
  Future<void> deleteRule(String id) => _db.from('alert_rules').delete().eq('id', id).timeout(_timeout);

  @override
  Future<NotificationPrefs?> fetchPrefs(String userId) async {
    final r = await _db.from('notification_prefs').select().eq('user_id', userId).maybeSingle().timeout(_timeout);
    return r == null ? null : NotificationPrefs.fromJson(r);
  }

  @override
  Future<void> savePrefs(String userId, NotificationPrefs p) => _db
      .from('notification_prefs')
      .upsert({...p.toDb(), 'user_id': userId}, onConflict: 'user_id').timeout(_timeout);

  @override
  Future<List<AppNotification>> fetchInbox(String userId, {int limit = 100}) async {
    final rows = await _db
        .from('notifications')
        .select('id, type, title, body, data, created_at, read_at')
        .eq('user_id', userId)
        .order('created_at', ascending: false)
        .limit(limit)
        .timeout(_timeout);
    return [for (final r in rows) AppNotification.fromJson(r)];
  }

  @override
  Future<void> markRead(List<int> ids, DateTime at) async {
    if (ids.isEmpty) return;
    await _db
        .from('notifications')
        .update({'read_at': at.toUtc().toIso8601String()})
        .inFilter('id', ids)
        .isFilter('read_at', null)
        .timeout(_timeout);
  }

  @override
  Future<void> registerToken(String token, {required String platform, String? appVersion}) => _db.rpc(
        'register_device_token',
        params: {'p_token': token, 'p_platform': platform, 'p_app_version': appVersion},
      ).timeout(_timeout);

  @override
  Future<void> deleteToken(String token) =>
      _db.from('device_tokens').delete().eq('token', token).timeout(_timeout);

  @override
  Stream<void> inboxChanges(String userId) {
    late final StreamController<void> ctrl;
    RealtimeChannel? channel;
    ctrl = StreamController<void>(
      onListen: () {
        channel = _db
            .channel('inbox-$userId-${DateTime.now().microsecondsSinceEpoch}')
            .onPostgresChanges(
              event: PostgresChangeEvent.all,
              schema: 'public',
              table: 'notifications',
              filter: PostgresChangeFilter(type: PostgresChangeFilterType.eq, column: 'user_id', value: userId),
              callback: (_) => ctrl.add(null),
            )
            .subscribe();
      },
      onCancel: () async {
        final c = channel;
        if (c != null) await _db.removeChannel(c);
      },
    );
    return ctrl.stream;
  }
}

final alertsRepositoryProvider =
    Provider<AlertsRepository>((ref) => SupabaseAlertsRepository(Supabase.instance.client));
