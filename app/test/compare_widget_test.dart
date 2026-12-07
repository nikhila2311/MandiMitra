import 'dart:io' show SocketException;

import 'package:flutter/rendering.dart' show RenderParagraph;
import 'package:flutter_test/flutter_test.dart';
import 'package:mandimitra/features/compare/compare_logic.dart';
import 'package:mandimitra/features/auth/session.dart';
import 'package:mandimitra/core/locale.dart' show sharedPrefsProvider;
import 'package:mandimitra/features/compare/compare_page.dart' show ResultCard, rupeesSigned;
import 'package:mandimitra/features/compare/compare_providers.dart' show compareRadiusProvider;
import 'package:mandimitra/features/compare/compare_repository.dart';
import 'package:mandimitra/features/prices/price_models.dart';
import 'package:mandimitra/features/prices/price_logic.dart' show formatRupees;
import 'package:material_ui/material_ui.dart';

import 'helpers.dart';

const offline = SocketException('Failed host lookup');
final now = DateTime(2026, 12, 6, 10);
final located = completeProfile.copyWith(lat: 16.30, lng: 80.44, cropVarieties: {'red_chilli': 'Red'});

Candidate cand(int id, String name, double price, double? roadKm,
        {int daysOld = 1, double? straight, String variety = 'Red', double? min, double? max}) =>
    Candidate(
      mandiId: id, mandiName: name, district: '$name Dt', state: 'Andhra Pradesh', lat: 16.0 + id / 10, lng: 80.0,
      variety: variety, grade: 'FAQ', arrivalDate: DateTime(2026, 12, 6 - daysOld), modalPrice: price,
      minPrice: min ?? price - 500, maxPrice: max ?? price + 500, daysOld: daysOld,
      straightKm: straight ?? (roadKm ?? 50) / 1.3, roadKm: roadKm, roadMinutes: roadKm == null ? null : roadKm * 1.5,
    );

/// PLAN.md mandis: Nellore nearest, Guntur best.
List<Candidate> planMandis() => [
      cand(1, 'Nellore', 9000, 30),
      cand(2, 'Guntur', 10000, 90),
      cand(3, 'Vijayawada', 9700, 60),
    ];

FakePrices varieties() => FakePrices(varieties: {
      'red_chilli': const [VarietyCount('Red', 40), VarietyCount('White', 10)],
      'cotton': const [VarietyCount('Unginned', 30)],
    });

Future<void> goCompare(WidgetTester t) async {
  await t.tap(find.descendant(of: find.byType(NavigationBar), matching: find.text(
      Localizations.localeOf(t.element(find.byType(NavigationBar))).languageCode == 'te' ? 'పోల్చండి' : 'Compare')));
  await t.pumpAndSettle();
}

Future<void> tapKey(WidgetTester t, String key) async {
  await t.ensureVisible(find.byKey(Key(key)));
  await t.pumpAndSettle();
  await t.tap(find.byKey(Key(key)));
  await t.pumpAndSettle();
}

Finder compareList() =>
    find.descendant(of: find.byKey(const Key('compare-list')), matching: find.byType(Scrollable)).first;

Future<void> scrollTo(WidgetTester t, String key) async {
  await t.scrollUntilVisible(find.byKey(Key(key)), 250, scrollable: compareList());
  await t.pumpAndSettle();
}

Future<void> enterQty(WidgetTester t, String q) async {
  await t.enterText(find.byKey(const Key('qty-field')), q);
  await t.pumpAndSettle();
}

String textOf(WidgetTester t, String key) => (t.widget<Text>(find.byKey(Key(key)))).data!;

/// Default transport = first vehicle (tractor, 40 q, Rs 35/km, min 1,500); default costs from FakeCompare.
const defaults = CostSettings(commissionPct: 1, marketFeePct: 1, hamaliPerQ: 15, weighingPerQ: 3, miscPerQ: 5);
int expectedNet(double price, double km, {CostSettings costs = defaults, Transport? transport}) => calculateNetReturn(
      quantityQ: 50, price: price, roadKm: km, minPrice: price - 500, maxPrice: price + 500,
      costs: costs, transport: transport ?? OwnVehicle(testVehicles.first),
    ).net;

