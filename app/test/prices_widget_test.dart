import 'dart:convert';
import 'dart:io';

import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mandimitra/features/pooling/pooling_models.dart';
import 'package:mandimitra/features/prices/price_models.dart';
import 'package:mandimitra/features/prices/price_providers.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'helpers.dart';

final now = DateTime(2026, 12, 6, 10);
final fresh = DateTime(2026, 12, 4);
final stale = DateTime(2026, 11, 25); // 11 days old

final located = completeProfile.copyWith(lat: 16.30, lng: 80.44);

List<PriceRow> chilliRows() => [
      priceRow(mandiId: 1, mandi: 'Guntur', variety: 'Red', grade: 'FAQ', modal: 27500, date: fresh, km: 2),
      priceRow(mandiId: 1, mandi: 'Guntur', variety: 'White', grade: 'Non-FAQ', modal: 15500,
          min: 15000, max: 16000, date: fresh, km: 2),
      priceRow(mandiId: 2, mandi: 'Vijayawada', district: 'NTR', variety: 'Red', grade: 'Local',
          modal: 28000, date: fresh, km: 55),
      priceRow(mandiId: 3, mandi: 'Khammam', district: 'Khammam', variety: 'Red', grade: 'FAQ',
          modal: 26000, date: stale, km: 140),
      priceRow(mandiId: 4, mandi: 'Unknownpet', district: 'Palnadu', variety: 'Red', grade: 'FAQ',
          modal: 25000, date: fresh, km: null),
      priceRow(mandiId: 1, mandi: 'Guntur', crop: 'cotton', variety: 'Bunny', grade: 'FAQ',
          modal: 7200, min: 7000, max: 7400, date: fresh, km: 2),
    ];

FakePrices chilliPrices() => FakePrices(rows: chilliRows(), varieties: {
      'red_chilli': const [VarietyCount('Red', 33), VarietyCount('White', 9)],
      'cotton': const [VarietyCount('Bunny', 11)],
    }, history: [
      HistoryPoint(date: DateTime(2026, 11, 20), min: 25000, max: 27000, modal: 26000),
      HistoryPoint(date: DateTime(2026, 12, 4), min: 27000, max: 28000, modal: 27500),
    ]);

Future<void> goMandis(WidgetTester t) async {
  await t.tap(find.descendant(of: find.byType(NavigationBar), matching: find.byIcon(Icons.storefront_outlined)));
  await t.pumpAndSettle();
}

Future<void> tapKey(WidgetTester t, String key) async {
  await t.ensureVisible(find.byKey(Key(key)));
  await t.pumpAndSettle();
  await t.tap(find.byKey(Key(key)));
  await t.pumpAndSettle();
}

Future<void> chooseMenu(WidgetTester t, String menu, String item) async {
  await tapKey(t, menu);
  await t.tap(find.byKey(Key(item)));
  await t.pumpAndSettle();
}

Finder priceList() =>
    find.descendant(of: find.byKey(const Key('price-list')), matching: find.byType(Scrollable)).first;

Finder detailList() =>
    find.descendant(of: find.byKey(const Key('detail-list')), matching: find.byType(Scrollable)).first;

bool chipSelected(WidgetTester t, String key) => t.widget<ChoiceChip>(find.byKey(Key(key))).selected;

