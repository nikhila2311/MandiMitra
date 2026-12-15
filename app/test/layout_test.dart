import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mandimitra/core/router.dart';
import 'package:mandimitra/core/theme.dart';
import 'package:material_ui/material_ui.dart';

import 'compare_widget_test.dart' as cmp show planMandis, now, goCompare, enterQty;
import 'helpers.dart';
import 'prices_widget_test.dart' as pw show chilliPrices, located;

void main() {
  setUpAll(() async {
    TestWidgetsFlutterBinding.ensureInitialized();
    await loadAppFonts();
  });

  for (final lang in ['en', 'te']) {
    testWidgets('bottom nav labels fit on one line without overlap at 360dp ($lang)', (t) async {
      await pumpApp(t,
          auth: FakeAuth(userId: 'u1'),
          profiles: FakeProfiles({'u1': completeProfile.copyWith(language: lang)}),
          prefs: {'language': lang});
      await t.binding.setSurfaceSize(const Size(360, 740));
      await t.pumpAndSettle();

      final finder = find.descendant(of: find.byType(NavigationBar), matching: find.byType(Text));
      final labels = <String, Rect>{};
      for (final e in finder.evaluate()) {
        final text = (e.widget as Text).data!;
        final p = e.findRenderObject()! as RenderParagraph;
        final need = p.getMaxIntrinsicWidth(double.infinity);
        expect(need, lessThanOrEqualTo(p.size.width + 0.5), reason: '"$text" wraps or is cut ($need > ${p.size.width})');
        final r = t.getRect(find.byWidget(e.widget));
        expect(r.left, greaterThanOrEqualTo(0), reason: text);
        expect(r.right, lessThanOrEqualTo(360), reason: text);
        labels[text] = r;
      }
      expect(labels.length, 5);
      final names = labels.keys.toList();
      for (var i = 0; i < names.length; i++) {
        for (var j = i + 1; j < names.length; j++) {
          expect(labels[names[i]]!.overlaps(labels[names[j]]!), isFalse,
              reason: '"${names[i]}" overlaps "${names[j]}"');
        }
      }
      if (lang == 'te') expect(labels.keys, containsAll(['రవాణా', 'అమ్మకాలు']));
    });
  }

  // Module 11 polish: every screen at 130% text on a 360dp phone, en + te, no overflow.
  for (final lang in ['en', 'te']) {
    testWidgets('all screens fit at 130% text on 360dp ($lang)', (t) async {
      t.platformDispatcher.textScaleFactorTestValue = 1.3;
      addTearDown(t.platformDispatcher.clearTextScaleFactorTestValue);
      final c = await pumpApp(t,
          auth: FakeAuth(userId: 'u1'),
          profiles: FakeProfiles({'u1': completeProfile.copyWith(language: lang)}),
          prefs: {'language': lang});
      await t.binding.setSurfaceSize(const Size(360, 740));
      await t.pumpAndSettle();
      final router = c.read(routerProvider);
      for (final r in [
        Routes.home, Routes.mandis, Routes.compare, Routes.pooling, Routes.sales,
        Routes.settings, Routes.about, Routes.editProfile, Routes.checkOffer, Routes.alerts,
        Routes.alertPrefs,
      ]) {
        router.go(r);
        await t.pumpAndSettle();
        expect(t.takeException(), isNull, reason: '$r overflows ($lang)');
      }
    });

    testWidgets('data screens fit at 130% text on 360dp ($lang)', (t) async {
      t.platformDispatcher.textScaleFactorTestValue = 1.3;
      addTearDown(t.platformDispatcher.clearTextScaleFactorTestValue);
      final c = await pumpApp(t,
          auth: FakeAuth(userId: 'u1'),
          profiles: FakeProfiles({'u1': pw.located.copyWith(language: lang)}),
          prices: pw.chilliPrices(),
          compare: FakeCompare(candidates: cmp.planMandis()),
          now: cmp.now,
          prefs: {'language': lang});
      await t.binding.setSurfaceSize(const Size(360, 740));
      await t.pumpAndSettle();
      final router = c.read(routerProvider);
      for (final r in [Routes.mandis, '${Routes.mandis}/mandi/1']) {
        router.go(r);
        await t.pumpAndSettle();
        expect(t.takeException(), isNull, reason: '$r overflows ($lang)');
      }
      router.go(Routes.home);
      await t.pumpAndSettle();
      await cmp.goCompare(t);
      await cmp.enterQty(t, '50');
      expect(t.takeException(), isNull, reason: 'compare results overflow ($lang)');
    });

    testWidgets('welcome + login fit at 130% text on 360dp ($lang)', (t) async {
      t.platformDispatcher.textScaleFactorTestValue = 1.3;
      addTearDown(t.platformDispatcher.clearTextScaleFactorTestValue);
      await pumpApp(t, prefs: {'language': lang, 'welcome_done': false});
      await t.binding.setSurfaceSize(const Size(360, 740));
      await t.pumpAndSettle();
      for (var i = 0; i < 2; i++) {
        expect(t.takeException(), isNull, reason: 'welcome page ${i + 1} ($lang)');
        await t.tap(find.byKey(const Key('welcome-next')));
        await t.pumpAndSettle();
      }
      expect(t.takeException(), isNull, reason: 'welcome page 3 ($lang)');
      await t.tap(find.byKey(const Key('welcome-skip')));
      await t.pumpAndSettle();
      expect(t.takeException(), isNull, reason: 'login ($lang)');
    });
  }

  test('theme uses the bundled Noto fonts everywhere it sets text styles', () {
    final th = buildTheme();
    for (final s in [
      th.textTheme.bodyMedium, th.textTheme.titleLarge, th.appBarTheme.titleTextStyle,
      th.filledButtonTheme.style!.textStyle!.resolve({}), th.inputDecorationTheme.labelStyle,
      th.navigationBarTheme.labelTextStyle!.resolve({}),
    ]) {
      expect(s!.fontFamily, kFontFamily);
      expect(s.fontFamilyFallback, contains('NotoSansTelugu'));
    }
  });
}
