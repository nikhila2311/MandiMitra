import 'package:flutter_test/flutter_test.dart';
import 'package:mandimitra/core/locale.dart';
import 'package:material_ui/material_ui.dart';

import 'helpers.dart';

void main() {
  testWidgets('switching language changes Login labels and persists', (t) async {
    final c = await pumpApp(t);
    expect(find.text('Continue with Google'), findsOneWidget);
    await t.tap(find.byKey(const Key('lang-te')));
    await t.pumpAndSettle();
    expect(find.text('Google తో కొనసాగండి'), findsOneWidget);
    expect(find.text('Continue with Google'), findsNothing);
    expect(c.read(sharedPrefsProvider).getString('language'), 'te');
    await t.tap(find.byKey(const Key('lang-en')));
    await t.pumpAndSettle();
    expect(find.text('Continue with Google'), findsOneWidget);
  });

  testWidgets('default language is Telugu when nothing saved', (t) async {
    await pumpApp(t, prefs: const {});
    expect(find.text('Google తో కొనసాగండి'), findsOneWidget);
  });

  testWidgets('bottom navigation has 5 tabs and switches pages', (t) async {
    await pumpApp(t,
        auth: FakeAuth(userId: 'u1'), profiles: FakeProfiles({'u1': completeProfile}));
    expect(find.byType(NavigationDestination), findsNWidgets(5));
    await t.tap(find.descendant(of: find.byType(NavigationBar), matching: find.text('Compare')));
    await t.pumpAndSettle();
    expect(find.text('Compare mandis'), findsOneWidget);
    for (final (label, module) in [
      ('My Sales', 5),
    ]) {
      await t.tap(find.descendant(
          of: find.byType(NavigationBar), matching: find.text(label)));
      await t.pumpAndSettle();
      expect(find.text('Coming in Module $module'), findsOneWidget, reason: label);
    }
    await t.tap(find.descendant(of: find.byType(NavigationBar), matching: find.text('Mandis')));
    await t.pumpAndSettle();
    expect(find.text('Mandi prices'), findsOneWidget);
    await t.tap(find.descendant(of: find.byType(NavigationBar), matching: find.text('Pooling')));
    await t.pumpAndSettle();
    expect(find.text('Truck pooling'), findsOneWidget);
    expect(find.byKey(const Key('post-trip')), findsOneWidget);
    await t.tap(find.descendant(of: find.byType(NavigationBar), matching: find.text('Home')));
    await t.pumpAndSettle();
    expect(find.text('Namaste, Ravi!'), findsOneWidget);
  });

  testWidgets('profile language from DB applies after login', (t) async {
    await pumpApp(t,
        auth: FakeAuth(userId: 'u1'),
        profiles: FakeProfiles({'u1': completeProfile.copyWith(language: 'te')}));
    expect(find.text('నమస్తే, Ravi గారు!'), findsOneWidget);
  });
}
