import 'dart:math' as math;

import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mandimitra/core/theme.dart';
import 'package:material_ui/material_ui.dart';

/// WCAG relative luminance / contrast ratio.
double _lum(Color c) {
  double ch(double v) => v <= 0.03928 ? v / 12.92 : math.pow((v + 0.055) / 1.055, 2.4).toDouble();
  return 0.2126 * ch(c.r) + 0.7152 * ch(c.g) + 0.0722 * ch(c.b);
}

double contrast(Color a, Color b) {
  final x = _lum(a), y = _lum(b);
  return (math.max(x, y) + 0.05) / (math.min(x, y) + 0.05);
}

/// The colours a chip actually paints: label text colour and background fill.
(Color, Color) chipColors(WidgetTester t, Finder chip) {
  final p = t.renderObject<RenderParagraph>(find.descendant(of: chip, matching: find.byType(RichText)).first);
  final text = p.text.style!.color!;
  final ink = t.widget<Ink>(find.descendant(of: chip, matching: find.byType(Ink)).first);
  final bg = (ink.decoration! as ShapeDecoration).color!;
  return (text, bg);
}

void main() {
  testWidgets('chip labels have >= 4.5:1 contrast, selected and unselected, all chip types', (t) async {
    await t.pumpWidget(MaterialApp(
      theme: buildTheme(),
      home: Scaffold(
        body: Wrap(children: [
          ChoiceChip(key: const Key('choice-off'), label: const Text('Cotton'), selected: false, onSelected: (_) {}),
          ChoiceChip(key: const Key('choice-on'), label: const Text('Red chilli'), selected: true, onSelected: (_) {}),
          FilterChip(key: const Key('filter-off'), label: const Text('Paddy'), selected: false, onSelected: (_) {}),
          FilterChip(key: const Key('filter-on'), label: const Text('Onion'), selected: true, onSelected: (_) {}),
          // Home "Your crops" style: plain chip whose Text sets only a font size
          const Chip(key: Key('plain'), label: Text('Tomato', style: TextStyle(fontSize: 18))),
        ]),
      ),
    ));
    await t.pumpAndSettle();

    for (final k in ['choice-off', 'choice-on', 'filter-off', 'filter-on', 'plain']) {
      final (text, bg) = chipColors(t, find.byKey(Key(k)));
      final ratio = contrast(text, bg);
      expect(ratio, greaterThanOrEqualTo(4.5), reason: '$k: text $text on $bg = ${ratio.toStringAsFixed(2)}:1');
    }
    // and selected really looks different from unselected
    expect(chipColors(t, find.byKey(const Key('choice-on'))).$2,
        isNot(chipColors(t, find.byKey(const Key('choice-off'))).$2));
  });
}
