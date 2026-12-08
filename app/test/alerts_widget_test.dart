import 'dart:io';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mandimitra/core/router.dart';
import 'package:mandimitra/features/alerts/alert_models.dart';
import 'package:mandimitra/features/alerts/alerts_screen.dart';
import 'package:mandimitra/features/alerts/alerts_store.dart';
import 'package:mandimitra/features/alerts/push_service.dart';
import 'package:mandimitra/features/alerts/rule_form_screen.dart';
import 'package:mandimitra/features/auth/session.dart';
import 'package:mandimitra/features/pooling/trip_detail_screen.dart';
import 'package:mandimitra/features/prices/mandi_detail_screen.dart';
import 'package:mandimitra/features/profile/profile.dart';
import 'package:mandimitra/features/sales/sale.dart';
import 'package:mandimitra/features/sales/sale_form_screen.dart';
import 'package:material_ui/material_ui.dart';

import 'helpers.dart';

const offline = SocketException('Failed host lookup');
final now = DateTime(2026, 12, 7, 20, 30);
final located = completeProfile.copyWith(lat: 16.3, lng: 80.44);

AlertRule rule(String id, {double t = 27000, String user = 'u1', bool synced = true}) => AlertRule(
      id: id, userId: user, type: RuleType.above, crop: 'red_chilli', mandiId: 7, mandiName: 'Guntur', threshold: t,
      createdAt: DateTime(2026, 12, 1).add(Duration(minutes: t.toInt() % 1000)), updatedAt: DateTime(2026, 12, 1),
      synced: synced);

AppNotification notif(int id, String type, Map<String, dynamic> data, {DateTime? at, bool read = false}) =>
    AppNotification(id: id, type: type, data: data, createdAt: at ?? now, readAt: read ? now : null);

final priceData = {
  'mandi_id': 7, 'mandi_name': 'Guntur', 'crop': 'red_chilli', 'variety': 'Teja', 'price': 27500,
  'threshold': 27000, 'rule_type': 'price_above',
};
final tripData = {
  'trip_id': 3, 'mandi_name': 'Guntur', 'requester_name': 'Sita', 'owner_name': 'Ravi', 'quantity_q': 10,
  'travel_date': '2026-12-09',
};

Future<ProviderContainer> start(WidgetTester t,
    {FakeAlerts? alerts, FakePush? push, Profile? profile, String lang = 'en', FakeSales? sales}) {
  final p = (profile ?? located).copyWith(language: lang);
  return pumpApp(t,
      auth: FakeAuth(userId: 'u1'),
      profiles: FakeProfiles({'u1': p}),
      alerts: alerts,
      push: push,
      sales: sales,
      prices: FakePrices(rows: [priceRow(mandiId: 7, variety: 'Teja', date: DateTime(2026, 12, 7))]),
      now: now,
      prefs: {'language': lang});
}

String here(ProviderContainer c) => c.read(routerProvider).state.uri.toString();

Future<void> openRuleForm(WidgetTester t, ProviderContainer c) async {
  c.read(routerProvider).push(Routes.alertRule, extra: const RuleFormArgs());
  await t.pumpAndSettle();
}

Future<void> saveRule(WidgetTester t, {String threshold = '27000'}) async {
  await t.scrollUntilVisible(find.byKey(const Key('rule-threshold')), 200, scrollable: find.byType(Scrollable).last);
  await t.enterText(find.byKey(const Key('rule-threshold')), threshold);
  await t.ensureVisible(find.byKey(const Key('rule-save')));
  await t.tap(find.byKey(const Key('rule-save')));
  await t.pumpAndSettle();
}

