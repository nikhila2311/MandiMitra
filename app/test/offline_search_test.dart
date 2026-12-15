import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:mandimitra/features/pooling/pooling_models.dart';
import 'package:mandimitra/features/prices/price_models.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'helpers.dart';

final now = DateTime(2026, 12, 6, 10);
final located = completeProfile.copyWith(lat: 16.30, lng: 80.44, cropVarieties: {'red_chilli': 'Red'});
const offline = SocketException('Failed host lookup');

const mandis = [
  Mandi(id: 1, name: 'Guntur', district: 'Guntur', state: 'Andhra Pradesh', lat: 16.3, lng: 80.45, geocodeStatus: 'ok'),
  Mandi(id: 7, name: 'Kurnool', district: 'Kurnool', state: 'Andhra Pradesh', lat: 15.83, lng: 78.04,
      geocodeStatus: 'ok'),
  Mandi(id: 8, name: 'Warangal', district: 'Warangal', state: 'Telangana', lat: 17.97, lng: 79.6,
      geocodeStatus: 'ok'),
];

String savedList(DateTime at) =>
    jsonEncode({'at': at.toIso8601String(), 'data': [for (final m in mandis) m.toJson()]});

String cacheEntry(List<Object?> data) =>
    jsonEncode({'at': DateTime(2026, 12, 5, 18, 5).toIso8601String(), 'data': data});

final kurnoolOnion = priceRow(mandiId: 7, mandi: 'Kurnool', district: 'Kurnool', crop: 'onion', variety: 'Local',
    modal: 2569, min: 909, max: 3019, date: DateTime(2026, 12, 5), km: 260);

Future<void> openSearch(WidgetTester t) async {
  await t.tap(find.descendant(of: find.byType(NavigationBar), matching: find.text('Mandis')));
  await t.pumpAndSettle();
  await t.tap(find.byKey(const Key('open-mandi-search')));
  await t.pumpAndSettle();
}

Future<void> pick(WidgetTester t, String query, String name) async {
  await t.enterText(find.byKey(const Key('mandi-search')), query);
  await t.pumpAndSettle();
  await t.tap(find.descendant(of: find.byType(BottomSheet), matching: find.text(name)));
  await t.pumpAndSettle();
}

Finder detailList() =>
    find.descendant(of: find.byKey(const Key('detail-list')), matching: find.byType(Scrollable)).first;

/// Offline phone: every network call fails. The saved mandi list is 2 days old
/// (due for a refresh, which fails -> saved copy is used).
Future<FakePooling> pumpOffline(WidgetTester t, {Map<String, Object> extra = const {}}) async {
  final pooling = FakePooling(mandis: mandis)..mandisFailWith = offline;
  await pumpApp(t,
      auth: FakeAuth(userId: 'u1'),
      profiles: FakeProfiles({'u1': located})..failWith = offline,
      prices: FakePrices()..failWith = offline,
      pooling: pooling,
      connectivity: FakeConnectivity(online: false),
      now: now,
      prefs: {
        'language': 'en',
        'profile_cache:u1': jsonEncode(located.toJson()),
        'mandi_list_v3': savedList(now.subtract(const Duration(days: 2))),
        ...extra,
      });
  return pooling;
}

