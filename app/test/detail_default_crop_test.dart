import 'package:flutter_test/flutter_test.dart';
import 'package:mandimitra/features/pooling/pooling_models.dart';
import 'package:mandimitra/features/prices/price_models.dart';
import 'package:material_ui/material_ui.dart';

import 'helpers.dart';

final now = DateTime(2026, 12, 6, 10);

const guntur = Mandi(id: 1, name: 'Guntur', district: 'Guntur', state: 'Andhra Pradesh', lat: 16.3, lng: 80.45,
    geocodeStatus: 'ok');

FakePrices gunturPrices() => FakePrices(rows: [
      priceRow(mandiId: 1, crop: 'red_chilli', variety: 'Red', modal: 27500, date: DateTime(2026, 12, 4)),
      priceRow(mandiId: 1, crop: 'cotton', variety: 'Bunny', modal: 7200, min: 7000, max: 7400,
          date: DateTime(2026, 12, 5)),
    ], history: [
      HistoryPoint(date: DateTime(2026, 12, 5), min: 7000, max: 7400, modal: 7200),
    ]);

Future<void> openGuntur(WidgetTester t, List<String> crops, FakePrices prices) async {
  await pumpApp(t,
      auth: FakeAuth(userId: 'u1'),
      profiles: FakeProfiles({'u1': completeProfile.copyWith(lat: 16.3, lng: 80.44, crops: crops)}),
      prices: prices,
      pooling: FakePooling(mandis: const [guntur]),
      now: now);
  await t.tap(find.descendant(of: find.byType(NavigationBar), matching: find.text('Mandis')));
  await t.pumpAndSettle();
  await t.tap(find.byKey(const Key('open-mandi-search')));
  await t.pumpAndSettle();
  await t.tap(find.descendant(of: find.byType(BottomSheet), matching: find.text('Guntur')));
  await t.pumpAndSettle();
}

bool selected(WidgetTester t, String key) => t.widget<ChoiceChip>(find.byKey(Key(key))).selected;

Finder inChip(String key, String text) => find.descendant(of: find.byKey(Key(key)), matching: find.text(text));

void main() {
  testWidgets('my crop has no data here -> chart opens on the most recent crop; no-data crops greyed', (t) async {
    await openGuntur(t, ['paddy', 'red_chilli'], gunturPrices());

    // paddy (my first crop) has nothing at Guntur -> opens on cotton (newest price here)
    expect(selected(t, 'detail-crop-cotton'), isTrue);
    expect(selected(t, 'detail-crop-paddy'), isFalse);
    expect(find.byKey(const Key('history-chart')), findsOneWidget);
    expect(find.textContaining('05-12-2026: modal ₹7,200'), findsOneWidget);

    // crops without data at this mandi: greyed + "no data"; crops with data: plain
    expect(inChip('detail-crop-paddy', 'Paddy · no data'), findsOneWidget);
    expect(inChip('detail-crop-onion', 'Onion · no data'), findsOneWidget);
    expect(inChip('detail-crop-red_chilli', 'Red chilli'), findsOneWidget);
    expect(inChip('detail-crop-cotton', 'Cotton'), findsOneWidget);
    final paddyText = t.widget<Text>(inChip('detail-crop-paddy', 'Paddy · no data'));
    expect(paddyText.style?.color, const Color(0xFF616161));

    // still tappable: shows the named empty message instead of a chart
    await t.ensureVisible(find.byKey(const Key('detail-crop-paddy')));
    await t.pumpAndSettle();
    await t.tap(find.byKey(const Key('detail-crop-paddy')));
    await t.pumpAndSettle();
    expect(selected(t, 'detail-crop-paddy'), isTrue);
    expect(find.text('No paddy prices at Guntur in the last 30 days.'), findsOneWidget);
    expect(find.byKey(const Key('history-chart')), findsNothing);
  });

  testWidgets('my crop has data here -> chart opens on my crop', (t) async {
    await openGuntur(t, ['red_chilli', 'paddy'], gunturPrices());
    expect(selected(t, 'detail-crop-red_chilli'), isTrue);
    expect(find.byKey(const Key('history-chart')), findsOneWidget);
  });

  testWidgets('Telugu: named empty message', (t) async {
    await pumpApp(t,
        auth: FakeAuth(userId: 'u1'),
        profiles: FakeProfiles({'u1': completeProfile.copyWith(lat: 16.3, lng: 80.44, crops: ['paddy'], language: 'te')}),
        prices: FakePrices(),
        pooling: FakePooling(mandis: const [guntur]),
        now: now,
        prefs: {'language': 'te'});
    await t.tap(find.descendant(of: find.byType(NavigationBar), matching: find.text('మండీలు')));
    await t.pumpAndSettle();
    await t.tap(find.byKey(const Key('open-mandi-search')));
    await t.pumpAndSettle();
    await t.tap(find.descendant(of: find.byType(BottomSheet), matching: find.text('Guntur')));
    await t.pumpAndSettle();
    expect(find.text('గత 30 రోజుల్లో Gunturలో వరి (ధాన్యం) ధరలు లేవు.'), findsOneWidget);
  });
}