void main() {
  group('permission + device token', () {
    testWidgets('not asked at launch; asked after the first alert is saved; token saved', (t) async {
      final push = FakePush();
      final alerts = FakeAlerts();
      final c = await start(t, push: push, alerts: alerts);
      expect(push.requests, 0, reason: 'no prompt at launch');
      expect(alerts.tokens, isEmpty);

      await openRuleForm(t, c);
      await saveRule(t);
      expect(push.requests, 1);
      expect(alerts.tokens, {'fcm-token-1': 'u1'});
      expect(alerts.rules.values.single.threshold, 27000);

      // second rule: no second prompt
      await openRuleForm(t, c);
      await saveRule(t, threshold: '28000');
      expect(push.requests, 1);
    });

    testWidgets('denied once: never asked again by itself, blocked note in settings', (t) async {
      final push = FakePush(answer: PushPermission.denied);
      final c = await start(t, push: push);
      await openRuleForm(t, c);
      await saveRule(t);
      await openRuleForm(t, c);
      await saveRule(t, threshold: '28000');
      expect(push.requests, 1);
      c.read(routerProvider).push(Routes.alertPrefs);
      await t.pumpAndSettle();
      expect(find.byKey(const Key('push-blocked')), findsOneWidget);
    });

    testWidgets('already allowed: token saved at sign-in, removed (server + FCM) at sign-out', (t) async {
      final push = FakePush(perm: PushPermission.granted);
      final alerts = FakeAlerts();
      final c = await start(t, push: push, alerts: alerts);
      expect(alerts.tokenCalls, contains('register fcm-token-1'));
      expect(push.requests, 0);

      await c.read(sessionProvider.notifier).signOut();
      await t.pumpAndSettle();
      expect(alerts.tokenCalls.last, 'delete fcm-token-1');
      expect(alerts.tokens, isEmpty);
      expect(push.deletes, 1);
      expect(here(c), Routes.login);
    });

    testWidgets('token refresh is saved again', (t) async {
      final push = FakePush(perm: PushPermission.granted);
      final alerts = FakeAlerts();
      await start(t, push: push, alerts: alerts);
      push.tokenValue = 'fcm-token-2';
      push.refreshCtrl.add('fcm-token-2');
      await t.pumpAndSettle();
      expect(alerts.tokens.keys, contains('fcm-token-2'));
    });
  });

  group('rule form', () {
    testWidgets('validation: number, percent range, near me needs a location', (t) async {
      final c = await start(t, profile: completeProfile); // no lat/lng
      await openRuleForm(t, c);
      await saveRule(t, threshold: '');
      expect(find.text('Enter a number'), findsOneWidget);
      expect(find.text("Add your village location in your profile to use 'near me'."), findsOneWidget,
          reason: 'new rules default to "near me"');

      await t.tap(find.byKey(const Key('rule-type-changePct')));
      await t.pumpAndSettle();
      await saveRule(t, threshold: '150');
      expect(find.text('Enter 0.5 to 100'), findsOneWidget);
      expect(c.read(rulesProvider).rules, isEmpty);
    });

    testWidgets('prefilled from a mandi ("Alert me…") and saved for that mandi', (t) async {
      final alerts = FakeAlerts();
      final c = await start(t, alerts: alerts);
      c.read(routerProvider).go('${Routes.mandis}/mandi/7');
      await t.pumpAndSettle();
      await t.ensureVisible(find.byKey(const Key('detail-alert-me')));
      await t.tap(find.byKey(const Key('detail-alert-me')));
      await t.pumpAndSettle();
      expect(find.byType(RuleFormScreen), findsOneWidget);
      expect(find.byKey(const Key('rule-latest-price')), findsOneWidget);
      await t.ensureVisible(find.byKey(const Key('rule-save')));
      await t.tap(find.byKey(const Key('rule-save')));
      await t.pumpAndSettle();
      final r = alerts.rules.values.single;
      expect((r.mandiId, r.crop, r.variety, r.threshold, r.radiusKm), (7, 'red_chilli', 'Teja', 27500, null));
    });

    testWidgets('quick action on a Mandis list row opens the prefilled form', (t) async {
      final c = await start(t);
      c.read(routerProvider).go(Routes.mandis);
      await t.pumpAndSettle();
      final bell = find.byKey(const Key('alert-me-7-Teja-FAQ'));
      if (bell.evaluate().isEmpty) {
        await t.tap(find.byKey(const Key('alert-me-7')).first); // "all varieties" grouping
      } else {
        await t.tap(bell);
      }
      await t.pumpAndSettle();
      expect(find.byType(RuleFormScreen), findsOneWidget);
      expect(find.text('Guntur'), findsWidgets);
    });

    testWidgets('edit, switch off, delete', (t) async {
      final alerts = FakeAlerts()..rules['r1'] = rule('r1');
      final c = await start(t, alerts: alerts);
      c.read(routerProvider).push('${Routes.alerts}?tab=rules');
      await t.pumpAndSettle();
      expect(find.textContaining('Red chilli goes above ₹27,000 · at Guntur'), findsOneWidget);

      await t.tap(find.byKey(const Key('rule-switch-r1')));
      await t.pumpAndSettle();
      expect(alerts.rules['r1']!.active, isFalse);

      await t.tap(find.byKey(const Key('rule-r1')));
      await t.pumpAndSettle();
      await t.ensureVisible(find.byKey(const Key('rule-delete')));
      await t.tap(find.byKey(const Key('rule-delete')));
      await t.pumpAndSettle();
      await t.tap(find.byKey(const Key('rule-delete-confirm')));
      await t.pumpAndSettle();
      expect(alerts.rules, isEmpty);
      expect(find.byKey(const Key('rules-empty')), findsOneWidget);
    });
  });

  group('10-rule limit', () {
    testWidgets('at 10: message shown and Add disabled', (t) async {
      final alerts = FakeAlerts()..rules.addAll({for (var i = 0; i < 10; i++) 'r$i': rule('r$i', t: 27000.0 + i)});
      final c = await start(t, alerts: alerts);
      c.read(routerProvider).push('${Routes.alerts}?tab=rules');
      await t.pumpAndSettle();
      expect(find.byKey(const Key('rule-limit')), findsOneWidget);
      expect(find.text('10 of 10 alerts'), findsOneWidget);
      await t.ensureVisible(find.byKey(const Key('add-rule')));
      expect(t.widget<FilledButton>(find.byKey(const Key('add-rule'))).onPressed, isNull);
    });

    testWidgets('server already has 10 (another phone): the phone-only rule is dropped with a message', (t) async {
      final alerts = FakeAlerts()..failWith = offline;
      final c = await start(t, alerts: alerts);
      await c.read(rulesProvider.notifier).save(c.read(rulesProvider.notifier).draft(crop: 'onion', threshold: 1500)
          .copyWith(mandiId: () => 7));
      await t.pumpAndSettle();
      expect(c.read(rulesProvider).rules.single.synced, isFalse);

      alerts.rules.addAll({for (var i = 0; i < 10; i++) 'r$i': rule('r$i', t: 27000.0 + i)});
      alerts.failWith = null;
      await c.read(rulesProvider.notifier).sync();
      await t.pumpAndSettle();
      final s = c.read(rulesProvider);
      expect(s.rules.length, 10);
      expect(s.limitHit, isTrue);
      expect(s.rules.every((r) => r.synced), isTrue);
    });
  });

  group('offline', () {
    testWidgets('rule made offline shows "not synced", uploads when back online (same id)', (t) async {
      final alerts = FakeAlerts()..failWith = offline;
      final c = await start(t, alerts: alerts);
      await openRuleForm(t, c);
      await t.tap(find.byKey(const Key('rule-where-mandi')));
      await t.pumpAndSettle();
      // pick via the store (the picker sheet is covered by the sales tests)
      c.read(routerProvider).pop();
      await t.pumpAndSettle();
      final r = await c.read(rulesProvider.notifier).save(
          c.read(rulesProvider.notifier).draft(crop: 'red_chilli', threshold: 27000).copyWith(mandiId: () => 7));
      c.read(routerProvider).push('${Routes.alerts}?tab=rules');
      await t.pumpAndSettle();
      expect(find.byKey(Key('rule-unsynced-${r.id}')), findsOneWidget);
      expect(alerts.rules, isEmpty);

      alerts.failWith = null;
      await c.read(sessionProvider.notifier).checkConnection();
      await t.pumpAndSettle();
      expect(alerts.rules.keys, [r.id]);
      expect(find.byKey(Key('rule-unsynced-${r.id}')), findsNothing);
    });

    testWidgets('inbox shows saved items offline; a read mark made offline is sent later', (t) async {
      final alerts = FakeAlerts()..inbox = [notif(1, 'price_alert', priceData), notif(2, 'trip_request', tripData)];
      final c = await start(t, alerts: alerts);
      expect(c.read(inboxProvider).items.length, 2); // saved on the phone
      alerts.failWith = offline;
      c.read(routerProvider).push(Routes.alerts);
      await t.pumpAndSettle();
      expect(find.byKey(const Key('inbox-saved')), findsOneWidget);
      expect(find.byKey(const Key('inbox-item-2')), findsOneWidget);
      await c.read(inboxProvider.notifier).markRead(2);
      await t.pumpAndSettle();
      expect(alerts.readCalls, isEmpty);
      expect(c.read(inboxProvider).unread, 1);

      alerts.failWith = null;
      await c.read(inboxProvider.notifier).refresh();
      await t.pumpAndSettle();
      expect(alerts.readCalls, [
        [2]
      ]);
      expect(c.read(inboxProvider).unread, 1);
    });
  });

  group('notification preferences', () {
    testWidgets('toggles + quiet hours are saved; offline change is sent later', (t) async {
      final alerts = FakeAlerts();
      final c = await start(t, alerts: alerts);
      c.read(routerProvider).push(Routes.alertPrefs);
      await t.pumpAndSettle();
      await t.tap(find.byKey(const Key('pref-forecastAlerts')));
      await t.pumpAndSettle();
      expect(alerts.prefs!.forecastAlerts, isTrue);

      await t.tap(find.byKey(const Key('pref-quiet')));
      await t.pumpAndSettle();
      expect(alerts.prefs!.quietOff, isTrue);
      expect(find.byKey(const Key('quiet-start')), findsNothing);

      alerts.failWith = offline;
      await t.tap(find.byKey(const Key('pref-pooling')));
      await t.pumpAndSettle();
      expect(c.read(notificationPrefsProvider).pooling, isFalse, reason: 'applied on the phone at once');
      expect(alerts.prefs!.pooling, isTrue);
      expect(c.read(notificationPrefsProvider.notifier).dirty, isTrue);

      alerts.failWith = null;
      await c.read(notificationPrefsProvider.notifier).sync();
      expect(alerts.prefs!.pooling, isFalse);
      expect(c.read(notificationPrefsProvider.notifier).dirty, isFalse);
    });

    testWidgets('server copy is loaded on start', (t) async {
      final alerts = FakeAlerts()..prefs = const NotificationPrefs(bestMandiDigest: true, quietStart: 22 * 60, quietEnd: 6 * 60);
      final c = await start(t, alerts: alerts);
      c.read(notificationPrefsProvider);
      await t.pumpAndSettle();
      expect(c.read(notificationPrefsProvider).bestMandiDigest, isTrue);
      c.read(routerProvider).push(Routes.alertPrefs);
      await t.pumpAndSettle();
      expect(find.textContaining('From 10:00 PM'), findsOneWidget);
    });
  });

  group('inbox', () {
    testWidgets('bell badge shows unread; tapping marks read and opens the mandi', (t) async {
      final alerts = FakeAlerts()
        ..inbox = [
          notif(1, 'price_alert', priceData),
          notif(2, 'trip_request', tripData, at: now.subtract(const Duration(days: 1))),
          notif(3, 'digest', {'items': []}, read: true, at: now.subtract(const Duration(days: 3))),
        ];
      final c = await start(t, alerts: alerts);
      expect(find.byKey(const Key('inbox-badge-count')), findsOneWidget);
      expect(find.descendant(of: find.byKey(const Key('inbox-badge')), matching: find.text('2')), findsOneWidget);

      await t.tap(find.byKey(const Key('open-inbox')));
      await t.pumpAndSettle();
      expect(find.text('Today'), findsOneWidget);
      expect(find.text('Yesterday'), findsOneWidget);
      expect(find.text('Red chilli price alert'), findsOneWidget);
      expect(find.text('Guntur: Red chilli (Teja) ₹27,500/q — at or above your ₹27,000.'), findsOneWidget);
      expect(find.byKey(const Key('unread-dot-1')), findsOneWidget);

      await t.tap(find.byKey(const Key('inbox-item-1')));
      await t.pumpAndSettle();
      expect(find.byType(MandiDetailScreen), findsOneWidget);
      expect(here(c), '/mandis/mandi/7?crop=red_chilli&variety=Teja');
      expect(alerts.readCalls.single, [1]);

      c.read(routerProvider).go(Routes.home);
      await t.pumpAndSettle();
      expect(find.descendant(of: find.byKey(const Key('inbox-badge')), matching: find.text('1')), findsOneWidget);

      c.read(routerProvider).push(Routes.alerts);
      await t.pumpAndSettle();
      await t.tap(find.byKey(const Key('mark-all-read')));
      await t.pumpAndSettle();
      expect(c.read(inboxProvider).unread, 0);
      c.read(routerProvider).go(Routes.home);
      await t.pumpAndSettle();
      expect(find.byKey(const Key('inbox-badge-count')), findsNothing);
    });

    testWidgets('a new row (Realtime) updates the badge', (t) async {
      final alerts = FakeAlerts();
      final c = await start(t, alerts: alerts);
      expect(c.read(inboxProvider).unread, 0);
      alerts.inbox = [notif(5, 'payment_due', {'sale_id': 's1', 'crop': 'cotton', 'amount_due': 5000, 'due_date': '2026-12-08'})];
      alerts.changeCtrl.add(null);
      await t.pumpAndSettle();
      expect(c.read(inboxProvider).unread, 1);
    });
  });

  group('tap routing', () {
    final sale = Sale(
      id: 's1', userId: 'u1', createdAt: now, updatedAt: now, saleDate: DateTime(2026, 12, 1), crop: 'cotton',
      quantityQ: 10, finalPrice: 7000, netReceived: 70000, stage: SaleStage.sold, dueDate: DateTime(2026, 12, 8),
      traderName: 'Sri Rama', synced: true,
    );
    final cases = <String, (Map<String, String>, Type, String)>{
      'price alert': (
        {'type': 'price_alert', 'mandi_id': '7', 'crop': 'red_chilli', 'variety': 'Teja', 'notification_id': '1'},
        MandiDetailScreen,
        '/mandis/mandi/7?crop=red_chilli&variety=Teja',
      ),
      'digest': ({'type': 'digest', 'mandi_id': '7', 'crop': 'red_chilli'}, MandiDetailScreen, '/mandis/mandi/7?crop=red_chilli'),
      'forecast': (
        {'type': 'forecast', 'mandi_id': '7', 'crop': 'red_chilli', 'variety': 'Teja'},
        MandiDetailScreen,
        '/mandis/mandi/7?crop=red_chilli&variety=Teja&forecast=1',
      ),
      'trip request': ({'type': 'trip_request', 'trip_id': '3'}, TripDetailScreen, '/pooling/trip/3'),
      'request accepted': ({'type': 'request_accepted', 'trip_id': '3'}, TripDetailScreen, '/pooling/trip/3'),
      'request rejected': ({'type': 'request_rejected', 'trip_id': '3'}, TripDetailScreen, '/pooling/trip/3'),
      'trip cancelled': ({'type': 'trip_cancelled', 'trip_id': '3'}, TripDetailScreen, '/pooling/trip/3'),
      'payment due': ({'type': 'payment_due', 'sale_id': 's1'}, SaleFormScreen, Routes.sale),
      'payment overdue': ({'type': 'payment_overdue', 'sale_id': 's1'}, SaleFormScreen, Routes.sale),
      'summary': ({'type': 'price_summary'}, AlertsScreen, '/alerts?tab=inbox'),
      'mandi busy': ({'type': 'mandi_busy', 'mandi_id': '7', 'trip_id': '3'}, MandiDetailScreen, '/mandis/mandi/7'),
    };

    for (final e in cases.entries) {
      testWidgets('background tap: ${e.key}', (t) async {
        final push = FakePush(perm: PushPermission.granted);
        final alerts = FakeAlerts()..inbox = [notif(1, 'price_alert', priceData)];
        final c = await start(t, push: push, alerts: alerts, sales: FakeSales()..rows['s1'] = sale);
        push.tapCtrl.add(e.value.$1);
        await t.pumpAndSettle();
        expect(find.byType(e.value.$2), findsOneWidget, reason: e.key);
        expect(here(c), e.value.$3);
        if (e.value.$1['notification_id'] == '1') expect(alerts.readCalls.single, [1]);
      });
    }

    testWidgets('cold start: the push that opened the app opens its screen after sign-in', (t) async {
      final push = FakePush(
          perm: PushPermission.granted, initial: {'type': 'request_accepted', 'trip_id': '3', 'notification_id': '9'});
      final alerts = FakeAlerts()..inbox = [notif(9, 'request_accepted', tripData)];
      final c = await start(t, push: push, alerts: alerts);
      expect(find.byType(TripDetailScreen), findsOneWidget);
      expect(here(c), '/pooling/trip/3');
      expect(alerts.readCalls, [
        [9]
      ]);
      c.read(routerProvider).pop();
      await t.pumpAndSettle();
      expect(here(c), Routes.pooling, reason: 'back goes to the pooling tab');
    });

    testWidgets('cold start: a payment push opens the sale record', (t) async {
      final push = FakePush(perm: PushPermission.granted, initial: {'type': 'payment_overdue', 'sale_id': 's1'});
      await start(t, push: push, sales: FakeSales()..rows['s1'] = sale);
      expect(find.byType(SaleFormScreen), findsOneWidget);
    });

    testWidgets('foreground: shown on its channel, inbox refreshed; tapping it routes', (t) async {
      final push = FakePush(perm: PushPermission.granted);
      final alerts = FakeAlerts();
      final c = await start(t, push: push, alerts: alerts);
      final before = alerts.fetchInboxCalls;
      alerts.inbox = [notif(4, 'trip_request', tripData)];
      push.fgCtrl.add(const ForegroundPush(
          title: 'New pooling request', body: 'Sita wants…', data: {'type': 'trip_request', 'trip_id': '3', 'notification_id': '4'}));
      await t.pumpAndSettle();
      expect(push.shown.single.$2, 'pooling');
      expect(alerts.fetchInboxCalls, greaterThan(before));
      expect(c.read(inboxProvider).unread, 1);
      push.tapCtrl.add(push.shown.single.$1.data); // tap on the local notification
      await t.pumpAndSettle();
      expect(here(c), '/pooling/trip/3');
      expect(c.read(inboxProvider).unread, 0);
    });

    testWidgets('channels are created with names in the app language', (t) async {
      final push = FakePush();
      await start(t, push: push, lang: 'te');
      expect(push.channels.last.names.keys, containsAll(['price_alerts', 'pooling', 'payments', 'forecast_digest']));
      expect(push.channels.last.names['payments']!.$1, 'చెల్లింపులు');
    });
  });

  group('Telugu texts', () {
    testWidgets('inbox items and rule summaries in Telugu', (t) async {
      final alerts = FakeAlerts()
        ..rules['r1'] = rule('r1')
        ..inbox = [notif(1, 'price_alert', priceData), notif(2, 'forecast', {
          'mandi_id': 7, 'mandi_name': 'Guntur', 'crop': 'red_chilli', 'horizon_days': 5, 'low': 27000, 'high': 28500,
          'last_price': 26800,
        })];
      final c = await start(t, alerts: alerts, lang: 'te');
      c.read(routerProvider).push(Routes.alerts);
      await t.pumpAndSettle();
      expect(find.text('ఎండు మిర్చి ధర హెచ్చరిక'), findsOneWidget);
      expect(find.text('వేచి ఉంటే లాభం ఉండొచ్చు (అంచనా)'), findsOneWidget);
      expect(find.textContaining('ఇది హామీ కాదు'), findsOneWidget);
      await t.tap(find.byKey(const Key('tab-rules')));
      await t.pumpAndSettle();
      expect(find.textContaining('ఎండు మిర్చి ధర ₹27,000 దాటితే'), findsOneWidget);
    });
  });

  group('360dp', () {
    setUpAll(() async {
      TestWidgetsFlutterBinding.ensureInitialized();
      await loadAppFonts();
    });

    for (final lang in ['en', 'te']) {
      testWidgets('home bell, inbox, rules, rule form, prefs fit at 360dp ($lang)', (t) async {
        final alerts = FakeAlerts()
          ..rules.addAll({for (var i = 0; i < 10; i++) 'r$i': rule('r$i', t: 27000.0 + i)})
          ..rules['near'] = rule('near').copyWith(mandiId: () => null, radiusKm: () => 150, type: RuleType.changePct, threshold: 5)
          ..inbox = [
            notif(1, 'price_alert', {...priceData, 'matches': 3}),
            notif(2, 'digest', {
              'items': [
                {
                  'crop': 'red_chilli', 'variety': 'Teja',
                  'best': {'mandi_id': 1, 'name': 'Narasaraopet', 'price': 27500, 'km': 42},
                  'nearest': {'mandi_id': 2, 'name': 'Guntur', 'price': 27000, 'km': 3},
                },
              ],
            }),
            notif(3, 'payment_overdue', {
              'sale_id': 's1', 'crop': 'cotton', 'trader_name': 'Sri Venkateswara Traders', 'amount_due': 125000,
              'days_overdue': 4, 'due_date': '2026-12-03',
            }, at: now.subtract(const Duration(days: 4))),
            notif(4, 'trip_cancelled', tripData, at: now.subtract(const Duration(days: 1))),
          ];
        final c = await start(t, alerts: alerts, lang: lang);
        await t.binding.setSurfaceSize(const Size(360, 740));
        await t.pumpAndSettle();
        expect(t.takeException(), isNull, reason: 'home with bell');

        c.read(routerProvider).push(Routes.alerts);
        await t.pumpAndSettle();
        expect(t.takeException(), isNull, reason: 'inbox');
        await t.tap(find.byKey(const Key('tab-rules')));
        await t.pumpAndSettle();
        expect(t.takeException(), isNull, reason: 'rules');

        await t.tap(find.byKey(const Key('rule-r1')));
        await t.pumpAndSettle();
        expect(t.takeException(), isNull, reason: 'rule form');
        await t.tap(find.byKey(const Key('rule-where-near')));
        await t.pumpAndSettle();
        await t.tap(find.byKey(const Key('rule-type-changePct')));
        await t.pumpAndSettle();
        await saveRule(t, threshold: '500');
        expect(t.takeException(), isNull, reason: 'rule form with errors');
        c.read(routerProvider).pop();
        await t.pumpAndSettle();

        c.read(routerProvider).push(Routes.alertPrefs);
        await t.pumpAndSettle();
        expect(t.takeException(), isNull, reason: 'prefs');

        c.read(routerProvider).push(Routes.alertRule,
            extra: const RuleFormArgs(crop: 'groundnut', mandiId: 7, mandiName: 'Kurnool (Kurnool)', price: 125000));
        await t.pumpAndSettle();
        expect(t.takeException(), isNull, reason: 'prefilled form');
      });
    }
  });
}
