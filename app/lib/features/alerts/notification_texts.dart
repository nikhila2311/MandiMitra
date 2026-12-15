import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/crops.dart';
import '../../l10n/app_localizations.dart';
import '../mandi_status/status_logic.dart' show formatWait;
import '../prices/price_logic.dart' show formatRupees;
import 'alert_logic.dart';
import 'alert_models.dart';

/// Inbox texts in the app's current language, from type + data (same wording as
/// the push texts in supabase/functions/send-push/texts.ts). Unknown types fall back
/// to the server's stored title/body.
(String, String) notificationText(AppLocalizations l, AppNotification n, String localeTag) {
  final d = n.data;
  String rs(Object? v) => v is num ? formatRupees(v) : formatRupees(num.tryParse('$v') ?? 0);
  String qty(Object? v) {
    final x = v is num ? v.toDouble() : double.tryParse('$v') ?? 0;
    return x == x.roundToDouble() ? x.toInt().toString() : x.toStringAsFixed(1);
  }

  String date(Object? v) {
    final t = DateTime.tryParse('${v ?? ''}');
    return t == null ? '' : DateFormat.MMMd(localeTag).format(t);
  }

  String crop([Map<String, dynamic>? m]) {
    final x = m ?? d;
    final c = cropLabel(l, '${x['crop'] ?? ''}');
    final v = x['variety'];
    return v == null || '$v'.isEmpty ? c : '$c ($v)';
  }

  String cropOnly() => cropLabel(l, '${d['crop'] ?? ''}');
  final mandi = '${d['mandi_name'] ?? ''}';

  switch (n.type) {
    case 'price_alert':
      final more = (d['matches'] is num && (d['matches'] as num) > 1)
          ? ' ${l.notifMoreMandis(((d['matches'] as num) - 1).toInt())}'
          : '';
      if (d['rule_type'] == 'price_change_pct') {
        final pct = ((d['change_pct'] as num?) ?? 0).toDouble();
        final p = pct.abs().toStringAsFixed(1);
        final body = pct >= 0
            ? l.notifPriceUp(mandi, crop(), rs(d['price']), p, rs(d['prev_price']))
            : l.notifPriceDown(mandi, crop(), rs(d['price']), p, rs(d['prev_price']));
        return (l.notifPriceChangeTitle(cropOnly()), '$body$more');
      }
      final body = d['rule_type'] == 'price_below'
          ? l.notifPriceBelow(mandi, crop(), rs(d['price']), rs(d['threshold']))
          : l.notifPriceAbove(mandi, crop(), rs(d['price']), rs(d['threshold']));
      return (l.notifPriceAlertTitle(cropOnly()), '$body$more');
    case 'price_summary':
      return (l.notifSummaryTitle, l.notifSummaryBody(((d['count'] as num?) ?? 0).toInt()));
    case 'digest':
      final lines = <String>[];
      for (final it in (d['items'] as List? ?? const [])) {
        final m = (it as Map).cast<String, dynamic>();
        final b = (m['best'] as Map?)?.cast<String, dynamic>() ?? const {};
        final nr = (m['nearest'] as Map?)?.cast<String, dynamic>() ?? const {};
        String km(Map<String, dynamic> x) => ((x['km'] as num?) ?? 0).round().toString();
        lines.add(nr['mandi_id'] == null || b['mandi_id'] == nr['mandi_id']
            ? l.notifDigestSame(crop(m), '${b['name']}', rs(b['price']), km(b))
            : l.notifDigestLine(
                crop(m), '${b['name']}', rs(b['price']), km(b), '${nr['name']}', rs(nr['price']), km(nr)));
      }
      return (l.notifDigestTitle, [...lines, l.notifDigestNote].join('\n'));
    case 'forecast':
      return (
        l.notifForecastTitle,
        l.notifForecastBody(crop(), mandi, rs(d['low']), rs(d['high']), ((d['horizon_days'] as num?) ?? 0).toInt(),
            rs(d['last_price'])),
      );
    case 'payment_due':
      final trader = '${d['trader_name'] ?? ''}'.trim();
      return (
        l.notifPayDueTitle,
        trader.isEmpty
            ? l.notifPayDueNoTrader(rs(d['amount_due']), cropOnly(), date(d['due_date']))
            : l.notifPayDueTrader(trader, rs(d['amount_due']), cropOnly(), date(d['due_date'])),
      );
    case 'payment_overdue':
      final trader = '${d['trader_name'] ?? ''}'.trim();
      final body = l.notifPayOverdueBody(
          rs(d['amount_due']), cropOnly(), ((d['days_overdue'] as num?) ?? 0).toInt(), date(d['due_date']));
      return (l.notifPayOverdueTitle, trader.isEmpty ? body : '$trader: $body');
    case 'trip_request':
      final who = '${d['requester_name'] ?? ''}'.trim();
      return (
        l.notifTripRequestTitle,
        l.notifTripRequestBody(who.isEmpty ? l.notifAFarmer : who, qty(d['quantity_q']), mandi, date(d['travel_date'])),
      );
    case 'request_accepted':
    case 'request_rejected':
    case 'trip_cancelled':
      final owner = '${d['owner_name'] ?? ''}'.trim().isEmpty ? l.notifTripOwner : '${d['owner_name']}'.trim();
      final dt = date(d['travel_date']);
      return switch (n.type) {
        'request_accepted' => (l.notifAcceptedTitle, l.notifAcceptedBody(owner, qty(d['quantity_q']), mandi, dt)),
        'request_rejected' => (l.notifRejectedTitle, l.notifRejectedBody(owner, mandi, dt)),
        _ => (l.notifCancelledTitle, l.notifCancelledBody(owner, mandi, dt)),
      };
    case 'mandi_busy':
      final wait = d['unload_wait_min'] is num ? formatWait(l, (d['unload_wait_min'] as num).toInt()) : '';
      final v = d['vehicles_waiting'];
      return (
        l.notifMandiBusyTitle(mandi),
        l.notifMandiBusyBody(wait, v is num ? l.notifVehiclesPart(v.toInt()) : '', date(d['travel_date'])),
      );
    default:
      return (n.title.isEmpty ? l.appName : n.title, n.body.isEmpty ? l.notifUpdate : n.body);
  }
}

IconData notificationIcon(String type) => switch (channelFor(type)) {
      'price_alerts' => Icons.notifications_active,
      'pooling' => Icons.local_shipping,
      'payments' => Icons.payments,
      'mandi_status' => Icons.groups,
      _ => type == 'forecast' ? Icons.insights : Icons.storefront,
    };