void main() {
  testWidgets('every row shows variety + grade (one variety and All varieties)', (t) async {
    final profiles = FakeProfiles({'u1': located.copyWith(cropVarieties: {'red_chilli': 'Red'})});
    await pumpApp(t, auth: FakeAuth(userId: 'u1'), profiles: profiles, prices: chilliPrices(), now: now);
    await goMandis(t);

    expect(chipSelected(t, 'variety-Red'), isTrue);
    var rows = find.byWidgetPredicate((w) => w.key is ValueKey<String> &&
        (w.key! as ValueKey<String>).value.startsWith('price-row-'));
    expect(rows, findsNWidgets(3)); // Red rows of located mandis; unverified one is collapsed
    for (final (id, grade) in [(1, 'FAQ'), (2, 'Local'), (3, 'FAQ')]) {
      final card = find.byKey(Key('price-row-$id-Red-$grade'));
      await t.scrollUntilVisible(card, 200, scrollable: priceList());
      expect(find.descendant(of: card, matching: find.text('Red')), findsOneWidget);
      expect(find.descendant(of: card, matching: find.text(grade)), findsOneWidget);
    }
    // unverified mandi: in the collapsed section at the bottom, with a label instead of a distance
    expect(find.byKey(const Key('price-row-4-Red-FAQ')), findsNothing);
    await t.scrollUntilVisible(find.byKey(const Key('unverified-section')), 200, scrollable: priceList());
    expect(find.text('Mandis without verified location (1)'), findsOneWidget);
    await tapKey(t, 'unverified-section');
    final unverified = find.byKey(const Key('price-row-4-Red-FAQ'));
    await t.scrollUntilVisible(unverified, 200, scrollable: priceList());
    expect(find.descendant(of: unverified, matching: find.text('Red')), findsOneWidget);
    expect(find.descendant(of: unverified, matching: find.text('FAQ')), findsOneWidget);
    expect(find.descendant(of: unverified, matching: find.textContaining('location not verified')), findsOneWidget);

    // All varieties: grouped by mandi, range + count, still variety + grade per line
    await tapKey(t, 'variety-all');
    final guntur = find.byKey(const Key('mandi-group-1'));
    expect(guntur, findsOneWidget);
    expect(find.descendant(of: guntur, matching: find.text('₹15,500 – ₹27,500')), findsOneWidget);
    expect(find.descendant(of: guntur, matching: find.textContaining('2 varieties')), findsOneWidget);
    final white = find.byKey(const Key('price-row-1-White-Non-FAQ'));
    expect(find.descendant(of: white, matching: find.text('White')), findsOneWidget);
    expect(find.descendant(of: white, matching: find.text('Non-FAQ')), findsOneWidget);
    rows = find.byWidgetPredicate((w) => w.key is ValueKey<String> &&
        (w.key! as ValueKey<String>).value.startsWith('mandi-group-'));
    expect(rows.evaluate().length, greaterThanOrEqualTo(3));
  });

  testWidgets('stale price (> 7 days) shows a warning, fresh one does not; Indian format', (t) async {
    await pumpApp(t,
        auth: FakeAuth(userId: 'u1'),
        profiles: FakeProfiles({'u1': located.copyWith(cropVarieties: {'red_chilli': 'Red'})}),
        prices: chilliPrices(),
        now: now);
    await goMandis(t);
    final staleCard = find.byKey(const Key('price-row-3-Red-FAQ'));
    await t.scrollUntilVisible(staleCard, 200, scrollable: priceList());
    expect(find.descendant(of: staleCard, matching: find.byKey(const Key('stale-warning'))), findsOneWidget);
    expect(find.descendant(of: staleCard, matching: find.textContaining('11 days old')), findsOneWidget);
    await t.scrollUntilVisible(find.byKey(const Key('price-row-1-Red-FAQ')), -200,
        scrollable: priceList());
    final freshCard = find.byKey(const Key('price-row-1-Red-FAQ'));
    expect(find.descendant(of: freshCard, matching: find.byKey(const Key('stale-warning'))), findsNothing);
    expect(find.descendant(of: freshCard, matching: find.textContaining('2 days old')), findsOneWidget);
    expect(find.descendant(of: freshCard, matching: find.textContaining('04-12-2026')), findsOneWidget);
    expect(find.descendant(of: freshCard, matching: find.text('₹27,500')), findsOneWidget);
  });

  testWidgets('sort toggle: highest price first', (t) async {
    await pumpApp(t,
        auth: FakeAuth(userId: 'u1'),
        profiles: FakeProfiles({'u1': located.copyWith(cropVarieties: {'red_chilli': 'Red'})}),
        prices: chilliPrices(),
        now: now);
    await goMandis(t);
    double top(String k) => t.getTopLeft(find.byKey(Key(k))).dy;
    expect(top('price-row-1-Red-FAQ'), lessThan(top('price-row-2-Red-Local')));
    await chooseMenu(t, 'sort-menu', 'sort-highest');
    expect(top('price-row-2-Red-Local'), lessThan(top('price-row-1-Red-FAQ')));
  });

  testWidgets('offline: cached prices shown with "Last updated ... (offline)" banner', (t) async {
    final cached = [priceRow(mandiId: 9, mandi: 'Cachedpur', variety: 'Red', modal: 26500, date: fresh, km: 12)];
    final prices = chilliPrices()..failWith = const SocketException('Failed host lookup');
    await pumpApp(t,
        auth: FakeAuth(userId: 'u1'),
        profiles: FakeProfiles({'u1': located.copyWith(cropVarieties: {'red_chilli': 'Red'})}),
        prices: prices,
        now: now,
        prefs: {
          'language': 'en',
          'price_cache_v1:nearby|red_chilli|Red|150': jsonEncode({
            'at': DateTime(2026, 12, 5, 18, 5).toIso8601String(),
            'data': [for (final r in cached) r.toJson()],
          }),
        });
    await goMandis(t);
    expect(find.byKey(const Key('offline-banner')), findsOneWidget);
    expect(find.text('Last updated: 18:05, 05-12-2026 (offline)'), findsOneWidget);
    expect(find.text('Cachedpur'), findsOneWidget);
    expect(find.text('₹26,500'), findsOneWidget);
  });

  testWidgets('online fetch is cached, then shown when the network drops', (t) async {
    final prices = chilliPrices();
    final c = await pumpApp(t,
        auth: FakeAuth(userId: 'u1'),
        profiles: FakeProfiles({'u1': located.copyWith(cropVarieties: {'red_chilli': 'Red'})}),
        prices: prices,
        now: now);
    await goMandis(t);
    expect(find.byKey(const Key('offline-banner')), findsNothing);
    prices.failWith = const SocketException('offline');
    c.invalidate(nearbyPricesProvider((crop: 'red_chilli', variety: 'Red', radiusKm: 150)));
    await t.pumpAndSettle();
    expect(find.byKey(const Key('offline-banner')), findsOneWidget);
    expect(find.byKey(const Key('price-row-1-Red-FAQ')), findsOneWidget);
  });

  testWidgets('variety chip choice is saved per crop and preselected next time', (t) async {
    final profiles = FakeProfiles({'u1': located});
    final prices = chilliPrices();
    await pumpApp(t, auth: FakeAuth(userId: 'u1'), profiles: profiles, prices: prices, now: now);
    await goMandis(t);
    expect(chipSelected(t, 'variety-all'), isTrue); // default
    await tapKey(t, 'variety-White');
    expect(profiles.savedVarieties.last, {'red_chilli': 'White'});
    expect(find.byKey(const Key('price-row-1-White-Non-FAQ')), findsOneWidget);
    expect(find.byKey(const Key('price-row-1-Red-FAQ')), findsNothing);
    expect(prices.nearbyCalls.last, ('red_chilli', 'White', 150.0));

    // other crop keeps its own choice
    await tapKey(t, 'crop-cotton');
    expect(chipSelected(t, 'variety-all'), isTrue);

    // "next time": a fresh app start loads the saved profile
    await t.pumpWidget(const SizedBox());
    await pumpApp(t, auth: FakeAuth(userId: 'u1'), profiles: profiles, prices: prices, now: now);
    await goMandis(t);
    expect(chipSelected(t, 'variety-White'), isTrue);
    expect(chipSelected(t, 'variety-all'), isFalse);
  });

  testWidgets('Home "Today\'s prices" card: nearest + best within 100 km, tap opens Mandis', (t) async {
    await pumpApp(t,
        auth: FakeAuth(userId: 'u1'),
        profiles: FakeProfiles({'u1': located.copyWith(cropVarieties: {'red_chilli': 'Red'})}),
        prices: chilliPrices(),
        now: now);
    final card = find.byKey(const Key('todays-prices'));
    expect(find.descendant(of: card, matching: find.text("Today's prices for your crops")), findsOneWidget);
    final chilli = find.byKey(const Key('today-red_chilli'));
    expect(find.descendant(of: chilli, matching: find.text('Red chilli · Red')), findsOneWidget);
    expect(find.descendant(of: chilli, matching: find.text('Nearest: Guntur')), findsOneWidget);
    expect(find.descendant(of: chilli, matching: find.text('₹27,500')), findsOneWidget);
    expect(find.descendant(of: chilli, matching: find.text('Best within 100 km: Vijayawada')), findsOneWidget);
    expect(find.descendant(of: chilli, matching: find.text('₹28,000')), findsOneWidget);
    expect(find.descendant(of: chilli, matching: find.textContaining('Khammam')), findsNothing); // 140 km
    final cotton = find.byKey(const Key('today-cotton'));
    expect(find.descendant(of: cotton, matching: find.text('Cotton · All varieties')), findsOneWidget);
    expect(find.descendant(of: cotton, matching: find.text('₹7,200')), findsOneWidget);

    await t.tap(find.descendant(of: cotton, matching: find.text('Cotton · All varieties')));
    await t.pumpAndSettle();
    expect(find.text('Mandi prices'), findsOneWidget);
    expect(chipSelected(t, 'crop-cotton'), isTrue);
    expect(find.byKey(const Key('mandi-group-1')), findsOneWidget);
  });

  testWidgets('mandi detail: header, latest table for all crops, 30-day chart, empty state', (t) async {
    final prices = chilliPrices();
    await pumpApp(t,
        auth: FakeAuth(userId: 'u1'),
        profiles: FakeProfiles({'u1': located.copyWith(cropVarieties: {'red_chilli': 'Red'})}),
        prices: prices,
        now: now);
    await goMandis(t);
    await t.tap(find.byKey(const Key('price-row-1-Red-FAQ')));
    await t.pumpAndSettle();
    expect(find.byKey(const Key('open-maps')), findsOneWidget);
    expect(find.text('2.0 km'), findsOneWidget);
    expect(find.byKey(const Key('history-chart')), findsOneWidget);
    expect(find.textContaining('04-12-2026: modal ₹27,500'), findsOneWidget); // latest day preselected
    await t.scrollUntilVisible(find.byKey(const Key('latest-cotton-Bunny-FAQ')), 200, scrollable: detailList());
    expect(find.byKey(const Key('latest-red_chilli-White-Non-FAQ')), findsOneWidget);

    prices.historyPoints = const [];
    await t.ensureVisible(find.byKey(const Key('latest-cotton-Bunny-FAQ')));
    await t.pumpAndSettle();
    await t.tap(find.byKey(const Key('latest-cotton-Bunny-FAQ')));
    await t.pumpAndSettle();
    await t.scrollUntilVisible(find.byKey(const Key('empty-state')), -200, scrollable: detailList());
    expect(find.text('No cotton prices at Guntur in the last 30 days.'), findsOneWidget);
  });

  testWidgets('no location: banner, prices still listed', (t) async {
    await pumpApp(t,
        auth: FakeAuth(userId: 'u1'),
        profiles: FakeProfiles({'u1': completeProfile}),
        prices: chilliPrices(),
        now: now);
    await goMandis(t);
    expect(find.byKey(const Key('no-location')), findsOneWidget);
    expect(find.byKey(const Key('mandi-group-1')), findsOneWidget);
  });

  testWidgets('distance selector filters, is remembered per user; All AP+TS lists unverified normally', (t) async {
    final prices = chilliPrices();
    final profiles = FakeProfiles({
      'u1': located.copyWith(cropVarieties: {'red_chilli': 'Red'}),
      'u2': located.copyWith(cropVarieties: {'red_chilli': 'Red'}),
    });
    await pumpApp(t, auth: FakeAuth(userId: 'u1'), profiles: profiles, prices: prices, now: now);
    await goMandis(t);
    expect(find.descendant(of: find.byKey(const Key('radius-menu')), matching: find.text('150 km')), findsOneWidget);
    expect(find.byKey(const Key('price-row-2-Red-Local')), findsOneWidget); // Vijayawada 55 km

    await chooseMenu(t, 'radius-menu', 'radius-50');
    expect(prices.nearbyCalls.last.$3, 50);
    expect(find.byKey(const Key('price-row-1-Red-FAQ')), findsOneWidget); // 2 km
    expect(find.byKey(const Key('price-row-2-Red-Local')), findsNothing); // 55 km
    expect(find.byKey(const Key('price-row-3-Red-FAQ')), findsNothing); // 140 km
    expect(find.byKey(const Key('unverified-section')), findsOneWidget);
    final sp = await SharedPreferences.getInstance();
    expect(sp.getInt('price_radius_km:u1'), 50);

    // All AP+TS: everything, unverified listed normally (no collapsed section)
    await chooseMenu(t, 'radius-menu', 'radius-all');
    expect(prices.nearbyCalls.last.$3, greaterThanOrEqualTo(1000));
    expect(find.byKey(const Key('unverified-section')), findsNothing);
    await t.scrollUntilVisible(find.byKey(const Key('price-row-4-Red-FAQ')), 200, scrollable: priceList());
    expect(sp.getInt('price_radius_km:u1'), 0);

    // next start: u1 gets "All AP+TS" back, u2 still has the default 150 km
    await t.pumpWidget(const SizedBox());
    await pumpApp(t, auth: FakeAuth(userId: 'u1'), profiles: profiles, prices: prices, now: now,
        prefs: {'language': 'en', 'price_radius_km:u1': 0, 'price_radius_km:u2': 150});
    await goMandis(t);
    expect(find.descendant(of: find.byKey(const Key('radius-menu')), matching: find.text('All AP+TS')), findsOneWidget);
    await t.pumpWidget(const SizedBox());
    await pumpApp(t, auth: FakeAuth(userId: 'u2'), profiles: profiles, prices: prices, now: now,
        prefs: {'language': 'en', 'price_radius_km:u1': 0});
    await goMandis(t);
    expect(find.descendant(of: find.byKey(const Key('radius-menu')), matching: find.text('150 km')), findsOneWidget);
  });

  testWidgets('search finds any mandi by name and opens its detail page', (t) async {
    final kurnoolDate = DateTime(2026, 12, 5);
    final prices = chilliPrices()
      ..rows = [
        ...chilliRows(),
        priceRow(mandiId: 7, mandi: 'Kurnool', district: 'Kurnool', crop: 'onion', variety: 'Local',
            grade: 'FAQ', modal: 2569, min: 909, max: 3019, date: kurnoolDate, km: 230),
      ];
    final pooling = FakePooling(mandis: const [
      Mandi(id: 1, name: 'Guntur', district: 'Guntur', state: 'Andhra Pradesh', lat: 16.3, lng: 80.45,
          geocodeStatus: 'ok'),
      Mandi(id: 7, name: 'Kurnool', district: 'Kurnool', state: 'Andhra Pradesh', lat: 15.83, lng: 78.04,
          geocodeStatus: 'ok'),
      Mandi(id: 8, name: 'Warangal', district: 'Warangal', state: 'Telangana', lat: 17.97, lng: 79.6,
          geocodeStatus: 'ok'),
    ]);
    await pumpApp(t, auth: FakeAuth(userId: 'u1'), profiles: FakeProfiles({'u1': located}),
        prices: prices, pooling: pooling, now: now);
    await goMandis(t);
    await tapKey(t, 'open-mandi-search');
    await t.enterText(find.byKey(const Key('mandi-search')), 'kurn');
    await t.pumpAndSettle();
    final sheet = find.byType(BottomSheet);
    expect(find.descendant(of: sheet, matching: find.text('Guntur')), findsNothing);
    expect(find.descendant(of: sheet, matching: find.text('Warangal')), findsNothing);
    await t.tap(find.descendant(of: sheet, matching: find.text('Kurnool')));
    await t.pumpAndSettle();

    expect(find.descendant(of: find.byType(AppBar), matching: find.text('Kurnool')), findsOneWidget);
    expect(find.byKey(const Key('open-maps')), findsOneWidget);
    expect(find.textContaining('km'), findsWidgets); // distance from the farmer (verified location)
    await t.scrollUntilVisible(find.byKey(const Key('latest-onion-Local-FAQ')), 200, scrollable: detailList());
    final row = find.byKey(const Key('latest-onion-Local-FAQ'));
    expect(find.descendant(of: row, matching: find.text('₹2,569')), findsOneWidget);
    expect(find.descendant(of: row, matching: find.textContaining('05-12-2026')), findsOneWidget);
  });

  testWidgets('All varieties: a row older than the card date shows its own date and age', (t) async {
    final prices = chilliPrices()
      ..rows = [
        priceRow(mandiId: 1, mandi: 'Guntur', variety: 'Red', modal: 27500, date: fresh, km: 2),
        priceRow(mandiId: 1, mandi: 'Guntur', variety: 'White', grade: 'Non-FAQ', modal: 15500, date: stale, km: 2),
      ];
    await pumpApp(t, auth: FakeAuth(userId: 'u1'), profiles: FakeProfiles({'u1': located}), prices: prices, now: now);
    await goMandis(t);
    final card = find.byKey(const Key('mandi-group-1'));
    expect(find.descendant(of: card, matching: find.textContaining('Price date: 04-12-2026')), findsOneWidget);
    final own = find.byKey(const Key('row-date-1-White-Non-FAQ'));
    expect(find.descendant(of: own, matching: find.text('25-11-2026, 11 days old')), findsOneWidget);
    expect(find.descendant(of: own, matching: find.byKey(const Key('stale-warning'))), findsOneWidget);
    expect(find.byKey(const Key('row-date-1-Red-FAQ')), findsNothing); // same as card date
  });

  group('360dp layout', () {
    setUpAll(() async => loadAppFonts());

    for (final lang in ['en', 'te']) {
      testWidgets('Mandis, detail and Home fit at 360dp, nav on one line ($lang)', (t) async {
        await pumpApp(t,
            auth: FakeAuth(userId: 'u1'),
            profiles: FakeProfiles({'u1': located.copyWith(language: lang, cropVarieties: {'red_chilli': 'Red'})}),
            prices: chilliPrices(),
            now: now,
            prefs: {'language': lang});
        await t.binding.setSurfaceSize(const Size(360, 740));
        await t.pumpAndSettle();
        expect(t.takeException(), isNull, reason: 'home');

        await goMandis(t);
        expect(t.takeException(), isNull, reason: 'mandis (one variety)');
        await tapKey(t, 'variety-all');
        expect(t.takeException(), isNull, reason: 'mandis (all varieties)');
        await chooseMenu(t, 'sort-menu', 'sort-highest');
        expect(t.takeException(), isNull, reason: 'sort');
        await chooseMenu(t, 'radius-menu', 'radius-all');
        expect(t.takeException(), isNull, reason: 'radius all');
        expect(find.descendant(of: find.byKey(const Key('radius-menu')), matching: find.byType(Text)), findsOneWidget);
        await chooseMenu(t, 'radius-menu', 'radius-300');

        // nav labels: one line each
        for (final e in find.descendant(of: find.byType(NavigationBar), matching: find.byType(Text)).evaluate()) {
          final p = e.findRenderObject()! as RenderParagraph;
          expect(p.getMaxIntrinsicWidth(double.infinity), lessThanOrEqualTo(p.size.width + 0.5),
              reason: (e.widget as Text).data);
        }

        await tapKey(t, 'mandi-group-1');
        expect(find.byKey(const Key('live-status-1')), findsOneWidget); // live status on top
        expect(t.takeException(), isNull, reason: 'detail top');
        // the chart is below the live status card at 360x740
        await t.scrollUntilVisible(find.byKey(const Key('history-chart')), 200, scrollable: detailList());
        expect(find.byKey(const Key('history-chart')), findsOneWidget);
        expect(t.takeException(), isNull, reason: 'detail');
        await t.scrollUntilVisible(find.byKey(const Key('latest-cotton-Bunny-FAQ')), 300, scrollable: detailList());
        expect(t.takeException(), isNull, reason: 'detail table');
      });
    }
  });
}
