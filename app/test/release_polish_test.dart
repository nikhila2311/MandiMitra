// Module 11: first-run welcome, About & privacy, Delete my account, permission
// explainers, district spelling.
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mandimitra/core/districts.dart';
import 'package:mandimitra/core/locale.dart';
import 'package:mandimitra/core/permission_rationale.dart';
import 'package:mandimitra/core/router.dart';
import 'package:mandimitra/features/auth/session.dart';
import 'package:mandimitra/features/home/about_screen.dart';
import 'package:mandimitra/features/welcome/welcome_screen.dart';

import 'helpers.dart';

void main() {
  group('district spelling', () {
    test('own district shown in the profile spelling', () {
      expect(displayDistrict('Vijayanagaram', 'Vizianagaram'), 'Vizianagaram');
      expect(displayDistrict('Chittor', 'Chittoor'), 'Chittoor');
      expect(displayDistrict('SPSR Nellore', 'Sri Potti Sriramulu Nellore'), 'Sri Potti Sriramulu Nellore');
    });
    test('other districts keep the data spelling', () {
      expect(displayDistrict('Vijayanagaram', 'Guntur'), 'Vijayanagaram');
      expect(displayDistrict('Guntur', null), 'Guntur');
      expect(displayDistrict('Guntur', ''), 'Guntur');
    });
    test('districtKey joins spellings', () {
      expect(districtKey('Vijayanagaram'), districtKey('Vizianagaram'));
      expect(districtKey('Guntur'), isNot(districtKey('Krishna')));
    });
  });

  group('redirect with first-run welcome', () {
    test('signed out, welcome not seen -> welcome', () {
      expect(redirectFor(SessionStatus.signedOut, Routes.splash, welcomeDone: false), Routes.welcome);
      expect(redirectFor(SessionStatus.signedOut, Routes.welcome, welcomeDone: false), isNull);
    });
    test('signed out, welcome seen -> login', () {
      expect(redirectFor(SessionStatus.signedOut, Routes.welcome), Routes.login);
    });
    test('signed in skips the welcome', () {
      expect(redirectFor(SessionStatus.ready, Routes.welcome, welcomeDone: false), Routes.home);
    });
  });

  group('welcome screens', () {
    testWidgets('first run shows 3 pages; Next, then Skip -> login, shown once', (t) async {
      final c = await pumpApp(t, prefs: {'language': 'en', 'welcome_done': false});
      expect(find.byKey(const Key('welcome-1')), findsOneWidget);
      expect(find.text('Sell where you get the most money'), findsOneWidget);
      await t.tap(find.byKey(const Key('welcome-next')));
      await t.pumpAndSettle();
      expect(find.byKey(const Key('welcome-2')), findsOneWidget);
      await t.tap(find.byKey(const Key('welcome-next')));
      await t.pumpAndSettle();
      expect(find.byKey(const Key('welcome-3')), findsOneWidget);
      expect(find.byKey(const Key('welcome-next')), findsNothing);
      // permissions are explained, not asked
      expect(find.textContaining('Microphone'), findsOneWidget);
      expect(find.textContaining('Location'), findsOneWidget);
      await t.tap(find.byKey(const Key('welcome-skip')));
      await t.pumpAndSettle();
      expect(find.byKey(const Key('welcome')), findsNothing);
      expect(find.text('Continue with Google'), findsOneWidget);
      expect(c.read(sharedPrefsProvider).getBool(kWelcomeDoneKey), isTrue);
    });

    testWidgets('Continue with Google from page 3 signs in and marks it seen', (t) async {
      final auth = FakeAuth();
      final c = await pumpApp(t, auth: auth, prefs: {'language': 'en', 'welcome_done': false});
      await t.drag(find.byKey(const Key('welcome-1')), const Offset(-400, 0));
      await t.pumpAndSettle();
      await t.drag(find.byKey(const Key('welcome-2')), const Offset(-400, 0));
      await t.pumpAndSettle();
      await t.tap(find.byKey(const Key('welcome-google')));
      await t.pumpAndSettle();
      expect(auth.signInCalls, 1);
      expect(c.read(welcomeDoneProvider), isTrue);
      expect(find.byKey(const Key('welcome')), findsNothing);
    });

    testWidgets('Telugu welcome', (t) async {
      await pumpApp(t, prefs: {'language': 'te', 'welcome_done': false});
      expect(find.byKey(const Key('welcome-1')), findsOneWidget);
      expect(find.text('Skip'), findsNothing);
    });
  });

  group('settings: about & delete account', () {
    Future<void> openSettings(WidgetTester t, dynamic c) async {
      c.read(routerProvider).go(Routes.settings);
      await t.pumpAndSettle();
    }

    testWidgets('About shows stored/shared/sources, attribution, estimates, version', (t) async {
      final c = await pumpApp(t,
          auth: FakeAuth(userId: 'u1'),
          profiles: FakeProfiles({'u1': completeProfile}),
          overrides: [appVersionProvider.overrideWith((_) async => '1.0.0+1')]);
      await openSettings(t, c);
      await t.tap(find.byKey(const Key('settings-about')));
      await t.pumpAndSettle();
      expect(find.text('Version 1.0.0+1'), findsOneWidget);
      final list = find.byType(Scrollable).last;
      for (final k in ['about-stored', 'about-shared', 'about-sources', 'about-estimates', 'about-licences']) {
        await t.scrollUntilVisible(find.byKey(Key(k)), 200, scrollable: list);
        expect(find.byKey(Key(k)), findsOneWidget, reason: k);
        if (k == 'about-shared') expect(find.textContaining('Gemini'), findsWidgets);
        if (k == 'about-sources') {
          expect(find.textContaining('OpenStreetMap contributors'), findsOneWidget);
          expect(find.textContaining('Open Government Data License'), findsOneWidget);
        }
      }
    });

    testWidgets('Delete: cancel keeps the account', (t) async {
      final auth = FakeAuth(userId: 'u1');
      final c = await pumpApp(t, auth: auth, profiles: FakeProfiles({'u1': completeProfile}));
      await openSettings(t, c);
      await t.ensureVisible(find.byKey(const Key('delete-account')));
      await t.tap(find.byKey(const Key('delete-account')));
      await t.pumpAndSettle();
      expect(find.byKey(const Key('delete-account-dialog')), findsOneWidget);
      await t.tap(find.byKey(const Key('delete-account-cancel')));
      await t.pumpAndSettle();
      expect(auth.deleteCalls, 0);
      expect(c.read(sessionProvider).status, SessionStatus.ready);
    });

    testWidgets('Delete: confirm deletes, signs out, clears local profile', (t) async {
      final auth = FakeAuth(userId: 'u1');
      final c = await pumpApp(t, auth: auth, profiles: FakeProfiles({'u1': completeProfile}));
      await openSettings(t, c);
      await t.ensureVisible(find.byKey(const Key('delete-account')));
      await t.tap(find.byKey(const Key('delete-account')));
      await t.pumpAndSettle();
      await t.tap(find.byKey(const Key('delete-account-confirm')));
      await t.pumpAndSettle();
      expect(auth.deleteCalls, 1);
      expect(c.read(sessionProvider).status, SessionStatus.signedOut);
      expect(find.text('Continue with Google'), findsOneWidget);
      expect(c.read(sharedPrefsProvider).getString('profile_cache:u1'), isNull);
    });

    testWidgets('Delete: offline is refused with a message', (t) async {
      final auth = FakeAuth(userId: 'u1');
      final net = FakeConnectivity();
      final c = await pumpApp(t,
          auth: auth, connectivity: net, profiles: FakeProfiles({'u1': completeProfile}));
      await openSettings(t, c);
      net.online = false;
      await t.ensureVisible(find.byKey(const Key('delete-account')));
      await t.tap(find.byKey(const Key('delete-account')));
      await t.pumpAndSettle();
      await t.tap(find.byKey(const Key('delete-account-confirm')));
      await t.pumpAndSettle();
      expect(auth.deleteCalls, 0);
      expect(find.text('You need the internet to delete your account.'), findsOneWidget);
      expect(c.read(sessionProvider).status, SessionStatus.ready);
    });

    testWidgets('Delete: Telugu confirmation', (t) async {
      final c = await pumpApp(t,
          auth: FakeAuth(userId: 'u1'),
          profiles: FakeProfiles({'u1': completeProfile.copyWith(language: 'te')}),
          prefs: {'language': 'te'});
      await openSettings(t, c);
      await t.ensureVisible(find.byKey(const Key('delete-account')));
      await t.tap(find.byKey(const Key('delete-account')));
      await t.pumpAndSettle();
      expect(find.byKey(const Key('delete-account-dialog')), findsOneWidget);
      expect(find.text('Delete forever'), findsNothing);
    });
  });

  group('permission explainer', () {
    testWidgets('location: plain-words dialog, Not now -> false', (t) async {
      final c = await pumpApp(t,
          auth: FakeAuth(userId: 'u1'), profiles: FakeProfiles({'u1': completeProfile}), realPermissionExplainer: true);
      final f = c.read(permissionExplainerProvider)(AppPermission.location);
      await t.pumpAndSettle();
      expect(find.byKey(const Key('perm-why-location')), findsOneWidget);
      expect(find.textContaining('distance to mandis'), findsOneWidget);
      await t.tap(find.byKey(const Key('perm-not-now')));
      await t.pumpAndSettle();
      expect(await f, isFalse);
    });
    testWidgets('notifications: Continue -> true', (t) async {
      final c = await pumpApp(t,
          auth: FakeAuth(userId: 'u1'), profiles: FakeProfiles({'u1': completeProfile}), realPermissionExplainer: true);
      final f = c.read(permissionExplainerProvider)(AppPermission.notifications);
      await t.pumpAndSettle();
      expect(find.byKey(const Key('perm-why-notifications')), findsOneWidget);
      await t.tap(find.byKey(const Key('perm-continue')));
      await t.pumpAndSettle();
      expect(await f, isTrue);
    });
  });
}
