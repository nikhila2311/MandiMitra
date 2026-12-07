import 'dart:async';
import 'dart:convert';
import 'dart:math';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/errors.dart';
import '../../core/locale.dart';
import '../auth/session.dart';
import '../pooling/pooling_providers.dart' show clockProvider;
import 'alert_logic.dart';
import 'alert_models.dart';
import 'alerts_local.dart';
import 'alerts_repository.dart';

String newRuleId([Random? r]) {
  final rnd = r ?? Random.secure();
  final b = List<int>.generate(16, (_) => rnd.nextInt(256));
  b[6] = (b[6] & 0x0f) | 0x40;
  b[8] = (b[8] & 0x3f) | 0x80;
  final h = b.map((x) => x.toRadixString(16).padLeft(2, '0')).join();
  return '${h.substring(0, 8)}-${h.substring(8, 12)}-${h.substring(12, 16)}-${h.substring(16, 20)}-${h.substring(20)}';
}

// =================================================================== rules

class RulesState {
  const RulesState({this.rules = const [], this.syncing = false, this.lastError, this.limitHit = false});

  /// Oldest first (creation order).
  final List<AlertRule> rules;
  final bool syncing;
  final Object? lastError;

  /// The server refused a rule (another phone used up the 10).
  final bool limitHit;

  int get unsynced => rules.where((r) => !r.synced).length;
  AlertRule? byId(String id) => rules.where((r) => r.id == id).firstOrNull;
  bool get atLimit => rules.length >= kMaxRules;
}

List<AlertRule> _sortRules(List<AlertRule> rs) => [...rs]..sort((a, b) => a.createdAt.compareTo(b.createdAt));

/// Offline-first rules: saved on the phone at once, then pushed (same pattern as
/// My Sales: client uuid, last-write-wins on updated_at, queued deletes).
class RulesController extends Notifier<RulesState> {
  String? get _uid => ref.read(sessionProvider).userId;
  Future<void>? _running;
  bool _again = false;

  @override
  RulesState build() {
    final uid = ref.watch(sessionProvider.select((s) => s.userId));
    ref.listen(sessionProvider.select((s) => s.offline), (was, now) {
      if (was == true && now == false) sync();
    });
    if (uid == null) return const RulesState();
    Future.microtask(sync);
    return RulesState(rules: _sortRules(_readLocal(uid)));
  }

  List<AlertRule> _readLocal(String uid) {
    final s = ref.read(sharedPrefsProvider).getString(rulesKey(uid));
    if (s == null) return [];
    try {
      return [for (final j in jsonDecode(s) as List) AlertRule.fromJson(j as Map<String, dynamic>)];
    } catch (_) {
      return [];
    }
  }

  List<String> _deleted(String uid) => ref.read(sharedPrefsProvider).getStringList(rulesDeletedKey(uid)) ?? const [];

  Future<void> _write(String uid, List<AlertRule> rules, [List<String>? deleted]) async {
    final sp = ref.read(sharedPrefsProvider);
    await sp.setString(rulesKey(uid), jsonEncode([for (final r in rules) r.toLocal()]));
    if (deleted != null) await sp.setStringList(rulesDeletedKey(uid), deleted);
  }

  void _set(List<AlertRule> rules, {bool? syncing, Object? error, bool? limitHit}) {
    if (!ref.mounted) return;
    state = RulesState(
      rules: _sortRules(rules),
      syncing: syncing ?? state.syncing,
      lastError: error,
      limitHit: limitHit ?? state.limitHit,
    );
  }

  /// A fresh rule for the signed-in user (not saved).
  AlertRule draft({required String crop, RuleType type = RuleType.above, double threshold = 0}) {
    final now = ref.read(clockProvider)();
    return AlertRule(
      id: newRuleId(),
      userId: _uid ?? '',
      type: type,
      crop: crop,
      threshold: threshold,
      radiusKm: kDefaultRuleRadiusKm,
      createdAt: now,
      updatedAt: now,
    );
  }

