import 'package:flutter_test/flutter_test.dart';
import 'package:mandimitra/features/alerts/alert_logic.dart';
import 'package:mandimitra/features/alerts/alert_models.dart';

Set<RuleFormError> v({
  RuleType type = RuleType.above,
  String t = '27000',
  int? mandi = 7,
  int? km,
  bool loc = true,
  int existing = 0,
  bool isNew = true,
}) =>
    validateRule(
        type: type, thresholdText: t, mandiId: mandi, radiusKm: km, hasLocation: loc, existingRules: existing, isNew: isNew);

AppNotification n(int id, DateTime at, {bool read = false, String type = 'price_alert'}) =>
    AppNotification(id: id, type: type, createdAt: at, readAt: read ? at : null);

void main() {
  group('rule form validation', () {
    test('valid price rule at a mandi', () => expect(v(), isEmpty));

    test('threshold: missing, not a number, zero, too high', () {
      expect(v(t: ''), {RuleFormError.thresholdMissing});
      expect(v(t: '  '), {RuleFormError.thresholdMissing});
      expect(v(t: 'abc'), {RuleFormError.thresholdInvalid});
      expect(v(t: '0'), {RuleFormError.thresholdInvalid});
      expect(v(t: '1000001'), {RuleFormError.priceTooHigh});
      expect(v(t: '10,00,000'), isEmpty, reason: 'Indian grouping is fine');
      expect(v(t: '₹ 26,500'), isEmpty);
    });

    test('percent rule: 0.5..100', () {
      expect(v(type: RuleType.changePct, t: '5'), isEmpty);
      expect(v(type: RuleType.changePct, t: '0.5'), isEmpty);
      expect(v(type: RuleType.changePct, t: '0.4'), {RuleFormError.pctRange});
      expect(v(type: RuleType.changePct, t: '150'), {RuleFormError.pctRange});
      expect(v(type: RuleType.changePct, t: '27000'), {RuleFormError.pctRange});
    });

    test('where: a mandi, or near me (needs the village location)', () {
      expect(v(mandi: null, km: null), {RuleFormError.needWhere});
      expect(v(mandi: null, km: 50), isEmpty);
      expect(v(mandi: null, km: 50, loc: false), {RuleFormError.needLocation});
      expect(v(mandi: 7, loc: false), isEmpty, reason: 'one mandi needs no location');
    });

    test('10-rule limit applies to new rules only', () {
      expect(v(existing: 9), isEmpty);
      expect(v(existing: 10), {RuleFormError.limitReached});
      expect(v(existing: 10, isNew: false), isEmpty, reason: 'editing an existing rule is fine');
      expect(kMaxRules, 10);
    });

    test('parseThreshold', () {
      expect(parseThreshold('26,500'), 26500);
      expect(parseThreshold('5.5 %'), 5.5);
      expect(parseThreshold('x'), isNull);
      expect(parseThreshold(''), isNull);
    });
  });

  group('where a notification opens', () {
    test('price / digest -> mandi detail with crop + variety', () {
      final t = targetFor('price_alert', {'mandi_id': 7, 'crop': 'red_chilli', 'variety': 'Teja'});
      expect(t, const MandiTarget(7, crop: 'red_chilli', variety: 'Teja'));
      expect(t.location, '/mandis/mandi/7?crop=red_chilli&variety=Teja');
      expect(targetFor('digest', {'mandi_id': '9', 'crop': 'cotton'}).location, '/mandis/mandi/9?crop=cotton');
    });

    test('forecast -> mandi detail on the forecast card', () {
      final t = targetFor('forecast', {'mandi_id': '7', 'crop': 'red_chilli', 'variety': 'Teja Special'});
      expect(t, const MandiTarget(7, crop: 'red_chilli', variety: 'Teja Special', forecast: true));
      expect(t.location, '/mandis/mandi/7?crop=red_chilli&variety=Teja+Special&forecast=1');
    });

    test('pooling -> trip detail; payments -> sale record; summary -> inbox', () {
      for (final type in ['trip_request', 'request_accepted', 'request_rejected', 'trip_cancelled']) {
        expect(targetFor(type, {'trip_id': '12'}), const TripTarget(12), reason: type);
      }
      expect(targetFor('payment_due', {'sale_id': 'abc'}), const SaleTarget('abc'));
      expect(targetFor('payment_overdue', {'sale_id': 'abc'}).location, isNull);
      expect(targetFor('price_summary', {'count': 3}), const InboxTarget());
      expect(const InboxTarget().location, '/alerts?tab=inbox');
    });

    test('missing ids or unknown types fall back to the inbox; free-form routes are ignored', () {
      expect(targetFor('price_alert', {'route': '/settings'}), const InboxTarget());
      expect(targetFor('trip_request', {}), const InboxTarget());
      expect(targetFor('something_new', {'mandi_id': 1}), const InboxTarget());
    });

    test('channels match send-push', () {
      expect(channelFor('price_alert'), 'price_alerts');
      expect(channelFor('price_summary'), 'price_alerts');
      expect(channelFor('trip_cancelled'), 'pooling');
      expect(channelFor('payment_due'), 'payments');
      expect(channelFor('forecast'), 'forecast_digest');
      expect(channelFor('digest'), 'forecast_digest');
    });
  });

  group('inbox', () {
    test('grouped by day, newest first; unread count', () {
      final items = [
        n(1, DateTime(2026, 12, 6, 20)),
        n(2, DateTime(2026, 12, 7, 9), read: true),
        n(3, DateTime(2026, 12, 7, 20, 5)),
        n(4, DateTime(2026, 12, 5, 8)),
      ];
      final g = groupByDay(items);
      expect([for (final d in g) d.day], [DateTime(2026, 12, 7), DateTime(2026, 12, 6), DateTime(2026, 12, 5)]);
      expect([for (final x in g.first.items) x.id], [3, 2]);
      expect(unreadCount(items), 3);
    });
  });

  group('models', () {
    test('rule round-trips (phone copy) and sends radius only for "near me"', () {
      final at = DateTime.utc(2026, 12, 7, 10);
      final r = AlertRule(
          id: 'r1', userId: 'u1', type: RuleType.changePct, crop: 'onion', variety: 'Local', mandiId: 7,
          mandiName: 'Kurnool', radiusKm: 50, threshold: 5.5, createdAt: at, updatedAt: at);
      expect(r.toDb()['radius_km'], isNull);
      expect(r.toDb()['type'], 'price_change_pct');
      final back = AlertRule.fromJson(r.toLocal());
      expect((back.type, back.mandiName, back.threshold, back.synced), (RuleType.changePct, 'Kurnool', 5.5, false));
      final near = r.copyWith(mandiId: () => null);
      expect(near.toDb()['radius_km'], 50);
      expect(AlertRule.fromJson({...r.toDb(), 'mandis': {'name': 'From join'}}).mandiName, 'From join');
    });

    test('prefs: defaults, db times, round trip', () {
      const d = NotificationPrefs();
      expect((d.priceAlerts, d.bestMandiDigest, d.forecastAlerts, d.pooling, d.payments), (true, false, false, true, true));
      expect((d.quietStart, d.quietEnd), (21 * 60, 7 * 60));
      final p = NotificationPrefs.fromJson({'quiet_start': '22:30:00', 'quiet_end': '06:15:00', 'payments': false});
      expect((p.quietStart, p.quietEnd, p.payments), (22 * 60 + 30, 6 * 60 + 15, false));
      expect(p.toDb()['quiet_start'], '22:30');
      expect(NotificationPrefs.fromJson(p.toDb()), p);
      expect(d.withKind(PrefKind.forecastAlerts, true).forecastAlerts, isTrue);
      expect(const NotificationPrefs(quietStart: 0, quietEnd: 0).quietOff, isTrue);
    });

    test('notification round trip + mark read keeps the first read time', () {
      final a = AppNotification(id: 5, type: 'digest', data: const {'mandi_id': 1}, createdAt: DateTime.utc(2026, 12, 7));
      final r1 = a.markedRead(DateTime.utc(2026, 12, 7, 10));
      expect(r1.markedRead(DateTime.utc(2026, 12, 8)).readAt, DateTime.utc(2026, 12, 7, 10));
      final back = AppNotification.fromJson(r1.toJson());
      expect((back.id, back.isRead, back.data['mandi_id']), (5, true, 1));
    });
  });
}
