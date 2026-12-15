import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_sign_in/google_sign_in.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../core/config.dart';

class SignInCancelled implements Exception {}

abstract class AuthRepository {
  String? get currentUserId;

  /// Emits the signed-in user id, or null after sign-out.
  Stream<String?> get userIdChanges;

  /// Name from the Google account (to prefill the profile form).
  String? get displayName;

  /// Throws [SignInCancelled] if the user backs out.
  Future<void> signInWithGoogle();
  Future<void> signOut();

  /// Deletes the account on the server (public.delete_my_account, migration 015),
  /// then ends the local session.
  Future<void> deleteAccount();
}

class SupabaseAuthRepository implements AuthRepository {
  SupabaseAuthRepository(this._client) : _auth = _client.auth;
  final SupabaseClient _client;
  final GoTrueClient _auth;
  Future<void>? _googleInit;

  @override
  String? get currentUserId => _auth.currentUser?.id;

  @override
  Stream<String?> get userIdChanges =>
      _auth.onAuthStateChange.map((e) => e.session?.user.id).distinct();

  @override
  String? get displayName {
    final m = _auth.currentUser?.userMetadata;
    return (m?['full_name'] ?? m?['name']) as String?;
  }

  Future<void> _ensureGoogle() => _googleInit ??=
      GoogleSignIn.instance.initialize(serverClientId: AppConfig.googleWebClientId);

  @override
  Future<void> signInWithGoogle() async {
    await _ensureGoogle();
    final GoogleSignInAccount account;
    try {
      account = await GoogleSignIn.instance.authenticate();
    } on GoogleSignInException catch (e) {
      if (e.code == GoogleSignInExceptionCode.canceled ||
          e.code == GoogleSignInExceptionCode.interrupted) {
        throw SignInCancelled();
      }
      rethrow;
    }
    final idToken = account.authentication.idToken;
    if (idToken == null) throw const AuthException('Google did not return an ID token');
    await _auth.signInWithIdToken(provider: OAuthProvider.google, idToken: idToken);
  }

  @override
  Future<void> signOut() async {
    try {
      await _ensureGoogle();
      await GoogleSignIn.instance.signOut();
    } catch (_) {
      // Google sign-out failing must not block leaving the app session.
    }
    await _auth.signOut();
  }

  @override
  Future<void> deleteAccount() async {
    await _client.rpc<void>('delete_my_account');
    try {
      await _ensureGoogle();
      await GoogleSignIn.instance.disconnect(); // also revoke the app's Google access
    } catch (_) {/* best effort */}
    try {
      await _auth.signOut(scope: SignOutScope.local); // the server user is already gone
    } catch (_) {}
  }
}

final authRepositoryProvider = Provider<AuthRepository>(
  (ref) => SupabaseAuthRepository(Supabase.instance.client),
);
