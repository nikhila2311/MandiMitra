import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mandimitra/core/router.dart';
import 'package:mandimitra/features/auth/session.dart';
import 'package:mandimitra/features/profile/profile.dart';

import 'helpers.dart';

void main() {
  group('redirectFor (pure)', () {
    test('signed out -> login from anywhere', () {
      for (final loc in [Routes.splash, Routes.home, Routes.setup, Routes.settings]) {
        expect(redirectFor(SessionStatus.signedOut, loc), Routes.login);
      }
      expect(redirectFor(SessionStatus.signedOut, Routes.login), isNull);
    });
    test('signed in, profile incomplete -> setup', () {
      expect(redirectFor(SessionStatus.needsProfile, Routes.home), Routes.setup);
      expect(redirectFor(SessionStatus.needsProfile, Routes.login), Routes.setup);
      expect(redirectFor(SessionStatus.needsProfile, Routes.setup), isNull);
    });
    test('complete -> home, but deep pages allowed', () {
      for (final loc in [Routes.splash, Routes.login, Routes.setup]) {
        expect(redirectFor(SessionStatus.ready, loc), Routes.home);
      }
      expect(redirectFor(SessionStatus.ready, Routes.mandis), isNull);
      expect(redirectFor(SessionStatus.ready, Routes.editProfile), isNull);
    });
    test('loading/error -> splash', () {
      expect(redirectFor(SessionStatus.loading, Routes.home), Routes.splash);
      expect(redirectFor(SessionStatus.error, Routes.splash), isNull);
      expect(redirectFor(SessionStatus.noInternet, Routes.login), Routes.splash);
      expect(redirectFor(SessionStatus.noInternet, Routes.splash), isNull);
    });
  });

  group('app routing with fakes', () {
    testWidgets('signed out lands on Login', (t) async {
      await pumpApp(t);
      expect(find.text('Continue with Google'), findsOneWidget);
    });

    testWidgets('signed in, no profile lands on Profile setup (name prefilled)', (t) async {
      await pumpApp(t, auth: FakeAuth(userId: 'u1'));
      expect(find.text('Your details'), findsOneWidget);
      expect(find.text('Ravi'), findsOneWidget);
    });

    testWidgets('signed in, incomplete profile lands on Profile setup', (t) async {
      await pumpApp(t,
          auth: FakeAuth(userId: 'u1'),
          profiles: FakeProfiles(
              {'u1': const Profile(id: 'u1', fullName: 'Ravi', language: 'en')}));
      expect(find.text('Your details'), findsOneWidget);
    });

    testWidgets('complete profile lands on Home; sign-in flow from Login works', (t) async {
      final auth = FakeAuth();
      await pumpApp(t, auth: auth, profiles: FakeProfiles({'u1': completeProfile}));
      await t.tap(find.byKey(const Key('google-signin')));
      await t.pumpAndSettle();
      expect(find.text('Namaste, Ravi!'), findsOneWidget);
      expect(find.text('Pedakakani, Guntur, Andhra Pradesh'), findsOneWidget);
      expect(find.text('Red chilli'), findsOneWidget);
    });

    testWidgets('sign out from Settings returns to Login', (t) async {
      await pumpApp(t,
          auth: FakeAuth(userId: 'u1'), profiles: FakeProfiles({'u1': completeProfile}));
      await t.tap(find.byKey(const Key('open-settings')));
      await t.pumpAndSettle();
      await t.tap(find.byKey(const Key('sign-out')));
      await t.pumpAndSettle();
      expect(find.text('Continue with Google'), findsOneWidget);
    });

    testWidgets('sign-in cancelled shows friendly message', (t) async {
      final auth = FakeAuth()..signInError = SignInCancelledForTest.make();
      await pumpApp(t, auth: auth);
      await t.tap(find.byKey(const Key('google-signin')));
      await t.pumpAndSettle();
      expect(find.text('Sign-in was cancelled.'), findsOneWidget);
    });
  });
}