void main() {
  testWidgets('offline: search uses the saved mandi list; saved mandi shows cached prices + chart', (t) async {
    final pooling = await pumpOffline(t, extra: {
      'price_cache_v1:mandi|7': cacheEntry([kurnoolOnion.toJson()]),
      'price_cache_v1:history2|7|onion|Local': cacheEntry([
        HistoryPoint(date: DateTime(2026, 12, 1), min: 900, max: 3000, modal: 2400).toJson(),
        HistoryPoint(date: DateTime(2026, 12, 5), min: 909, max: 3019, modal: 2569).toJson(),
      ]),
    });
    await openSearch(t);
    expect(pooling.mandisCalls, 1); // tried to refresh the 2-day-old list, fell back to the saved one
    expect(find.descendant(of: find.byType(BottomSheet), matching: find.text('Warangal')), findsOneWidget);
    await pick(t, 'kurn', 'Kurnool');

    expect(find.descendant(of: find.byType(AppBar), matching: find.text('Kurnool')), findsOneWidget);
    expect(find.byKey(const Key('offline-banner')), findsOneWidget);
    expect(find.text('Last updated: 18:05, 05-12-2026 (offline)'), findsOneWidget);
    expect(find.byKey(const Key('not-cached')), findsNothing);

    await t.scrollUntilVisible(find.byKey(const Key('latest-onion-Local-FAQ')), 200, scrollable: detailList());
    expect(find.descendant(of: find.byKey(const Key('latest-onion-Local-FAQ')), matching: find.text('₹2,569')),
        findsOneWidget);
    await t.ensureVisible(find.byKey(const Key('latest-onion-Local-FAQ')));
    await t.pumpAndSettle();
    await t.tap(find.byKey(const Key('latest-onion-Local-FAQ')));
    await t.pumpAndSettle();
    await t.scrollUntilVisible(find.byKey(const Key('history-chart')), -200, scrollable: detailList());
    expect(find.byKey(const Key('history-chart')), findsOneWidget);
    expect(find.textContaining('05-12-2026: modal ₹2,569'), findsOneWidget);
  });

  testWidgets('offline: mandi with nothing saved shows the "not saved on your phone" message', (t) async {
    await pumpOffline(t);
    await openSearch(t);
    await pick(t, 'warang', 'Warangal');
    expect(find.descendant(of: find.byType(AppBar), matching: find.text('Warangal')), findsOneWidget);
    expect(find.byKey(const Key('open-maps')), findsOneWidget); // header still from the saved list
    expect(find.text("Prices for this mandi aren't saved on your phone. Connect to the internet to load them."),
        findsOneWidget);
    expect(find.byKey(const Key('history-chart')), findsNothing);
    expect(find.textContaining('No internet connection'), findsNothing); // the specific message, not the generic one
  });

  testWidgets('Telugu: not-saved message is translated', (t) async {
    await pumpOffline(t, extra: {
      'language': 'te',
      'profile_cache:u1': jsonEncode(located.copyWith(language: 'te').toJson()),
    });
    await t.tap(find.descendant(of: find.byType(NavigationBar), matching: find.text('మండీలు')));
    await t.pumpAndSettle();
    await t.tap(find.byKey(const Key('open-mandi-search')));
    await t.pumpAndSettle();
    await pick(t, 'warang', 'Warangal');
    expect(find.textContaining('ఈ మండీ ధరలు మీ ఫోన్‌లో సేవ్ కాలేదు'), findsOneWidget);
  });

  testWidgets('offline with no saved mandi list: search says it needs internet (not silently dead)', (t) async {
    final pooling = FakePooling(mandis: mandis)..mandisFailWith = offline;
    await pumpApp(t,
        auth: FakeAuth(userId: 'u1'),
        profiles: FakeProfiles({'u1': located}),
        prices: FakePrices()..failWith = offline,
        pooling: pooling,
        now: now);
    await openSearch(t);
    expect(find.byType(BottomSheet), findsNothing);
    expect(find.text('The mandi list isn\'t saved on your phone yet. Connect to the internet once to search mandis.'),
        findsOneWidget);
  });

  testWidgets('online: mandi list is saved and reused for a day (fetched at most once a day)', (t) async {
    final pooling = FakePooling(mandis: mandis);
    await pumpApp(t, auth: FakeAuth(userId: 'u1'), profiles: FakeProfiles({'u1': located}), pooling: pooling, now: now);
    await openSearch(t);
    expect(pooling.mandisCalls, 1);
    final sp = await SharedPreferences.getInstance();
    final saved = jsonDecode(sp.getString('mandi_list_v3')!) as Map<String, dynamic>;
    expect((saved['data'] as List).length, 3);
    expect((saved['data'] as List).first, containsPair('geocode_status', 'ok'));

    // next app start, 3 hours later: no network call, list from the phone
    await t.pumpWidget(const SizedBox());
    final p2 = FakePooling(mandis: mandis);
    await pumpApp(t, auth: FakeAuth(userId: 'u1'), profiles: FakeProfiles({'u1': located}), pooling: p2,
        now: now.add(const Duration(hours: 3)), prefs: {'language': 'en', 'mandi_list_v3': sp.getString('mandi_list_v3')!});
    await openSearch(t);
    expect(p2.mandisCalls, 0);
    expect(find.descendant(of: find.byType(BottomSheet), matching: find.text('Kurnool')), findsOneWidget);
  });

  testWidgets('pull-to-refresh offline says refreshing needs internet', (t) async {
    final cached = priceRow(mandiId: 9, mandi: 'Cachedpur', modal: 26500, date: DateTime(2026, 12, 4), km: 12);
    await pumpOffline(t, extra: {'price_cache_v1:nearby|red_chilli|Red|150': cacheEntry([cached.toJson()])});
    await t.tap(find.descendant(of: find.byType(NavigationBar), matching: find.text('Mandis')));
    await t.pumpAndSettle();
    await t.fling(find.byKey(const Key('price-list')), const Offset(0, 400), 1000);
    await t.pumpAndSettle();
    expect(find.text('No internet — showing saved prices. Refreshing needs an internet connection.'), findsOneWidget);
    expect(find.text('Cachedpur'), findsOneWidget);
  });
}
