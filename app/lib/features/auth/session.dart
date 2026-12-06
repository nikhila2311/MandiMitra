import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/config.dart';
import '../../core/locale.dart';
import '../profile/profile.dart';
import '../profile/profile_repository.dart';
import 'auth_repository.dart';

enum SessionStatus { loading, signedOut, needsProfile, ready, error, notConfigured }

class SessionState {
  const SessionState(this.status, {this.userId, this.profile, this.error});
  final SessionStatus status;
  final String? userId;
  final Profile? profile;
  final Object? error;
}

/// Overridable so tests don't need env.json.
final appConfiguredProvider = Provider<bool>((ref) => AppConfig.isConfigured);

class SessionController extends Notifier<SessionState> {
  @override
  SessionState build() {
    if (!ref.watch(appConfiguredProvider)) {
      return const SessionState(SessionStatus.notConfigured);
    }
    final auth = ref.watch(authRepositoryProvider);
    final sub = auth.userIdChanges.listen(_onUser);
    ref.onDispose(sub.cancel);
    final uid = auth.currentUserId;
    if (uid == null) return const SessionState(SessionStatus.signedOut);
    Future.microtask(() => _load(uid));
    return SessionState(SessionStatus.loading, userId: uid);
  }

  void _onUser(String? uid) {
    if (uid == null) {
      state = const SessionState(SessionStatus.signedOut);
    } else if (uid != state.userId || state.status == SessionStatus.signedOut) {
      _load(uid);
    }
  }

  Future<void> _load(String uid) async {
    state = SessionState(SessionStatus.loading, userId: uid);
    try {
      final p = await ref.read(profileRepositoryProvider).fetch(uid);
      if (!ref.mounted) return;
      if (p != null) await ref.read(localeProvider.notifier).set(p.language);
      if (!ref.mounted) return;
      state = SessionState(
        p != null && p.isComplete ? SessionStatus.ready : SessionStatus.needsProfile,
        userId: uid,
        profile: p,
      );
    } catch (e) {
      if (ref.mounted) state = SessionState(SessionStatus.error, userId: uid, error: e);
    }
  }

  Future<void> retry() async {
    final uid = state.userId;
    if (uid != null) await _load(uid);
  }

  /// Throws on failure so the form can show an error.
  Future<void> saveProfile(Profile p) async {
    await ref.read(profileRepositoryProvider).upsert(p);
    await ref.read(localeProvider.notifier).set(p.language);
    if (ref.mounted) {
      state = SessionState(SessionStatus.ready, userId: p.id, profile: p);
    }
  }

  /// Remembers the farmer's variety for a crop (null = "All varieties"). Applied
  /// locally at once; the server copy is best effort (offline -> kept for this session).
  Future<void> setCropVariety(String crop, String? variety) async {
    final p = state.profile;
    if (p == null || p.cropVarieties[crop] == variety && p.cropVarieties.containsKey(crop)) return;
    final m = {...p.cropVarieties, crop: variety};
    state = SessionState(state.status, userId: state.userId, profile: p.copyWith(cropVarieties: m));
    try {
      await ref.read(profileRepositoryProvider).saveCropVarieties(p.id, m);
    } catch (_) {}
  }

  Future<void> signOut() async {
    await ref.read(authRepositoryProvider).signOut();
    if (ref.mounted) state = const SessionState(SessionStatus.signedOut);
  }
}

final sessionProvider = NotifierProvider<SessionController, SessionState>(SessionController.new);