  /// Saves on the phone now, then syncs. Throws [RuleLimitException] when a new
  /// rule would be the 11th.
  Future<AlertRule> save(AlertRule r) async {
    final uid = _uid;
    if (uid == null) throw StateError('not signed in');
    final prev = state.byId(r.id);
    if (prev == null && state.atLimit) throw const RuleLimitException();
    final now = ref.read(clockProvider)();
    var at = now;
    if (prev != null && !at.isAfter(prev.updatedAt)) at = prev.updatedAt.add(const Duration(milliseconds: 1));
    final saved = r.copyWith(updatedAt: at, synced: false);
    final list = [for (final x in state.rules) if (x.id != r.id) x, saved];
    _set(list, limitHit: false);
    await _write(uid, list);
    unawaited(sync());
    return saved;
  }

  Future<void> setActive(String id, bool active) async {
    final r = state.byId(id);
    if (r == null || r.active == active) return;
    await save(r.copyWith(active: active));
  }

  Future<void> delete(String id) async {
    final uid = _uid;
    if (uid == null) return;
    final list = [for (final x in state.rules) if (x.id != id) x];
    final del = {..._deleted(uid), id}.toList();
    _set(list, limitHit: false);
    await _write(uid, list, del);
    unawaited(sync());
  }

  Future<void> sync() {
    if (_running != null) {
      _again = true;
      return _running!;
    }
    return _running = _syncLoop().whenComplete(() => _running = null);
  }

  Future<void> _syncLoop() async {
    var passes = 0;
    do {
      _again = false;
      await _syncOnce();
    } while (_again && ref.mounted && ++passes < 3);
  }

  Future<void> _syncOnce() async {
    final uid = _uid;
    if (uid == null || !ref.mounted) return;
    final repo = ref.read(alertsRepositoryProvider);
    _set(state.rules, syncing: true, error: state.lastError);
    var limitHit = false;
    try {
      // 1. deletes first: they free slots for new rules
      for (final id in _deleted(uid).toList()) {
        await repo.deleteRule(id);
        await ref.read(sharedPrefsProvider).setStringList(rulesDeletedKey(uid), [..._deleted(uid)]..remove(id));
      }
      // 2. my unsynced edits
      for (final r in state.rules.where((r) => !r.synced).toList()) {
        AlertRule? stored;
        try {
          stored = await repo.upsertRule(r);
        } on RuleLimitException {
          // the server has 10 already: drop this phone-only rule, tell the farmer
          limitHit = true;
          final list = [for (final x in state.rules) if (x.id != r.id) x];
          _set(list, limitHit: true);
          await _write(uid, list);
          continue;
        }
        stored ??= await _fetchOne(repo, uid, r.id);
        if (!ref.mounted) return;
        _replace(uid, r, stored);
      }
      // 3. pull
      final server = await repo.fetchRules(uid);
      if (!ref.mounted || _uid != uid) return;
      final del = _deleted(uid).toSet();
      final local = {for (final r in state.rules) r.id: r};
      final merged = <AlertRule>[];
      for (final srv in server) {
        if (del.contains(srv.id)) continue;
        final mine = local.remove(srv.id);
        merged.add(mine != null && !mine.synced && mine.updatedAt.isAfter(srv.updatedAt)
            ? mine
            : srv.copyWith(mandiName: () => srv.mandiName ?? mine?.mandiName));
      }
      merged.addAll(local.values.where((r) => !r.synced));
      _set(merged, syncing: false, error: null, limitHit: limitHit || state.limitHit);
      await _write(uid, merged);
      if (merged.any((r) => !r.synced)) _again = true;
    } catch (e) {
      if (!ref.mounted) return;
      _set(state.rules, syncing: false, error: e);
      _again = false;
      if (isNetworkError(e)) ref.read(sessionProvider.notifier).markOffline();
    }
  }

