import 'dart:io' show SocketException;

import 'package:flutter/rendering.dart' show RenderParagraph;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mandimitra/core/locale.dart';
import 'package:mandimitra/core/router.dart';
import 'package:mandimitra/core/theme.dart';
import 'package:mandimitra/features/auth/session.dart';
import 'package:mandimitra/features/prices/price_models.dart';
import 'package:mandimitra/features/prices/price_providers.dart';
import 'package:mandimitra/features/sales/check_offer_screen.dart';
import 'package:mandimitra/features/sales/fair_price.dart';
import 'package:mandimitra/features/sales/sale.dart';
import 'package:mandimitra/features/sales/sales_local.dart';
import 'package:mandimitra/features/sales/sales_store.dart';
import 'package:mandimitra/features/sales/sales_widgets.dart';
import 'package:material_ui/material_ui.dart';

import 'helpers.dart';

const offline = SocketException('Failed host lookup');
final now = DateTime(2026, 12, 6, 10);
final located = completeProfile.copyWith(lat: 16.30, lng: 80.44, cropVarieties: {'red_chilli': 'Red'});

/// Guntur, red chilli "Red": modal 27,000, min 18,000, max 28,500.
FakePrices guntur({int daysAgo = 0, double modal = 27000}) => FakePrices(
      rows: [
        priceRow(mandiId: 7, mandi: 'Guntur', date: DateTime(2026, 12, 6 - daysAgo), modal: modal, min: 18000, max: 28500, km: 5),
        priceRow(mandiId: 8, mandi: 'Tenali', date: DateTime(2026, 12, 5), modal: 26000, km: 30),
        priceRow(mandiId: 9, mandi: 'Ponnur', date: DateTime(2026, 12, 5), modal: 26400, km: 35),
      ],
      varieties: {'red_chilli': const [VarietyCount('Red', 40)]},
    );

Sale row(String id,
    {DateTime? date, SaleStage stage = SaleStage.sold, double q = 10, double price = 10000, double paid = 0,
    DateTime? due, String crop = 'red_chilli', String? trader, DateTime? updated}) {
  final d = date ?? DateTime(2026, 12, 1);
  final net = stage == SaleStage.sold ? q * price : null;
  return Sale(
    id: id, userId: 'u1', createdAt: d, updatedAt: updated ?? d, saleDate: d, crop: crop, variety: 'Red',
    quantityQ: q, offerPrice: price, finalPrice: stage == SaleStage.sold ? price : null, netReceived: net,
    stage: stage, paymentStatus: paymentStatusFor(paid, net), amountPaid: paid, dueDate: due,
    traderName: trader, mandiId: 7, mandiName: 'Guntur', synced: true,
  );
}

FakeSales seeded(List<Sale> rows) => FakeSales()..rows.addAll({for (final r in rows) r.id: r});

Future<ProviderContainer> start(WidgetTester t,
    {FakePrices? prices, FakeSales? sales, FakeSharer? sharer, String lang = 'en'}) =>
    pumpApp(t,
        auth: FakeAuth(userId: 'u1'),
        profiles: FakeProfiles({'u1': located.copyWith(language: lang)}),
        prices: prices ?? guntur(),
        sales: sales,
        sharer: sharer,
        now: now,
        prefs: {'language': lang});

Future<void> go(WidgetTester t, ProviderContainer c, String path) async {
  c.read(routerProvider).go(path);
  await t.pumpAndSettle();
}

Future<void> openCheck(WidgetTester t, ProviderContainer c) async {
  c.read(routerProvider).push(Routes.checkOffer);
  await t.pumpAndSettle();
}

Future<void> tapKey(WidgetTester t, String key) async {
  await t.ensureVisible(find.byKey(Key(key)));
  await t.pumpAndSettle();
  await t.tap(find.byKey(Key(key)));
  await t.pumpAndSettle();
}

Future<void> enter(WidgetTester t, String key, String text) async {
  await t.ensureVisible(find.byKey(Key(key)));
  await t.enterText(find.byKey(Key(key)), text);
  await t.pumpAndSettle();
}

/// Tap inside the (lazy) sale form list: scrolls [dy] per step until built and visible.
Future<void> formTap(WidgetTester t, String key, {double dy = 300}) async {
  await t.scrollUntilVisible(find.byKey(Key(key)), dy,
      scrollable: find.descendant(of: find.byKey(const Key('sale-form')), matching: find.byType(Scrollable)).first);
  await t.pumpAndSettle();
  await t.tap(find.byKey(Key(key)));
  await t.pumpAndSettle();
}

