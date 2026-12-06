import 'dart:async';
import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/errors.dart';
import '../../core/locale.dart';
import '../auth/session.dart';
import '../pooling/pooling_providers.dart' show clockProvider;
import 'sale.dart';
import 'sales_local.dart';
import 'sales_repository.dart';

class SalesState {
  const SalesState({this.sales = const [], this.syncing = false, this.lastError});

  /// Newest first.
  final List<Sale> sales;
  final bool syncing;
  final Object? lastError;

  int get unsynced => sales.where((s) => !s.synced).length;
  Sale? byId(String id) => sales.where((s) => s.id == id).firstOrNull;
}

/// Offline-first ledger: every change is saved on the phone at once (client uuid),
/// then pushed to Supabase; edits merge last-write-wins by updated_at.
class SalesController extends Notifier<SalesState> {
  String? get _uid => ref.read(sessionProvider).userId;
  String _key(String uid) => salesKey(uid);
  String _delKey(String uid) => salesDeletedKey(uid);
  Future<void>? _running;
  bool _again = false;

  @override
  SalesState build() {
    final uid = ref.watch(sessionProvider.select((s) => s.userId));
    ref.listen(sessionProvider.select((s) => s.offline), (was, now) {
      if (was == true && now == false) sync();
    });
    if (uid == null) return const SalesState();
    Future.microtask(sync);
    return SalesState(sales: sortSales(_readLocal(uid)));
  }

  List<Sale> _readLocal(String uid) {
    final s = ref.read(sharedPrefsProvider).getString(_key(uid));
    if (s == null) return [];
    try {
      return [for (final j in jsonDecode(s) as List) Sale.fromJson(j as Map<String, dynamic>)];
    } catch (_) {
      return [];
    }
  }

  List<String> _deleted(String uid) => ref.read(sharedPrefsProvider).getStringList(_delKey(uid)) ?? const [];

  Future<void> _write(String uid, List<Sale> sales, [List<String>? deleted]) async {
    final sp = ref.read(sharedPrefsProvider);
    await sp.setString(_key(uid), jsonEncode([for (final s in sales) s.toLocal()]));
    if (deleted != null) await sp.setStringList(_delKey(uid), deleted);
  }

  void _set(List<Sale> sales, {bool? syncing, Object? error}) {
    if (!ref.mounted) return;
    state = SalesState(sales: sortSales(sales), syncing: syncing ?? state.syncing, lastError: error);
  }

  /// Saves on the phone now (marked "not synced"), then tries to sync.
  Future<Sale> save(Sale s) async {
    final uid = _uid;
    if (uid == null) throw StateError('not signed in');
    final now = ref.read(clockProvider)();
    // keep updated_at strictly increasing for this row, even if the clock stood still
    final prev = state.byId(s.id);
    var at = now;
    if (prev != null && !at.isAfter(prev.updatedAt)) at = prev.updatedAt.add(const Duration(milliseconds: 1));
    final saved = s.copyWith(updatedAt: at, synced: false);
    final list = [for (final x in state.sales) if (x.id != s.id) x, saved];
    _set(list);
    await _write(uid, list);
    unawaited(sync());
    return saved;
  }

  Future<void> delete(String id) async {
    final uid = _uid;
    if (uid == null) return;
    final list = [for (final x in state.sales) if (x.id != id) x];
    final del = {..._deleted(uid), id}.toList();
    _set(list);
    await _write(uid, list, del);
    unawaited(sync());
  }

  /// Push unsynced rows and deletes, then pull the server copy. One at a time;
  /// a call while running schedules one more pass.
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
    final repo = ref.read(salesRepositoryProvider);
    _set(state.sales, syncing: true, error: state.lastError);
    try {
      // 1. push my unsynced edits
      for (final s in state.sales.where((s) => !s.synced).toList()) {
        var stored = await repo.upsert(s);
        stored ??= await repo.fetchOne(s.id); // server had a newer edit
        if (!ref.mounted) return;
        _replace(uid, s, stored);
      }
      // 2. push deletes
      for (final id in _deleted(uid).toList()) {
        await repo.delete(id);
        await ref.read(sharedPrefsProvider).setStringList(_delKey(uid), [..._deleted(uid)]..remove(id));
      }
      // 3. pull
      final server = await repo.fetchAll(uid);
      if (!ref.mounted || _uid != uid) return;
      final del = _deleted(uid).toSet();
      final local = {for (final s in state.sales) s.id: s};
      final merged = <Sale>[];
      for (final srv in server) {
        if (del.contains(srv.id)) continue;
        final mine = local.remove(srv.id);
        merged.add(mine != null && !mine.synced ? newerOf(mine, srv) : srv);
      }
      merged.addAll(local.values.where((s) => !s.synced)); // not on the server yet
      _set(merged, syncing: false, error: null);
      await _write(uid, merged);
      if (merged.any((s) => !s.synced)) _again = true;
    } catch (e) {
      if (!ref.mounted) return;
      _set(state.sales, syncing: false, error: e);
      _again = false;
      if (isNetworkError(e)) ref.read(sessionProvider.notifier).markOffline();
    }
  }

  /// [sent] went up; the server now holds [stored]. Keeps a newer local edit
  /// made while the request was in flight.
  void _replace(String uid, Sale sent, Sale? stored) {
    final cur = state.byId(sent.id);
    if (cur == null) return; // deleted meanwhile
    if (cur.updatedAt.isAfter(sent.updatedAt)) return;
    final next = stored == null
        ? cur.copyWith(synced: true)
        : stored.copyWith(synced: true, mandiName: stored.mandiName ?? cur.mandiName);
    final list = [for (final x in state.sales) if (x.id != sent.id) x, next];
    _set(list);
    unawaited(_write(uid, list));
  }
}

final salesProvider = NotifierProvider<SalesController, SalesState>(SalesController.new);