  Future<AlertRule?> _fetchOne(AlertsRepository repo, String uid, String id) async =>
      (await repo.fetchRules(uid)).where((r) => r.id == id).firstOrNull;

  void _replace(String uid, AlertRule sent, AlertRule? stored) {
    final cur = state.byId(sent.id);
    if (cur == null) return;
    if (cur.updatedAt.isAfter(sent.updatedAt)) return; // newer local edit meanwhile
    final next = stored == null
        ? cur.copyWith(synced: true)
        : stored.copyWith(synced: true, mandiName: () => stored.mandiName ?? cur.mandiName);
    final list = [for (final x in state.rules) if (x.id != sent.id) x, next];
    _set(list);
    unawaited(_write(uid, list));
  }
}

final rulesProvider = NotifierProvider<RulesController, RulesState>(RulesController.new);

// =================================================================== prefs

class PrefsController extends Notifier<NotificationPrefs> {
  String? get _uid => ref.read(sessionProvider).userId;

  @override
  NotificationPrefs build() {
    final uid = ref.watch(sessionProvider.select((s) => s.userId));
    ref.listen(sessionProvider.select((s) => s.offline), (was, now) {
      if (was == true && now == false) sync();
    });
    if (uid == null) return const NotificationPrefs();
    Future.microtask(sync);
    final s = ref.read(sharedPrefsProvider).getString(prefsKey(uid));
    if (s == null) return const NotificationPrefs();
    try {
      return NotificationPrefs.fromJson(jsonDecode(s) as Map<String, dynamic>);
    } catch (_) {
      return const NotificationPrefs();
    }
  }

  bool get dirty {
    final uid = _uid;
    return uid != null && (ref.read(sharedPrefsProvider).getBool(prefsDirtyKey(uid)) ?? false);
  }

  /// Applied and kept on the phone at once; pushed now or when back online.
  Future<void> set(NotificationPrefs p) async {
    final uid = _uid;
    if (uid == null || p == state) return;
    state = p;
    final sp = ref.read(sharedPrefsProvider);
    await sp.setString(prefsKey(uid), jsonEncode(p.toDb()));
    await sp.setBool(prefsDirtyKey(uid), true);
    await sync();
  }

  /// Push a local change, else pull the server copy.
  Future<void> sync() async {
    final uid = _uid;
    if (uid == null) return;
    final sp = ref.read(sharedPrefsProvider);
    final repo = ref.read(alertsRepositoryProvider);
    try {
      if (sp.getBool(prefsDirtyKey(uid)) ?? false) {
        final sent = state;
        await repo.savePrefs(uid, sent);
        if (ref.mounted && state == sent) await sp.remove(prefsDirtyKey(uid));
      } else {
        final srv = await repo.fetchPrefs(uid);
        if (!ref.mounted || _uid != uid || srv == null || (sp.getBool(prefsDirtyKey(uid)) ?? false)) return;
        state = srv;
        await sp.setString(prefsKey(uid), jsonEncode(srv.toDb()));
      }
    } catch (e) {
      if (ref.mounted && isNetworkError(e)) ref.read(sessionProvider.notifier).markOffline();
    }
  }
}

final notificationPrefsProvider = NotifierProvider<PrefsController, NotificationPrefs>(PrefsController.new);

// =================================================================== inbox

class InboxState {
  const InboxState({this.items = const [], this.loading = false, this.lastError, this.loadedOnce = false});
  final List<AppNotification> items;
  final bool loading;
  final Object? lastError;

  /// At least one server fetch succeeded (else [items] is the saved copy).
  final bool loadedOnce;

  int get unread => unreadCount(items);
}

/// Inbox: the saved copy shows at once (offline too); refreshed from the server on
/// open, on Realtime changes and on incoming pushes. Read marks made offline are
/// queued and sent later.
class InboxController extends Notifier<InboxState> {
  String? get _uid => ref.read(sessionProvider).userId;
  StreamSubscription<void>? _changes;
  Future<void>? _running;