void main() {
  testWidgets('ranked by net, "Rs X more than nearest" chips, best banner, estimate note', (t) async {
    final cmp = FakeCompare(candidates: planMandis());
    await pumpApp(t, auth: FakeAuth(userId: 'u1'), profiles: FakeProfiles({'u1': located}),
        prices: varieties(), compare: cmp, now: now);
    await goCompare(t);
    expect(find.byKey(const Key('estimate-note')), findsOneWidget);
    expect(find.byKey(const Key('compare-enter-qty')), findsOneWidget);
    await enterQty(t, '50');

    final nets = {1: expectedNet(9000, 30), 2: expectedNet(10000, 90), 3: expectedNet(9700, 60)};
    // Nellore 450000-2*1500(min charge)-1150-4500-4500 ... computed by the same pure function
    final order = (nets.entries.toList()..sort((a, b) => b.value.compareTo(a.value))).map((e) => e.key).toList();
    expect(order, [2, 3, 1]);
    final cards = find.byType(ResultCard);
    expect(cards, findsNWidgets(3));
    final ys = [for (final id in order) t.getTopLeft(find.byKey(Key('result-$id'))).dy];
    expect(ys, orderedEquals([...ys]..sort()), reason: 'cards in net order');

    for (final e in nets.entries) {
      expect(textOf(t, 'net-${e.key}'), rupeesSigned(e.value));
    }
    expect(find.descendant(of: find.byKey(const Key('diff-1')), matching: find.text('Nearest')), findsOneWidget);
    final more = nets[2]! - nets[1]!;
    expect(find.descendant(of: find.byKey(const Key('diff-2')),
        matching: find.text('${formatRupees(more)} more than nearest')), findsOneWidget);
    expect(find.text('Best estimated return: Guntur, ${formatRupees(more)} more than Nellore'), findsOneWidget);
    expect(find.byKey(const Key('estimate-note')), findsOneWidget);
    // variety + grade + price date on every card
    expect(find.text('Red'), findsWidgets);
    expect(cmp.candidateCalls.single.$2, 'Red');
    // cached road distances: the Edge Function is not called
    expect(cmp.roadCalls, isEmpty);
  });

  testWidgets('breakdown expands and adds up to the net exactly', (t) async {
    await pumpApp(t, auth: FakeAuth(userId: 'u1'), profiles: FakeProfiles({'u1': located}),
        prices: varieties(), compare: FakeCompare(candidates: planMandis()), now: now);
    await goCompare(t);
    await enterQty(t, '50');
    expect(find.byKey(const Key('bd-2')), findsNothing);
    await tapKey(t, 'bd-toggle-2');
    expect(find.byKey(const Key('bd-2')), findsOneWidget);
    final b = calculateNetReturn(quantityQ: 50, price: 10000, roadKm: 90, costs: defaults,
        transport: OwnVehicle(testVehicles.first));
    final bd = find.byKey(const Key('bd-2'));
    for (final s in [
      'Sale value (50 q × ₹10,000)', '₹5,00,000',
      'Transport (2 trips)', '− ${formatRupees(b.transport)}',
      'Hamali / loading', '− ₹750',
      'Weighing', '− ₹150',
      'Other charges', '− ₹250',
      'Commission (1%)', 'Market fee (1%)', '− ₹5,000',
      'Net',
    ]) {
      expect(find.descendant(of: bd, matching: find.text(s)), findsWidgets, reason: s);
    }
    expect(b.gross - b.totalCosts, b.net);
    expect(t.widget<Text>(find.descendant(of: bd, matching: find.byKey(const Key('bd-net')))).data, rupeesSigned(b.net));
    await tapKey(t, 'bd-toggle-2');
    expect(find.byKey(const Key('bd-2')), findsNothing);
  });

  testWidgets('stale price (> 3 days) shows a warning; fresh does not', (t) async {
    await pumpApp(t, auth: FakeAuth(userId: 'u1'), profiles: FakeProfiles({'u1': located}), prices: varieties(),
        compare: FakeCompare(candidates: [cand(1, 'Fresh', 9000, 20, daysOld: 3), cand(2, 'Old', 9500, 25, daysOld: 6)]),
        now: now);
    await goCompare(t);
    await enterQty(t, '10');
    expect(find.byKey(const Key('stale-1')), findsNothing);
    expect(find.byKey(const Key('stale-2')), findsOneWidget);
    expect(find.descendant(of: find.byKey(const Key('stale-2')), matching: find.text('6 days old')), findsOneWidget);
  });

  testWidgets('no-price mandis listed as "no recent price", never as Rs 0; zero quantity rejected', (t) async {
    final noPrice = Candidate(mandiId: 9, mandiName: 'Empty', district: 'X', variety: 'Red',
        arrivalDate: DateTime(2026, 11, 1), modalPrice: null, straightKm: 5, roadKm: 6);
    await pumpApp(t, auth: FakeAuth(userId: 'u1'), profiles: FakeProfiles({'u1': located}), prices: varieties(),
        compare: FakeCompare(candidates: [cand(1, 'A', 9000, 20), noPrice],
            noRecentRows: [NoRecentPrice(mandiId: 7, mandiName: 'Old Yard', district: 'Y', lastDate: DateTime(2026, 11, 10))]),
        now: now);
    await goCompare(t);
    await enterQty(t, '0');
    expect(find.text('Enter quintals (more than 0)'), findsOneWidget);
    expect(find.byKey(const Key('result-1')), findsNothing);
    await enterQty(t, '10');
    expect(find.byKey(const Key('result-1')), findsOneWidget);
    expect(find.byKey(const Key('result-9')), findsNothing);
    await t.ensureVisible(find.byKey(const Key('no-recent')));
    expect(find.text('Empty, X — last price 01-11-2026'), findsOneWidget);
    expect(find.text('Old Yard, Y — last price 10-11-2026'), findsOneWidget);
    expect(find.text('₹0'), findsNothing);
  });

  testWidgets('edit costs: sheet shows placeholder note, edits persist per user and change results; reset', (t) async {
    final profiles = FakeProfiles({'u1': located});
    final c = await pumpApp(t, auth: FakeAuth(userId: 'u1'), profiles: profiles, prices: varieties(),
        compare: FakeCompare(candidates: planMandis()), now: now);
    await goCompare(t);
    await enterQty(t, '50');
    final before = textOf(t, 'net-2');
    await tapKey(t, 'edit-costs');
    expect(find.byKey(const Key('placeholder-note')), findsOneWidget);
    expect(find.text('Default: 1'), findsWidgets);
    expect(find.text('Rate is per km from your village to the mandi (one way). '
        'The empty return trip is included in the rate.'), findsOneWidget);
    await t.enterText(find.byKey(const Key('cost-commission_pct')), '3');
    await t.enterText(find.byKey(const Key('cost-rate')), '40');
    await tapKey(t, 'costs-save');
    expect(find.byKey(const Key('placeholder-note')), findsNothing);
    expect(profiles.savedCosts.last, {'commission_pct': 3.0, 'rate_per_km:tractor_trolley': 40.0});
    final edited = CostSettings(commissionPct: 3, marketFeePct: 1, hamaliPerQ: 15, weighingPerQ: 3, miscPerQ: 5);
    expect(textOf(t, 'net-2'), rupeesSigned(expectedNet(10000, 90, costs: edited,
        transport: OwnVehicle(testVehicles.first.withRate(40)))));
    expect(textOf(t, 'net-2'), isNot(before));

    // kept after a restart (profile copy on the server)
    expect(profiles.rows['u1']!.costOverrides['commission_pct'], 3.0);
    expect(c.read(sessionProvider).profile!.costOverrides['commission_pct'], 3.0);
    await tapKey(t, 'edit-costs');
    expect(t.widget<TextField>(find.byKey(const Key('cost-commission_pct'))).controller!.text, '3');
    await tapKey(t, 'costs-reset');
    expect(profiles.savedCosts.last, isEmpty);
    expect(textOf(t, 'net-2'), before);
  });

  testWidgets('invalid cost input is refused', (t) async {
    await pumpApp(t, auth: FakeAuth(userId: 'u1'), profiles: FakeProfiles({'u1': located}), prices: varieties(),
        compare: FakeCompare(candidates: planMandis()), now: now);
    await goCompare(t);
    await tapKey(t, 'edit-costs');
    await t.enterText(find.byKey(const Key('cost-commission_pct')), '25');
    await t.enterText(find.byKey(const Key('cost-hamali_per_q')), '');
    await tapKey(t, 'costs-save');
    expect(find.text('At most 20%'), findsOneWidget);
    expect(find.text('Enter a number, 0 or more'), findsOneWidget);
    expect(find.byKey(const Key('placeholder-note')), findsOneWidget); // sheet still open
  });

  testWidgets('travel time follows the vehicle: 89.8 km = about 3 h by tractor, not the 1 h 9 min car time',
      (t) async {
    final cmp = FakeCompare(candidates: [
      cand(1, 'Kothavalasa', 9000, 38.6),
      Candidate(mandiId: 2, mandiName: 'Narasannapet', district: 'Srikakulam', variety: 'Red', grade: 'FAQ',
          arrivalDate: DateTime(2026, 12, 5), modalPrice: 9500, minPrice: 9000, maxPrice: 10000, daysOld: 1,
          straightKm: 70, roadKm: 89.8, roadMinutes: 69, lat: 18.4, lng: 84.0),
    ]);
    await pumpApp(t, auth: FakeAuth(userId: 'u1'), profiles: FakeProfiles({'u1': located}), prices: varieties(),
        compare: cmp, now: now);
    await goCompare(t);
    await enterQty(t, '20');
    expect(textOf(t, 'time-2'), 'about 3 h by tractor'); // 89.8 km at 30 km/h
    expect(textOf(t, 'time-1'), 'about 1 h 17 min by tractor'); // 38.6 km
    expect(find.text('1 h 42 min more travel'), findsOneWidget); // 179.6 - 77.2 min at tractor speed

    await tapKey(t, 'transport-menu');
    await t.tap(find.byKey(const Key('transport-own-lorry_10w')));
    await t.pumpAndSettle();
    expect(textOf(t, 'time-2'), 'about 1 h 48 min by lorry'); // 50 km/h

    await tapKey(t, 'transport-menu');
    await t.tap(find.byKey(const Key('transport-fixed')));
    await t.pumpAndSettle();
    await t.enterText(find.byKey(const Key('fixed-field')), '2000');
    await t.pumpAndSettle();
    expect(textOf(t, 'time-2'), 'about 1 h 9 min by road'); // no vehicle: routing time
  });

  testWidgets('driver quote on one card: full price, then shared 30 of 80 q = Rs 3,375; others stay estimates',
      (t) async {
    await pumpApp(t, auth: FakeAuth(userId: 'u1'), profiles: FakeProfiles({'u1': located}), prices: varieties(),
        compare: FakeCompare(candidates: planMandis()), now: now);
    await goCompare(t);
    await enterQty(t, '30');
    final otherBefore = textOf(t, 'net-1');
    await tapKey(t, 'quote-btn-2');
    expect(find.byKey(const Key('quote-load')), findsNothing); // own vehicle: no load box
    await t.enterText(find.byKey(const Key('quote-price')), '9000');
    await tapKey(t, 'quote-save');
    expect(textOf(t, 'quote-tag-2'), 'Your quote: ₹9,000');
    final full = calculateNetReturn(quantityQ: 30, price: 10000, minPrice: 9500, maxPrice: 10500,
        costs: defaults, transport: const QuotedTransport(9000));
    expect(textOf(t, 'net-2'), rupeesSigned(full.net));
    expect(textOf(t, 'net-1'), otherBefore);
    expect(find.byKey(const Key('quote-tag-1')), findsNothing);
    await tapKey(t, 'bd-toggle-2');
    expect(find.descendant(of: find.byKey(const Key('bd-2')), matching: find.text('Transport (your quote)')), findsOneWidget);
    expect(find.descendant(of: find.byKey(const Key('bd-2')), matching: find.text('− ₹9,000')), findsOneWidget);

    // switch to a shared truck: the quote dialog asks for the total load
    await t.scrollUntilVisible(find.byKey(const Key('transport-menu')), -250, scrollable: compareList());
    await tapKey(t, 'transport-menu');
    await t.tap(find.byKey(const Key('transport-shared')));
    await t.pumpAndSettle();
    await scrollTo(t, 'quote-btn-2');
    await tapKey(t, 'quote-btn-2');
    await t.enterText(find.byKey(const Key('quote-load')), '20');
    await tapKey(t, 'quote-save');
    expect(find.text('Must be at least your 30 q'), findsOneWidget); // rejected, dialog stays
    await t.enterText(find.byKey(const Key('quote-load')), '80');
    await tapKey(t, 'quote-save');
    expect(textOf(t, 'quote-tag-2'), 'Your quote: ₹9,000, your share ₹3,375');
    if (find.byKey(const Key('bd-2')).evaluate().isEmpty) await tapKey(t, 'bd-toggle-2');
    expect(find.descendant(of: find.byKey(const Key('bd-2')), matching: find.text('Transport (your share of your quote)')),
        findsOneWidget);
    expect(find.descendant(of: find.byKey(const Key('bd-2')), matching: find.text('− ₹3,375')), findsOneWidget);

    // remove the quote -> back to the estimate
    await tapKey(t, 'quote-btn-2');
    await tapKey(t, 'quote-remove');
    expect(find.byKey(const Key('quote-tag-2')), findsNothing);
  });

  testWidgets('shared truck: total load (default = vehicle full), note, and load below my quantity rejected',
      (t) async {
    final profiles = FakeProfiles({'u1': located});
    await pumpApp(t, auth: FakeAuth(userId: 'u1'), profiles: profiles, prices: varieties(),
        compare: FakeCompare(candidates: planMandis()), now: now);
    await goCompare(t);
    await enterQty(t, '30');
    await tapKey(t, 'transport-menu');
    await t.tap(find.byKey(const Key('transport-shared')));
    await t.pumpAndSettle();
    // default vehicle = tractor, 40 q
    expect(find.text('Default: 40 q (vehicle full)'), findsOneWidget);
    expect(textOf(t, 'shared-note'),
        'Your share assumes 40 q in total. If fewer farmers join, your share is higher.');
    await t.enterText(find.byKey(const Key('shared-load-field')), '20');
    await t.pumpAndSettle();
    expect(find.text('Must be at least your 30 q'), findsWidgets);
    expect(find.byKey(const Key('compare-load-too-small')), findsOneWidget);
    expect(find.byKey(const Key('result-2')), findsNothing);
    await t.enterText(find.byKey(const Key('shared-load-field')), '35');
    await t.pumpAndSettle();
    expect(profiles.savedCosts.last['shared_total_q'], 35.0);
    expect(textOf(t, 'shared-note'),
        'Your share assumes 35 q in total. If fewer farmers join, your share is higher.');
    // Guntur 90 km x Rs 35 = 3,150 per tractor; my 30 of 35 q -> 2,700
    final b = calculateNetReturn(quantityQ: 30, price: 10000, minPrice: 9500, maxPrice: 10500, roadKm: 90,
        costs: defaults, transport: SharedTruck(testVehicles.first, totalLoadQ: 35));
    expect(b.transport, 2700);
    expect(textOf(t, 'net-2'), rupeesSigned(b.net));
  });

  testWidgets('fixed transport and shared truck (shows both numbers); choice is saved', (t) async {
    final profiles = FakeProfiles({'u1': located});
    await pumpApp(t, auth: FakeAuth(userId: 'u1'), profiles: profiles, prices: varieties(),
        compare: FakeCompare(candidates: planMandis()), now: now);
    await goCompare(t);
    await enterQty(t, '50');

    await tapKey(t, 'transport-menu');
    await t.tap(find.byKey(const Key('transport-fixed')));
    await t.pumpAndSettle();
    expect(find.text('Enter the transport cost in rupees'), findsWidgets);
    await t.enterText(find.byKey(const Key('fixed-field')), '3000');
    await t.pumpAndSettle();
    expect(textOf(t, 'net-1'), rupeesSigned(expectedNet(9000, 30, transport: const FixedTransport(3000))));
    expect(profiles.savedCosts.last['transport_mode'], 'fixed');
    expect(profiles.savedCosts.last['fixed_transport_rs'], 3000);

    await tapKey(t, 'transport-menu');
    await t.tap(find.byKey(const Key('transport-shared')));
    await t.pumpAndSettle();
    await tapKey(t, 'shared-vehicle-menu');
    await t.tap(find.byKey(const Key('shared-lorry_10w')).last);
    await t.pumpAndSettle();
    final lorry = testVehicles[1];
    final shared = calculateNetReturn(quantityQ: 50, price: 10000, minPrice: 9500, maxPrice: 10500, roadKm: 90,
        costs: defaults, transport: SharedTruck(lorry));
    expect(textOf(t, 'net-2'), rupeesSigned(shared.net));
    expect(textOf(t, 'own-2'), 'Hiring the whole vehicle: ${rupeesSigned(shared.ownVehicleNet!)}');
    expect(profiles.savedCosts.last['vehicle'], 'lorry_10w');
  });

  testWidgets('"Find a shared truck" opens Find prefilled with crop, quantity and mandi', (t) async {
    await pumpApp(t, auth: FakeAuth(userId: 'u1'), profiles: FakeProfiles({'u1': located}), prices: varieties(),
        compare: FakeCompare(candidates: planMandis()), now: now);
    await goCompare(t);
    await enterQty(t, '12.5');
    await tapKey(t, 'truck-2');
    expect(find.byKey(const Key('find-qty')), findsOneWidget);
    expect(t.widget<TextField>(find.byKey(const Key('find-qty'))).controller!.text, '12.5');
    expect(find.textContaining('Guntur'), findsWidgets);
    expect(find.textContaining('Red chilli'), findsWidgets);
  });

  testWidgets('distances not cached: Edge Function asked once; if it fails -> "approx." (straight line x 1.3)',
      (t) async {
    final cmp = FakeCompare(
      candidates: [cand(1, 'Near', 9000, null, straight: 20), cand(2, 'Far', 9500, null, straight: 40)],
      road: {1: const RoadDistance(mandiId: 1, km: 27.4, minutes: 41, provider: 'ors'),
          2: const RoadDistance(mandiId: 2, km: 52, minutes: 78, provider: 'estimate')},
    );
    await pumpApp(t, auth: FakeAuth(userId: 'u1'), profiles: FakeProfiles({'u1': located}), prices: varieties(),
        compare: cmp, now: now);
    await goCompare(t);
    await enterQty(t, '10');
    expect(cmp.roadCalls, [[1, 2]]);
    expect(textOf(t, 'dist-1'), 'Near Dt · 27.4 km');
    expect(textOf(t, 'dist-2'), 'Far Dt · 52.0 km (approx.)');
    // travel time at the tractor's average speed (30 km/h), not the car time from ORS
    expect(textOf(t, 'time-1'), 'about 55 min by tractor');
    expect(textOf(t, 'time-2'), 'about 1 h 44 min by tractor');
  });

  testWidgets('offline: cached results with banner; uncached distances shown as approx.', (t) async {
    final cmp = FakeCompare(candidates: [cand(1, 'Near', 9000, 30), cand(2, 'Unrouted', 9500, null, straight: 40)])
      ..roadFailWith = offline;
    final prices = varieties();
    final profiles = FakeProfiles({'u1': located});
    final c = await pumpApp(t, auth: FakeAuth(userId: 'u1'), profiles: profiles, prices: prices, compare: cmp, now: now);
    await goCompare(t);
    await enterQty(t, '10');
    expect(textOf(t, 'dist-2'), 'Unrouted Dt · 52.0 km (approx.)');
    expect(find.byKey(const Key('offline-banner')), findsNothing);

    // now everything is offline; pull to refresh -> saved copy
    cmp.failWith = offline;
    prices.failWith = offline;
    profiles.failWith = offline;
    await t.fling(find.byKey(const Key('compare-list')), const Offset(0, 400), 1000);
    await t.pumpAndSettle();
    expect(find.byKey(const Key('offline-banner')), findsOneWidget);
    expect(find.textContaining('(offline)'), findsOneWidget);
    expect(textOf(t, 'dist-1'), 'Near Dt · 30.0 km');
    expect(textOf(t, 'time-1'), 'about 1 h by tractor');
    expect(textOf(t, 'dist-2'), 'Unrouted Dt · 52.0 km (approx.)');
    expect(find.byKey(const Key('result-1')), findsOneWidget);
    expect(find.byKey(const Key('estimate-note')), findsOneWidget);
    expect(c.read(sessionProvider).offline, isTrue);
  });

  testWidgets('variety chips switch the compared variety and are remembered', (t) async {
    final profiles = FakeProfiles({'u1': located});
    final cmp = FakeCompare(candidates: [...planMandis(), cand(4, 'Whiteyard', 15500, 40, variety: 'White')]);
    await pumpApp(t, auth: FakeAuth(userId: 'u1'), profiles: profiles, prices: varieties(), compare: cmp, now: now);
    await goCompare(t);
    await enterQty(t, '10');
    expect(find.byKey(const Key('result-4')), findsNothing);
    await tapKey(t, 'variety-White');
    expect(find.byKey(const Key('result-4')), findsOneWidget);
    expect(find.byKey(const Key('result-1')), findsNothing);
    expect(profiles.savedVarieties.last['red_chilli'], 'White');
  });

  testWidgets('distance option: 200 km default, 500 / All AP+TS change the search, remembered per user', (t) async {
    final cmp = FakeCompare(candidates: [...planMandis(), cand(5, 'Kurnool', 11000, 520, straight: 400)]);
    final c = await pumpApp(t, auth: FakeAuth(userId: 'u1'), profiles: FakeProfiles({'u1': located}),
        prices: varieties(), compare: cmp, now: now);
    await goCompare(t);
    await enterQty(t, '10');
    expect(cmp.radiusCalls.last, 200);
    expect(find.byKey(const Key('result-5')), findsNothing);
    await tapKey(t, 'cmp-radius-500');
    expect(cmp.radiusCalls.last, 500);
    expect(find.byKey(const Key('result-5')), findsOneWidget);
    expect(c.read(sharedPrefsProvider).getInt('compare_radius:u1'), 500);
    await tapKey(t, 'cmp-radius-all');
    expect(cmp.radiusCalls.last, 2000);
    expect(c.read(sharedPrefsProvider).getInt('compare_radius:u1'), -1);
    expect(c.read(compareRadiusProvider), isNull);
  });

  testWidgets('remembered distance is used on the next start', (t) async {
    final cmp = FakeCompare(candidates: planMandis());
    await pumpApp(t, auth: FakeAuth(userId: 'u1'), profiles: FakeProfiles({'u1': located}),
        prices: varieties(), compare: cmp, now: now, prefs: {'language': 'en', 'compare_radius:u1': 300});
    await goCompare(t);
    await enterQty(t, '10');
    expect(cmp.radiusCalls.last, 300);
  });

  testWidgets('nothing within 200 km (red chilli from Vizianagaram): says so, one tap compares farther', (t) async {
    final cmp = FakeCompare(candidates: [cand(9, 'Guntur', 21000, 420, straight: 330)]);
    await pumpApp(t, auth: FakeAuth(userId: 'u1'), profiles: FakeProfiles({'u1': located}),
        prices: varieties(), compare: cmp, now: now);
    await goCompare(t);
    await enterQty(t, '10');
    expect(find.byKey(const Key('compare-empty')), findsOneWidget);
    expect(find.text('No Red chilli prices within 200 km in the last 14 days.'), findsOneWidget);
    expect(find.text('Compare farther mandis?'), findsOneWidget);
    await tapKey(t, 'compare-widen'); // -> 300 km: still nothing
    expect(cmp.radiusCalls.last, 300);
    expect(find.text('No Red chilli prices within 300 km in the last 14 days.'), findsOneWidget);
    expect(find.text('Show 500 km'), findsOneWidget);
    await tapKey(t, 'compare-widen'); // -> 500 km: Guntur
    expect(find.byKey(const Key('result-9')), findsOneWidget);
    expect(find.byKey(const Key('compare-empty')), findsNothing);
  });

  testWidgets('All AP+TS and still nothing: says so, no widen button', (t) async {
    await pumpApp(t, auth: FakeAuth(userId: 'u1'), profiles: FakeProfiles({'u1': located}),
        prices: varieties(), compare: FakeCompare(candidates: const []), now: now,
        prefs: {'language': 'en', 'compare_radius:u1': -1});
    await goCompare(t);
    await enterQty(t, '10');
    expect(find.text('No Red chilli prices anywhere in AP or Telangana in the last 14 days.'), findsOneWidget);
    expect(find.byKey(const Key('compare-widen')), findsNothing);
  });

  testWidgets('no variety nearby: same message with the widen button (te)', (t) async {
    await pumpApp(t, auth: FakeAuth(userId: 'u1'), profiles: FakeProfiles({'u1': completeProfile.copyWith(lat: 18.1, lng: 83.4, language: 'te')}),
        prices: FakePrices(), compare: FakeCompare(candidates: const []), now: now, prefs: {'language': 'te'});
    await goCompare(t);
    expect(find.byKey(const Key('compare-no-variety')), findsOneWidget);
    expect(find.textContaining('200 కి.మీ. లోపు'), findsOneWidget);
    expect(find.text('ఇంకా దూరంలోని మండీలతో పోల్చాలా?'), findsOneWidget);
    expect(find.byKey(const Key('compare-widen')), findsOneWidget);
  });

  testWidgets('no location: asks for it instead of comparing', (t) async {
    await pumpApp(t, auth: FakeAuth(userId: 'u1'), profiles: FakeProfiles({'u1': completeProfile}),
        prices: varieties(), compare: FakeCompare(candidates: planMandis()), now: now);
    await goCompare(t);
    expect(find.byKey(const Key('compare-need-location')), findsOneWidget);
    expect(find.byKey(const Key('estimate-note')), findsOneWidget);
  });

  group('360dp layout', () {
    setUpAll(() async => loadAppFonts());
    for (final lang in ['en', 'te']) {
      testWidgets('Compare fits at 360dp, nav on one line ($lang)', (t) async {
        await pumpApp(t, auth: FakeAuth(userId: 'u1'), profiles: FakeProfiles({'u1': located.copyWith(language: lang)}),
            prices: varieties(),
            compare: FakeCompare(candidates: [
              ...planMandis(), cand(4, 'Vijayawada Rythu Bazar (F&V)', 9900, 280, daysOld: 6, straight: 200),
            ]),
            now: now, prefs: {'language': lang});
        await t.binding.setSurfaceSize(const Size(360, 740));
        await goCompare(t);
        await enterQty(t, '1250.5');
        expect(t.takeException(), isNull, reason: 'results');
        await scrollTo(t, 'bd-toggle-4');
        await tapKey(t, 'bd-toggle-4');
        expect(t.takeException(), isNull, reason: 'breakdown');
        await t.scrollUntilVisible(find.byKey(const Key('transport-menu')), -250, scrollable: compareList());
        await tapKey(t, 'transport-menu');
        await t.tap(find.byKey(const Key('transport-shared')));
        await t.pumpAndSettle();
        await scrollTo(t, 'own-4');
        expect(t.takeException(), isNull, reason: 'shared');
        for (final e in find.descendant(of: find.byType(NavigationBar), matching: find.byType(Text)).evaluate()) {
          final p = e.findRenderObject()! as RenderParagraph;
          expect(p.getMaxIntrinsicWidth(double.infinity), lessThanOrEqualTo(p.size.width + 0.5),
              reason: (e.widget as Text).data);
        }
        await tapKey(t, 'quote-btn-4');
        expect(find.byKey(const Key('quote-load')), findsOneWidget);
        expect(t.takeException(), isNull, reason: 'quote dialog');
        await t.enterText(find.byKey(const Key('quote-price')), '45000');
        await t.enterText(find.byKey(const Key('quote-load')), '1600');
        await tapKey(t, 'quote-save');
        expect(find.byKey(const Key('quote-tag-4')), findsOneWidget);
        expect(t.takeException(), isNull, reason: 'quote tag');
        await t.scrollUntilVisible(find.byKey(const Key('shared-load-field')), -250, scrollable: compareList());
        expect(find.byKey(const Key('shared-note')), findsOneWidget);
        expect(t.takeException(), isNull, reason: 'shared load + note');
        await t.scrollUntilVisible(find.byKey(const Key('edit-costs')), -250, scrollable: compareList());
        await tapKey(t, 'edit-costs');
        expect(t.takeException(), isNull, reason: 'edit costs sheet');
      });
    }
  });
}

