import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mandimitra/core/theme.dart';
import 'package:material_ui/material_ui.dart';

import 'helpers.dart';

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
