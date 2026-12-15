import 'dart:async';
import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/config.dart';
import '../../core/connectivity.dart';
import '../../core/locale.dart';
import '../profile/profile.dart';
import '../alerts/alerts_local.dart';
import '../sales/sales_local.dart';
import '../profile/profile_repository.dart';
import 'auth_repository.dart';

/// Delete my account needs the internet.
class AccountDeleteOffline implements Exception {
  const AccountDeleteOffline();
}

/// [noInternet]: no saved session (first login) and the backend can't be reached.
enum SessionStatus { loading, signedOut, needsProfile, ready, error, notConfigured, noInternet }

class SessionState {
  const SessionState(this.status, {this.userId, this.profile, this.error, this.offline = false});
  final SessionStatus status;
  final String? userId;
  final Profile? profile;
  final Object? error;

  /// Running on the phone's saved copy (profile + cached prices) because the
  /// backend could not be reached. Cleared quietly when the connection returns.
  final bool offline;

  SessionState copyWith({Profile? profile, bool? offline}) => SessionState(status,
      userId: userId, profile: profile ?? this.profile, error: error, offline: offline ?? this.offline);
}

/// Overridable so tests don't need env.json.
final appConfiguredProvider = Provider<bool>((ref) => AppConfig.isConfigured);

String _profileKey(String uid) => 'profile_cache:$uid';
String _dirtyKey(String uid) => 'profile_varieties_dirty:$uid';
String _costsDirtyKey(String uid) => 'profile_costs_dirty:$uid';

class SessionController extends Notifier<SessionState> {
  Timer? _reconnect;

  @override
  SessionState build() {
    ref.onDispose(() => _reconnect?.cancel());
    if (!ref.watch(appConfiguredProvider)) {
      return const SessionState(SessionStatus.notConfigured);
    }
    final auth = ref.watch(authRepositoryProvider);
    final sub = auth.userIdChanges.listen(_onUser);
    ref.onDispose(sub.cancel);
    final uid = auth.currentUserId;
    if (uid == null) {
      Future.microtask(_checkFirstLogin);
      return const SessionState(SessionStatus.loading);
    }
    Future.microtask(() => _load(uid));
    return SessionState(SessionStatus.loading, userId: uid);
  }

  /// No saved session: signing in needs the internet, so say so up front.
  Future<void> _checkFirstLogin() async {
    final online = await ref.read(connectivityProvider).isOnline();
    if (!ref.mounted || state.userId != null || state.status != SessionStatus.loading) return;
    state = SessionState(online ? SessionStatus.signedOut : SessionStatus.noInternet);
    if (!online) _startReconnect();
  }

  void _onUser(String? uid) {
    if (uid == null) {
      state = const SessionState(SessionStatus.signedOut);
    } else if (uid != state.userId ||
        state.status == SessionStatus.signedOut ||
        state.status == SessionStatus.noInternet) {
      _load(uid);
    }
  }

  // ---------------------------------------------------------------- profile cache
  Profile? _cachedProfile(String uid) {
    final s = ref.read(sharedPrefsProvider).getString(_profileKey(uid));
    if (s == null) return null;
    try {
      return Profile.fromJson(jsonDecode(s) as Map<String, dynamic>);
    } catch (_) {
      return null;
    }
  }

  Future<void> _cacheProfile(Profile p) async {
    try {
      await ref.read(sharedPrefsProvider).setString(_profileKey(p.id), jsonEncode(p.toJson()));
    } catch (_) {/* best effort */}
  }

  /// [quiet]: reconnect refresh — keep showing the current screen, no splash.
  Future<void> _load(String uid, {bool quiet = false}) async {
    if (!quiet) state = SessionState(SessionStatus.loading, userId: uid);
    final repo = ref.read(profileRepositoryProvider);
    final prefs = ref.read(sharedPrefsProvider);
    try {
      // a variety picked while offline is pushed before reading the server copy
      final local = _cachedProfile(uid);
      if (local != null && (prefs.getBool(_dirtyKey(uid)) ?? false)) {
        await repo.saveCropVarieties(uid, local.cropVarieties);
        await prefs.remove(_dirtyKey(uid));
      }
      if (local != null && (prefs.getBool(_costsDirtyKey(uid)) ?? false)) {
        await repo.saveCostOverrides(uid, local.costOverrides);
        await prefs.remove(_costsDirtyKey(uid));
      }
      final p = await repo.fetch(uid);
      if (!ref.mounted) return;
      if (p != null) {
        await _cacheProfile(p);
        await ref.read(localeProvider.notifier).set(p.language);
      }
      if (!ref.mounted) return;
      _stopReconnect();
      state = SessionState(
        p != null && p.isComplete ? SessionStatus.ready : SessionStatus.needsProfile,
        userId: uid,
        profile: p,
      );
    } catch (e) {
      if (!ref.mounted) return;
      final cached = _cachedProfile(uid);
      if (quiet) {
        _startReconnect(); // still offline: keep the current screen, try again later
      } else if (cached != null && cached.isComplete) {
        await ref.read(localeProvider.notifier).set(cached.language);
        if (!ref.mounted) return;
        state = SessionState(SessionStatus.ready, userId: uid, profile: cached, offline: true);
        _startReconnect();
      } else {
        state = SessionState(SessionStatus.error, userId: uid, error: e);
      }
    }
  }

