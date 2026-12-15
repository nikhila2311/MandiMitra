import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:mandimitra/features/auth/session.dart';
import 'package:mandimitra/features/prices/price_models.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'helpers.dart';

final now = DateTime(2026, 12, 6, 10);
final located = completeProfile.copyWith(lat: 16.30, lng: 80.44, cropVarieties: {'red_chilli': 'Red'});
const offline = SocketException('Failed host lookup');

String cacheEntry(List<PriceRow> rows) => jsonEncode({
      'at': DateTime(2026, 12, 5, 18, 5).toIso8601String(),
      'data': [for (final r in rows) r.toJson()],
    });

void main() {
  testWidgets('cold start offline with saved session + cached profile -> Home offline, cached prices; '
      'quiet refresh when back online', (t) async {
    final cachedChilli = priceRow(mandiId: 9, mandi: 'Cachedpur', modal: 26500, date: DateTime(2026, 12, 4), km: 12);
    final profiles = FakeProfiles({'u1': located})..failWith = offline;
    final prices = FakePrices(rows: [
      priceRow(mandiId: 1, mandi: 'Guntur', modal: 27500, date: DateTime(2026, 12, 5), km: 2),
    ])
      ..failWith = offline;
    final net = FakeConnectivity(online: false);

    final c = await pumpApp(t,
        auth: FakeAuth(userId: 'u1'), // Supabase restored the saved session
        profiles: profiles,
        prices: prices,
        connectivity: net,
        now: now,
        prefs: {
          'language': 'en',
          'profile_cache:u1': jsonEncode(located.toJson()),
          'price_cache_v1:nearby|red_chilli|Red|100': cacheEntry([cachedChilli]),
          'price_cache_v1:nearby|red_chilli|Red|150': cacheEntry([cachedChilli]),
        });

    // Home, not the splash "needs internet" screen
    expect(c.read(sessionProvider).status, SessionStatus.ready);
    expect(c.read(sessionProvider).offline, isTrue);
    expect(find.text('Namaste, Ravi!'), findsOneWidget);
    expect(find.byKey(const Key('app-offline')), findsOneWidget);
    final chilli = find.byKey(const Key('today-red_chilli'));
    expect(find.descendant(of: chilli, matching: find.text('Nearest: Cachedpur')), findsOneWidget);
    expect(find.descendant(of: chilli, matching: find.text('₹26,500')), findsOneWidget);
    expect(find.descendant(of: chilli, matching: find.text('Last updated: 18:05, 05-12-2026 (offline)')),
        findsOneWidget);

    // Mandis tab: cached list with the offline banner
    await t.tap(find.descendant(of: find.byType(NavigationBar), matching: find.text('Mandis')));
    await t.pumpAndSettle();
    expect(find.byKey(const Key('offline-banner')), findsOneWidget);
    expect(find.text('Cachedpur'), findsOneWidget);

    // a variety picked offline is kept on the phone ...
    await t.tap(find.byKey(const Key('variety-all')));
    await t.pumpAndSettle();
    final sp = await SharedPreferences.getInstance();
    expect(sp.getBool('profile_varieties_dirty:u1'), isTrue);

    // ... connection returns: session + prices refresh quietly, no restart, no splash
    profiles.failWith = null;
    prices.failWith = null;
    net.online = true;
    await c.read(sessionProvider.notifier).checkConnection();
    await t.pumpAndSettle();
    expect(c.read(sessionProvider).offline, isFalse);
    expect(profiles.savedVarieties.last, {'red_chilli': null}); // offline choice pushed
    expect(sp.getBool('profile_varieties_dirty:u1'), isNull);
    expect(find.text('Mandi prices'), findsOneWidget); // still on the Mandis tab
    expect(find.byKey(const Key('offline-banner')), findsNothing);
    expect(find.byKey(const Key('mandi-group-1')), findsOneWidget); // fresh data
    await t.tap(find.descendant(of: find.byType(NavigationBar), matching: find.text('Home')));
    await t.pumpAndSettle();
    expect(find.byKey(const Key('app-offline')), findsNothing);
  });

  testWidgets('profile is cached whenever it loads', (t) async {
    await pumpApp(t, auth: FakeAuth(userId: 'u1'), profiles: FakeProfiles({'u1': located}), now: now);
    final sp = await SharedPreferences.getInstance();
    final cached = jsonDecode(sp.getString('profile_cache:u1')!) as Map<String, dynamic>;
    expect(cached['full_name'], 'Ravi');
    expect(cached['crop_varieties'], {'red_chilli': 'Red'});
  });

  testWidgets('cold start offline with NO saved session (first login) -> needs-internet screen', (t) async {
    final net = FakeConnectivity(online: false);
    await pumpApp(t, auth: FakeAuth(), connectivity: net, now: now);
    expect(find.textContaining('needs an internet connection for the first sign-in'), findsOneWidget);
    expect(find.text('Continue with Google'), findsNothing);

    net.online = true;
    await t.tap(find.byKey(const Key('retry-connection')));
    await t.pumpAndSettle();
    expect(find.text('Continue with Google'), findsOneWidget);
  });

  testWidgets('saved session but nothing cached yet, offline -> needs-internet error with retry', (t) async {
    await pumpApp(t,
        auth: FakeAuth(userId: 'u1'),
        profiles: FakeProfiles({'u1': located})..failWith = offline,
        connectivity: FakeConnectivity(online: false),
        now: now);
    expect(find.textContaining('No internet connection'), findsOneWidget);
    expect(find.text('Try again'), findsOneWidget);
  });

  testWidgets('sign-out removes the cached profile', (t) async {
    final c = await pumpApp(t, auth: FakeAuth(userId: 'u1'), profiles: FakeProfiles({'u1': located}), now: now);
    final sp = await SharedPreferences.getInstance();
    expect(sp.getString('profile_cache:u1'), isNotNull);
    await c.read(sessionProvider.notifier).signOut();
    await t.pumpAndSettle();
    expect(sp.getString('profile_cache:u1'), isNull);
  });
}