String textOf(WidgetTester t, String key) => t.widget<Text>(find.byKey(Key(key))).data!;
String payStatus(WidgetTester t) => t.widget<StatusChip>(find.byKey(const Key('sale-pay-status'))).text;

void main() {
  group('check an offer', () {
    testWidgets('four offers -> four verdicts, colours, difference + total, checklist', (t) async {
      final c = await start(t);
      await openCheck(t, c);
      expect(find.textContaining('Guntur'), findsWidgets, reason: 'nearest mandi with data is the default');
      await enter(t, 'offer-qty', '30');

      final expected = {
        '27500': (Verdict.fairOrBetter, 'Fair or better'),
        '26500': (Verdict.slightlyBelow, 'Slightly below'),
        '20000': (Verdict.belowTypical, 'Below typical'),
        '15000': (Verdict.veryLow, 'Very low: below the lowest price recorded'),
      };
      for (final e in expected.entries) {
        await enter(t, 'offer-price', e.key);
        final card = find.byKey(Key('verdict-${e.value.$1.name}'));
        expect(card, findsOneWidget, reason: e.key);
        expect(textOf(t, 'verdict-title'), e.value.$2);
        final deco = t.widget<Container>(card).decoration! as BoxDecoration;
        expect(deco.color, verdictColors(e.value.$1).$1);
        expect(find.byKey(const Key('verdict-checklist')), findsOneWidget);
        expect(textOf(t, 'verdict-checklist'),
            'Before deciding, check grade, moisture, weighing, deductions and payment terms.');
      }
      await enter(t, 'offer-price', '26300');
      expect(textOf(t, 'verdict-diff'), '₹700 less per quintal = ₹21,000 less for 30 q');
      expect(textOf(t, 'verdict-ref'), 'Usual (modal) price: ₹27,000');
      expect(textOf(t, 'verdict-range'), 'Lowest – highest: ₹18,000 – ₹28,500');
      expect(textOf(t, 'verdict-nearby'), contains('₹26,200 (2 mandis)'));
      expect(find.byKey(const Key('verdict-stale')), findsNothing);
      // never advice wording
      expect(find.textContaining(RegExp('accept|reject', caseSensitive: false)), findsNothing);
    });

    testWidgets('reference > 3 days old: date + "may have changed"; grade mismatch warning', (t) async {
      final c = await start(t, prices: guntur(daysAgo: 5));
      await openCheck(t, c);
      await enter(t, 'offer-grade', 'Medium');
      await enter(t, 'offer-price', '27000');
      expect(find.byKey(const Key('verdict-fairOrBetter')), findsOneWidget);
      expect(find.byKey(const Key('verdict-stale')), findsOneWidget);
      expect(find.textContaining('01-12-2026: prices may have changed'), findsOneWidget);
      expect(find.byKey(const Key('verdict-grade')), findsOneWidget);
    });

    testWidgets('no price within 14 days: no verdict, nearby context only', (t) async {
      final p = guntur(daysAgo: 20);
      final c = await start(t, prices: p);
      c.read(routerProvider).push(Routes.checkOffer,
          extra: const CheckOfferArgs(mandi: PickedMandi(7, 'Guntur')));
      await t.pumpAndSettle();
      await enter(t, 'offer-price', '20000');
      expect(find.byKey(const Key('verdict-none')), findsOneWidget);
      expect(textOf(t, 'verdict-title'), 'No recent price for this variety here');
      expect(find.byKey(const Key('verdict-diff')), findsNothing);
      expect(find.byKey(const Key('verdict-nearby')), findsOneWidget);
    });

    testWidgets('works offline with cached prices, marked offline', (t) async {
      final p = guntur();
      final c = await start(t, prices: p);
      await openCheck(t, c); // caches prices
      c.read(routerProvider).pop();
      await t.pumpAndSettle();
      p.failWith = offline;
      c.invalidate(mandiLatestProvider);
      c.invalidate(nearbyPricesProvider);
      c.invalidate(varietiesProvider);
      await openCheck(t, c);
      await enter(t, 'offer-price', '26500');
      expect(find.byKey(const Key('verdict-slightlyBelow')), findsOneWidget);
      expect(find.byKey(const Key('verdict-offline')), findsOneWidget);
    });

    testWidgets('"Record this offer / sale" opens the form prefilled and saves to My Sales', (t) async {
      final sales = FakeSales();
      final c = await start(t, sales: sales);
      await openCheck(t, c);
      await enter(t, 'offer-qty', '30');
      await enter(t, 'offer-price', '26500');
      await tapKey(t, 'record-offer');

      expect(find.byKey(const Key('sale-form')), findsOneWidget);
      expect(t.widget<TextField>(find.byKey(const Key('sale-qty'))).controller!.text, '30');
      expect(t.widget<TextField>(find.byKey(const Key('sale-offer'))).controller!.text, '26500');
      expect(find.text('Mandi: Guntur'), findsOneWidget);
      expect(textOf(t, 'sale-reference'), 'Mandi price when checked: ₹27,000 (06-12-2026)');

      await tapKey(t, 'save-sale');
      expect(find.byKey(const Key('sales-list')), findsOneWidget, reason: 'lands on My Sales');
      final saved = sales.rows.values.single;
      expect(saved.offerPrice, 26500);
      expect(saved.quantityQ, 30);
      expect(saved.mandiId, 7);
      expect(saved.referenceModal, 27000);
      expect(saved.stage, SaleStage.offer);
    });
  });

  group('my sales', () {
    testWidgets('season summary with pending dues; overdue highlighted; filters by status and crop', (t) async {
      final sales = seeded([
        row('paid', paid: 100000), // 10 q x 10,000, paid
        row('part', paid: 40000, due: DateTime(2026, 12, 3)), // overdue, 60,000 due
        row('pend', q: 5, crop: 'cotton'), // 50,000 due
        row('offer', stage: SaleStage.offer),
        row('old', date: DateTime(2026, 9, 1)), // Kharif
      ]);
      final c = await start(t, sales: sales);
      await go(t, c, Routes.sales);

      expect(textOf(t, 'season-title'), 'Rabi 2026-27');
      expect(textOf(t, 'season-qty'), '25 q');
      expect(textOf(t, 'season-received'), '₹1,40,000');
      expect(textOf(t, 'season-pending'), '₹1,10,000');
      expect(find.byKey(const Key('season-overdue')), findsOneWidget);
      expect(find.byKey(const Key('overdue-part')), findsOneWidget);
      final card = t.widget<Card>(find.byKey(const Key('sale-part')));
      expect((card.shape! as RoundedRectangleBorder).side.color, const Color(0xFFB71C1C));

      await tapKey(t, 'sales-filter-pending');
      expect(find.byKey(const Key('sale-pend')), findsOneWidget);
      expect(find.byKey(const Key('sale-paid')), findsNothing);
      expect(find.byKey(const Key('sale-part')), findsNothing);
      await tapKey(t, 'sales-filter-paid');
      expect(find.byKey(const Key('sale-paid')), findsOneWidget);
      expect(find.byKey(const Key('sale-pend')), findsNothing);
      await tapKey(t, 'sales-filter-overdue');
      expect(find.byKey(const Key('sale-part')), findsOneWidget);
      expect(find.byKey(const Key('sale-paid')), findsNothing);

      await tapKey(t, 'sales-filter-all');
      await tapKey(t, 'sales-crop-cotton');
      expect(find.byKey(const Key('sale-pend')), findsOneWidget);
      expect(find.byKey(const Key('sale-paid')), findsNothing);
    });

    testWidgets('part payment then paid, saved to the server row', (t) async {
      final sales = seeded([row('s1', q: 30, price: 9300)]);
      final c = await start(t, sales: sales);
      await go(t, c, Routes.sales);
      await tapKey(t, 'sale-s1');

      expect(payStatus(t), 'Pending');
      await tapKey(t, 'part-payment');
      await t.enterText(find.byKey(const Key('part-amount')), '100000');
      await tapKey(t, 'part-ok');
      expect(payStatus(t), 'Partial');
      await tapKey(t, 'save-sale');
      expect(sales.rows['s1']!.paymentStatus, PaymentStatus.partial);
      expect(sales.rows['s1']!.amountPaid, 100000);

      await tapKey(t, 'sale-s1');
      await tapKey(t, 'mark-paid');
      expect(payStatus(t), 'Paid');
      await tapKey(t, 'save-sale');
      expect(sales.rows['s1']!.paymentStatus, PaymentStatus.paid);
      expect(sales.rows['s1']!.amountPaid, 279000);
    });

    testWidgets('deductions give a running net', (t) async {
      final sales = seeded([row('s1', q: 30, price: 9300)]);
      final c = await start(t, sales: sales);
      await go(t, c, Routes.sales);
      await tapKey(t, 'sale-s1');
      await tapKey(t, 'ded-add');
      await enter(t, 'ded-amount-0', '2790');
      await tapKey(t, 'ded-add');
      await enter(t, 'ded-amount-1', '450');
      expect(find.textContaining('Net: ₹2,75,760'), findsOneWidget);
      await tapKey(t, 'save-sale');
      expect(sales.rows['s1']!.netReceived, 275760);
      expect(sales.rows['s1']!.deductions.map((d) => d.label), ['commission', 'hamali']);
    });

    testWidgets('delete asks first', (t) async {
      final sales = seeded([row('s1')]);
      final c = await start(t, sales: sales);
      await go(t, c, Routes.sales);
      await tapKey(t, 'sale-s1');
      await tapKey(t, 'delete-sale');
      expect(find.text('Delete this record?'), findsOneWidget);
      await tapKey(t, 'confirm-delete');
      expect(find.byKey(const Key('sale-s1')), findsNothing);
      expect(sales.rows, isEmpty);
    });

    testWidgets('share: plain text, trader name only when ticked', (t) async {
      final sharer = FakeSharer();
      final sales = seeded([row('s1', q: 30, price: 9300, trader: 'Ramesh Traders', paid: 100000)]);
      final c = await start(t, sales: sales, sharer: sharer);
      await go(t, c, Routes.sales);
      await tapKey(t, 'sale-s1');

      await tapKey(t, 'share-sale');
      await tapKey(t, 'share-go');
      expect(sharer.shared.single, allOf(contains('Red chilli'), contains('30 q'), contains('₹9,300/q'),
          contains('₹2,79,000'), contains('Partial'), contains('01-12-2026'), isNot(contains('Ramesh'))));

      await tapKey(t, 'share-sale');
      await tapKey(t, 'share-trader');
      await tapKey(t, 'share-go');
      expect(sharer.shared.last, contains('Trader name: Ramesh Traders'));
    });
  });

  group('offline-first sync', () {
    Sale draft(String id) => Sale(id: id, userId: 'u1', createdAt: now, updatedAt: now, saleDate: DateTime(2026, 12, 6),
        crop: 'red_chilli', quantityQ: 12, offerPrice: 26000, mandiId: 7, mandiName: 'Guntur');

    testWidgets('create offline -> "not synced" -> online -> synced once, same uuid', (t) async {
      final sales = FakeSales()..failWith = offline;
      final c = await start(t, sales: sales);
      await go(t, c, Routes.sales);
      final id = newUuid();
      await c.read(salesProvider.notifier).save(draft(id));
      await t.pumpAndSettle();

      expect(find.byKey(Key('not-synced-$id')), findsOneWidget);
      expect(find.byKey(const Key('unsynced-banner')), findsOneWidget);
      expect(sales.rows, isEmpty);
      expect(c.read(sessionProvider).offline, isTrue);

      sales.failWith = null;
      await c.read(sessionProvider.notifier).checkConnection(); // connection back
      await t.pumpAndSettle();
      expect(sales.rows.keys, [id]);
      expect(find.byKey(Key('not-synced-$id')), findsNothing);
      expect(c.read(salesProvider).sales.single.synced, isTrue);
      final ups = sales.upserts;

      await c.read(salesProvider.notifier).sync();
      await t.pumpAndSettle();
      expect(sales.rows.length, 1, reason: 'no duplicate');
      expect(sales.upserts, ups, reason: 'synced rows are not sent again');
      expect(c.read(salesProvider).sales.length, 1);
    });

    testWidgets('offline edit newer than the server copy wins; older one loses', (t) async {
      final sales = seeded([row('a', updated: DateTime(2026, 12, 6, 9)), row('b', updated: DateTime(2026, 12, 6, 9))]);
      final c = await start(t, sales: sales);
      await go(t, c, Routes.sales);
      expect(c.read(salesProvider).sales.length, 2);

      sales.failWith = offline;
      final store = c.read(salesProvider.notifier);
      // phone edits at 10:00 (clock), both offline
      await store.save(Sale.fromJson({...row('a').toLocal(), 'notes': 'phone edit'}));
      await store.save(Sale.fromJson({...row('b').toLocal(), 'notes': 'phone edit'}));
      await t.pumpAndSettle();
      // meanwhile another device: 'a' edited at 09:30 (older), 'b' at 10:30 (newer)
      sales.rows['a'] = Sale.fromJson({...sales.rows['a']!.toLocal(), 'notes': 'web 9:30',
          'updated_at': DateTime(2026, 12, 6, 9, 30).toIso8601String()});
      sales.rows['b'] = Sale.fromJson({...sales.rows['b']!.toLocal(), 'notes': 'web 10:30',
          'updated_at': DateTime(2026, 12, 6, 10, 30).toIso8601String()});

      sales.failWith = null;
      await c.read(sessionProvider.notifier).checkConnection();
      await t.pumpAndSettle();
      expect(sales.rows['a']!.notes, 'phone edit');
      expect(sales.rows['b']!.notes, 'web 10:30');
      final local = c.read(salesProvider);
      expect(local.byId('a')!.notes, 'phone edit');
      expect(local.byId('b')!.notes, 'web 10:30');
      expect(local.unsynced, 0);
      expect(sales.rows.length, 2);
    });

    testWidgets('saved sales survive an app restart offline', (t) async {
      final sales = FakeSales()..failWith = offline;
      final c = await start(t, sales: sales);
      await c.read(salesProvider.notifier).save(draft('11111111-1111-4111-8111-111111111111'));
      await t.pumpAndSettle();
      c.invalidate(salesProvider);
      expect(c.read(salesProvider).sales.single.id, '11111111-1111-4111-8111-111111111111');
      expect(c.read(salesProvider).sales.single.synced, isFalse);
    });
  });

  group('net changes after payment', () {
    // 30 q x 9,300 = 2,79,000; a 2,790 commission makes it 2,76,210
    Future<void> openAndDeduct(WidgetTester t, FakeSales sales) async {
      final c = await start(t, sales: sales);
      await go(t, c, Routes.sales);
      await tapKey(t, 'sale-s1');
      await tapKey(t, 'ded-add');
      await enter(t, 'ded-amount-0', '2790');
    }

    testWidgets('Paid sale: asks to update the amount; Yes keeps it Paid at the new net', (t) async {
      final sales = seeded([row('s1', q: 30, price: 9300, paid: 279000)]);
      await openAndDeduct(t, sales);
      expect(find.byKey(const Key('net-changed')), findsOneWidget);
      expect(find.text('Net changed to ₹2,76,210. Update amount received to match?'), findsOneWidget);
      expect(find.byKey(const Key('sale-pay-status')), findsNothing, reason: 'no stale "Paid · still to get ₹0"');
      await tapKey(t, 'net-changed-yes');
      expect(find.byKey(const Key('net-changed')), findsNothing);
      expect(payStatus(t), 'Paid');
      expect(textOf(t, 'sale-balance'), 'Still to get: ₹0');
      expect(t.widget<TextField>(find.byKey(const Key('sale-paid'))).controller!.text, '276210');
      await formTap(t, 'save-sale');
      expect(sales.rows['s1']!.paymentStatus, PaymentStatus.paid);
      expect(sales.rows['s1']!.amountPaid, 276210);
      expect(sales.rows['s1']!.netReceived, 276210);
    });

    testWidgets('Paid sale: No leaves the amount, which is now more than the net (error, no status)', (t) async {
      final sales = seeded([row('s1', q: 30, price: 9300, paid: 279000)]);
      await openAndDeduct(t, sales);
      await tapKey(t, 'net-changed-no');
      expect(find.text('More than the net amount'), findsOneWidget);
      expect(find.byKey(const Key('sale-pay-status')), findsNothing);
      await formTap(t, 'save-sale');
      expect(sales.rows['s1']!.amountPaid, 279000, reason: 'not saved while invalid');
    });

    testWidgets('Paid sale: Save without answering asks in a dialog', (t) async {
      final sales = seeded([row('s1', q: 30, price: 9300, paid: 279000)]);
      await openAndDeduct(t, sales);
      await formTap(t, 'save-sale');
      expect(find.byKey(const Key('net-dialog-yes')), findsOneWidget);
      await tapKey(t, 'net-dialog-yes');
      expect(sales.rows['s1']!.amountPaid, 276210);
      expect(sales.rows['s1']!.paymentStatus, PaymentStatus.paid);
    });

    testWidgets('Paid sale where the net goes up: Yes = paid at the new net, No = Partial', (t) async {
      final sales = seeded([row('s1', q: 30, price: 9300, paid: 279000)]);
      final c = await start(t, sales: sales);
      await go(t, c, Routes.sales);
      await tapKey(t, 'sale-s1');
      await enter(t, 'sale-final', '9400');
      expect(find.text('Net changed to ₹2,82,000. Update amount received to match?'), findsOneWidget);
      await tapKey(t, 'net-changed-no');
      expect(payStatus(t), 'Partial');
      expect(textOf(t, 'sale-balance'), 'Still to get: ₹3,000');
    });

    testWidgets('Partial sale: no question, "still to get" is recomputed', (t) async {
      final sales = seeded([row('s1', q: 30, price: 9300, paid: 100000)]);
      await openAndDeduct(t, sales);
      expect(find.byKey(const Key('net-changed')), findsNothing);
      expect(payStatus(t), 'Partial');
      expect(textOf(t, 'sale-balance'), 'Still to get: ₹1,76,210');
    });
  });

  group('fonts in dropdowns and menus', () {
    void expectNoto(WidgetTester t, String text) {
      final found = find.text(text, findRichText: true).evaluate().toList();
      expect(found, isNotEmpty, reason: text);
      for (final e in found) {
        final rp = e.findRenderObject()! as RenderParagraph;
        expect(rp.text.style?.fontFamily, kFontFamily, reason: '"$text" uses the system font');
        expect(rp.text.style?.fontFamilyFallback, contains('NotoSansTelugu'));
      }
    }

    testWidgets('sale form dropdowns (button + open list) use Noto', (t) async {
      final sales = seeded([row('s1', q: 30, price: 9300)]);
      final c = await start(t, sales: sales);
      await go(t, c, Routes.sales);
      await tapKey(t, 'sale-s1');
      await tapKey(t, 'ded-add');
      expectNoto(t, 'Commission');
      await tapKey(t, 'ded-label-0');
      expectNoto(t, 'Hamali (loading)');
      expectNoto(t, 'Weighing');
      await t.tap(find.text('Hamali (loading)').last);
      await t.pumpAndSettle();
      expectNoto(t, 'Hamali (loading)');
      await formTap(t, 'sale-crop', dy: -300);
      expectNoto(t, 'Groundnut');
    });

    testWidgets('theme gives menus and dropdown menus Noto', (t) async {
      final th = buildTheme();
      for (final s in [th.popupMenuTheme.textStyle, th.popupMenuTheme.labelTextStyle!.resolve({}),
          th.dropdownMenuTheme.textStyle]) {
        expect(s!.fontFamily, kFontFamily);
        expect(s.fontFamilyFallback, contains('NotoSansTelugu'));
      }
    });
  });

  group('sign-out', () {
    Sale draft(String id) => Sale(id: id, userId: 'u1', createdAt: now, updatedAt: now, saleDate: DateTime(2026, 12, 6),
        crop: 'red_chilli', quantityQ: 12, offerPrice: 26000, traderName: 'Private trader');

    Future<void> tapSignOut(WidgetTester t, ProviderContainer c) async {
      c.read(routerProvider).push(Routes.settings);
      await t.pumpAndSettle();
      await tapKey(t, 'sign-out');
    }

    testWidgets('all synced: local copy deleted, reloaded at next login', (t) async {
      final auth = FakeAuth(userId: 'u1');
      final sales = seeded([row('a', trader: 'X'), row('b')]);
      final c = await pumpApp(t, auth: auth, profiles: FakeProfiles({'u1': located}), prices: guntur(),
          sales: sales, now: now);
      await go(t, c, Routes.sales);
      final sp = c.read(sharedPrefsProvider);
      expect(sp.getString(salesKey('u1')), isNotNull);

      await tapSignOut(t, c);
      expect(find.byKey(const Key('signout-unsynced')), findsNothing);
      expect(c.read(sessionProvider).status, SessionStatus.signedOut);
      expect(sp.getString(salesKey('u1')), isNull);
      expect(c.read(salesProvider).sales, isEmpty);

      await auth.signInWithGoogle();
      await t.pumpAndSettle();
      await go(t, c, Routes.sales);
      expect(c.read(salesProvider).sales.map((s) => s.id).toSet(), {'a', 'b'});
    });

    testWidgets('unsynced and offline: warns; Cancel keeps them; Sign out anyway deletes them', (t) async {
      final sales = FakeSales()..failWith = offline;
      final c = await start(t, sales: sales);
      await c.read(salesProvider.notifier).save(draft('11111111-1111-4111-8111-111111111111'));
      await t.pumpAndSettle();
      final sp = c.read(sharedPrefsProvider);

      await tapSignOut(t, c);
      expect(find.byKey(const Key('signout-unsynced')), findsOneWidget);
      expect(find.text("1 sale isn't saved online yet. Connect to the internet first, or sign out anyway (they'll be deleted)."),
          findsOneWidget);
      await tapKey(t, 'signout-cancel');
      expect(c.read(sessionProvider).status, SessionStatus.ready);
      expect(pendingSalesChanges(sp, 'u1'), 1);

      await tapKey(t, 'sign-out');
      await tapKey(t, 'signout-anyway');
      expect(c.read(sessionProvider).status, SessionStatus.signedOut);
      expect(sp.getString(salesKey('u1')), isNull);
      expect(pendingSalesChanges(sp, 'u1'), 0);
    });

    testWidgets('unsynced but back online: uploads first, no warning', (t) async {
      final sales = FakeSales()..failWith = offline;
      final c = await start(t, sales: sales);
      await c.read(salesProvider.notifier).save(draft('22222222-2222-4222-8222-222222222222'));
      await t.pumpAndSettle();
      sales.failWith = null;

      await tapSignOut(t, c);
      expect(find.byKey(const Key('signout-unsynced')), findsNothing);
      expect(sales.rows.keys, ['22222222-2222-4222-8222-222222222222']);
      expect(c.read(sessionProvider).status, SessionStatus.signedOut);
    });

    testWidgets('warning text in Telugu', (t) async {
      final sales = FakeSales()..failWith = offline;
      final c = await start(t, sales: sales, lang: 'te');
      await c.read(salesProvider.notifier).save(draft('33333333-3333-4333-8333-333333333333'));
      await t.pumpAndSettle();
      await tapSignOut(t, c);
      expect(find.textContaining('ఆన్‌లైన్‌లో సేవ్ కాలేదు'), findsOneWidget);
      expect(find.text('అయినా సైన్ అవుట్'), findsOneWidget);
    });
  });

  group('360dp', () {
    setUpAll(loadAppFonts);
    for (final lang in ['en', 'te']) {
      testWidgets('check offer + verdict, my sales, sale form fit at 360dp ($lang)', (t) async {
        final sales = seeded([
          row('part', paid: 40000, due: DateTime(2026, 12, 3), trader: 'X'),
          row('offer', stage: SaleStage.offer),
          row('pend', crop: 'cotton'),
        ]);
        final c = await start(t, sales: sales, prices: guntur(daysAgo: 5), lang: lang);
        await t.binding.setSurfaceSize(const Size(360, 740));
        await t.pumpAndSettle();

        await go(t, c, Routes.home);
        await t.scrollUntilVisible(find.byKey(const Key('home-check-offer-button')), 200, scrollable: find.byType(Scrollable).first);
        expect(t.takeException(), isNull);

        await openCheck(t, c);
        await enter(t, 'offer-qty', '30');
        await enter(t, 'offer-grade', 'Medium');
        await enter(t, 'offer-price', '15000');
        await t.scrollUntilVisible(find.byKey(const Key('record-offer')), 200, scrollable: find.byType(Scrollable).first);
        expect(find.byKey(const Key('verdict-veryLow')), findsOneWidget);
        expect(t.takeException(), isNull, reason: 'check offer ($lang)');
        c.read(routerProvider).pop();
        await t.pumpAndSettle();

        await go(t, c, Routes.sales);
        expect(t.takeException(), isNull, reason: 'my sales ($lang)');
        await tapKey(t, 'sale-part');
        await t.scrollUntilVisible(find.byKey(const Key('save-sale')), 200, scrollable: find.byType(Scrollable).first);
        expect(t.takeException(), isNull, reason: 'sale form ($lang)');
      });
    }
  });
}