  // ---------------------------------------------------------------- reconnect
  void _startReconnect() {
    final every = ref.read(reconnectIntervalProvider);
    if (every == null || _reconnect != null) return;
    _reconnect = Timer.periodic(every, (_) => checkConnection());
  }

  void _stopReconnect() {
    _reconnect?.cancel();
    _reconnect = null;
  }

  /// Called by the timer (and by tests): when the backend is reachable again,
  /// refresh the session quietly. Price providers watch [SessionState.offline]
  /// and refetch when it flips back to false.
  Future<void> checkConnection() async {
    if (!await ref.read(connectivityProvider).isOnline() || !ref.mounted) return;
    if (state.status == SessionStatus.noInternet) {
      _stopReconnect();
      state = const SessionState(SessionStatus.signedOut);
    } else if (state.offline && state.userId != null) {
      await _load(state.userId!, quiet: true);
    }
  }

  /// A data request found the network down while the app was running.
  void markOffline() {
    if (state.offline || state.status != SessionStatus.ready) return;
    state = state.copyWith(offline: true);
    _startReconnect();
  }

  Future<void> retry() async {
    if (state.status == SessionStatus.noInternet) return checkConnection();
    final uid = state.userId;
    if (uid != null) await _load(uid);
  }

  /// Throws on failure so the form can show an error.
  Future<void> saveProfile(Profile p) async {
    await ref.read(profileRepositoryProvider).upsert(p);
    await _cacheProfile(p);
    await ref.read(localeProvider.notifier).set(p.language);
    if (ref.mounted) {
      state = SessionState(SessionStatus.ready, userId: p.id, profile: p);
    }
  }

  /// Remembers the farmer's variety for a crop (null = "All varieties"). Applied
  /// and cached locally at once; if the server save fails (offline) it is pushed
  /// on the next successful load.
  Future<void> setCropVariety(String crop, String? variety) async {
    final p = state.profile;
    if (p == null || p.cropVarieties[crop] == variety && p.cropVarieties.containsKey(crop)) return;
    final m = {...p.cropVarieties, crop: variety};
    final np = p.copyWith(cropVarieties: m);
    state = state.copyWith(profile: np);
    await _cacheProfile(np);
    try {
      await ref.read(profileRepositoryProvider).saveCropVarieties(p.id, m);
    } catch (_) {
      await ref.read(sharedPrefsProvider).setBool(_dirtyKey(p.id), true);
    }
  }

  /// Saves the farmer's own costs (Compare > Edit costs). Offline: kept on the
  /// phone and pushed when the connection returns.
  Future<void> setCostOverrides(Map<String, Object?> overrides) async {
    final p = state.profile;
    if (p == null) return;
    final np = p.copyWith(costOverrides: Map.unmodifiable(overrides));
    if (np == p) return;
    state = state.copyWith(profile: np);
    await _cacheProfile(np);
    try {
      await ref.read(profileRepositoryProvider).saveCostOverrides(p.id, np.costOverrides);
    } catch (_) {
      await ref.read(sharedPrefsProvider).setBool(_costsDirtyKey(p.id), true);
    }
  }

  /// Sales changes on this phone not yet saved online (sign-out would lose them).
  int pendingSales() {
    final uid = state.userId;
    return uid == null ? 0 : pendingSalesChanges(ref.read(sharedPrefsProvider), uid);
  }

  /// Settings -> Delete my account. Needs the internet; throws if offline or the
  /// server refuses. On success the farmer is signed out and this phone's copies
  /// of their data are removed.
  Future<void> deleteAccount() async {
    final uid = state.userId;
    if (!await ref.read(connectivityProvider).isOnline()) throw const AccountDeleteOffline();
    await ref.read(authRepositoryProvider).deleteAccount();
    await _clearLocal(uid);
  }

  Future<void> _clearLocal(String? uid) async {
    if (uid != null) {
      final prefs = ref.read(sharedPrefsProvider);
      await prefs.remove(_profileKey(uid)); // shared phones: don't keep someone's profile
      await prefs.remove(_dirtyKey(uid));
      await prefs.remove(_costsDirtyKey(uid));
      await clearLocalSales(prefs, uid); // synced ones reload at next login
      await clearLocalAlerts(prefs, uid); // rules / inbox reload at next login
    }
    _stopReconnect();
    if (ref.mounted) state = const SessionState(SessionStatus.signedOut);
  }

  Future<void> signOut() async {
    final uid = state.userId;
    // while still signed in: stop pushes to this phone for this account
    if (uid != null) {
      for (final hook in [...ref.read(signOutHooksProvider)]) {
        try {
          await hook(uid).timeout(const Duration(seconds: 10));
        } catch (_) {/* best effort: e.g. send-push drops dead tokens anyway */}
      }
    }
    await ref.read(authRepositoryProvider).signOut();
    await _clearLocal(uid);
  }
}

/// Work done while still signed in, just before sign-out (Module 9: remove this
/// phone's push token). Features add a hook here instead of the session depending
/// on them, which would be a provider cycle.
final signOutHooksProvider = Provider<List<Future<void> Function(String uid)>>((_) => []);

final sessionProvider = NotifierProvider<SessionController, SessionState>(SessionController.new);