  @override
  InboxState build() {
    final uid = ref.watch(sessionProvider.select((s) => s.userId));
    ref.listen(sessionProvider.select((s) => s.offline), (was, now) {
      if (was == true && now == false) refresh();
    });
    ref.onDispose(() => _changes?.cancel());
    if (uid == null) return const InboxState();
    Future.microtask(() {
      if (!ref.mounted) return;
      refresh();
      try {
        _changes = ref.read(alertsRepositoryProvider).inboxChanges(uid).listen((_) => refresh(), onError: (_) {});
      } catch (_) {/* realtime unavailable: pull on open / push */}
    });
    return InboxState(items: _readLocal(uid));
  }

  List<AppNotification> _readLocal(String uid) {
    final s = ref.read(sharedPrefsProvider).getString(inboxKey(uid));
    if (s == null) return [];
    try {
      return [for (final j in jsonDecode(s) as List) AppNotification.fromJson(j as Map<String, dynamic>)];
    } catch (_) {
      return [];
    }
  }

  Set<int> _pendingRead(String uid) =>
      {for (final s in ref.read(sharedPrefsProvider).getStringList(inboxReadKey(uid)) ?? const <String>[]) int.parse(s)};

  Future<void> _write(String uid, List<AppNotification> items) =>
      ref.read(sharedPrefsProvider).setString(inboxKey(uid), jsonEncode([for (final n in items) n.toJson()]));

  Future<void> refresh() {
    return _running ??= _refresh().whenComplete(() => _running = null);
  }

  Future<void> _refresh() async {
    final uid = _uid;
    if (uid == null || !ref.mounted) return;
    final repo = ref.read(alertsRepositoryProvider);
    state = InboxState(items: state.items, loading: true, loadedOnce: state.loadedOnce);
    try {
      final pending = _pendingRead(uid);
      if (pending.isNotEmpty) {
        await repo.markRead(pending.toList(), ref.read(clockProvider)());
        await ref.read(sharedPrefsProvider).remove(inboxReadKey(uid));
      }
      final fresh = await repo.fetchInbox(uid);
      if (!ref.mounted || _uid != uid) return;
      // a read mark made while the request was in flight wins
      final readNow = {for (final n in state.items) if (n.isRead) n.id: n.readAt!};
      final merged = [for (final n in fresh) readNow.containsKey(n.id) ? n.markedRead(readNow[n.id]!) : n];
      state = InboxState(items: merged, loadedOnce: true);
      await _write(uid, merged);
    } catch (e) {
      if (!ref.mounted) return;
      state = InboxState(items: state.items, lastError: e, loadedOnce: state.loadedOnce);
      if (isNetworkError(e)) ref.read(sessionProvider.notifier).markOffline();
    }
  }

  /// Marks read on the phone at once; sent now or queued for later.
  Future<void> markRead(int id) => _markRead([id]);

  Future<void> markAllRead() => _markRead([for (final n in state.items) if (!n.isRead) n.id]);

  Future<void> _markRead(List<int> ids) async {
    final uid = _uid;
    if (uid == null || ids.isEmpty) return;
    final at = ref.read(clockProvider)();
    final set = ids.toSet();
    final items = [for (final n in state.items) set.contains(n.id) ? n.markedRead(at) : n];
    state = InboxState(items: items, loading: state.loading, lastError: state.lastError, loadedOnce: state.loadedOnce);
    final sp = ref.read(sharedPrefsProvider);
    await _write(uid, items);
    try {
      await ref.read(alertsRepositoryProvider).markRead(ids, at);
    } catch (e) {
      await sp.setStringList(inboxReadKey(uid), {..._pendingRead(uid), ...set}.map((i) => '$i').toList());
      if (ref.mounted && isNetworkError(e)) ref.read(sessionProvider.notifier).markOffline();
    }
  }
}

final inboxProvider = NotifierProvider<InboxController, InboxState>(InboxController.new);
