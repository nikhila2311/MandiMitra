/// Module 9 pure logic (unit-tested): rule form validation, where a notification
/// opens, inbox grouping by day.
library;

import 'alert_models.dart';

/// Same limit as the database trigger (010_alerts.sql).
const kMaxRules = 10;

/// "Any mandi within X km" choices.
const kRuleRadiusChoices = [25, 50, 100, 150];
const kDefaultRuleRadiusKm = 50;

const kMaxPrice = 1000000.0;
const kMinPct = 0.5;
const kMaxPct = 100.0;

enum RuleFormError {
  /// no number typed
  thresholdMissing,

  /// not a positive number
  thresholdInvalid,

  /// ₹ above 10,00,000
  priceTooHigh,

  /// percent outside 0.5..100
  pctRange,

  /// neither a mandi nor a radius
  needWhere,

  /// "any mandi within X km" needs the village location in the profile
  needLocation,

  /// already [kMaxRules] rules
  limitReached,
}

/// "26,500", "₹ 26500", "5.5" -> number; anything else -> null.
double? parseThreshold(String s) {
  final t = s.replaceAll(RegExp(r'[₹,\s%]'), '');
  if (t.isEmpty) return null;
  return double.tryParse(t);
}

Set<RuleFormError> validateRule({
  required RuleType type,
  required String thresholdText,
  required int? mandiId,
  required int? radiusKm,
  required bool hasLocation,
  required int existingRules,
  required bool isNew,
}) {
  final e = <RuleFormError>{};
  if (isNew && existingRules >= kMaxRules) e.add(RuleFormError.limitReached);
  if (thresholdText.trim().isEmpty) {
    e.add(RuleFormError.thresholdMissing);
  } else {
    final v = parseThreshold(thresholdText);
    if (v == null || v <= 0 || v.isNaN) {
      e.add(RuleFormError.thresholdInvalid);
    } else if (type == RuleType.changePct && (v < kMinPct || v > kMaxPct)) {
      e.add(RuleFormError.pctRange);
    } else if (type != RuleType.changePct && v > kMaxPrice) {
      e.add(RuleFormError.priceTooHigh);
    }
  }
  if (mandiId == null) {
    if (radiusKm == null) {
      e.add(RuleFormError.needWhere);
    } else if (!hasLocation) {
      e.add(RuleFormError.needLocation);
    }
  }
  return e;
}

// ------------------------------------------------------------------ where a tap goes

/// Where a notification opens. Built from the ids in its data (never from a free-form
/// route string), so a push can only open screens of this app.
sealed class NotifTarget {
  const NotifTarget();

  /// go_router location, or null when the target needs app data first (a sale).
  String? get location;
}

class MandiTarget extends NotifTarget {
  const MandiTarget(this.mandiId, {this.crop, this.variety, this.forecast = false});
  final int mandiId;
  final String? crop, variety;

  /// open on the "sell now or wait" card
  final bool forecast;

  @override
  String get location {
    final q = {'crop': ?crop, 'variety': ?variety, if (forecast) 'forecast': '1'};
    return Uri(path: '/mandis/mandi/$mandiId', queryParameters: q.isEmpty ? null : q).toString();
  }

  @override
  bool operator ==(Object other) =>
      other is MandiTarget && other.mandiId == mandiId && other.crop == crop && other.variety == variety && other.forecast == forecast;
  @override
  int get hashCode => Object.hash(mandiId, crop, variety, forecast);
  @override
  String toString() => 'MandiTarget($location)';
}

class TripTarget extends NotifTarget {
  const TripTarget(this.tripId);
  final int tripId;
  @override
  String get location => '/pooling/trip/$tripId';
  @override
  bool operator ==(Object other) => other is TripTarget && other.tripId == tripId;
  @override
  int get hashCode => tripId.hashCode;
  @override
  String toString() => 'TripTarget($tripId)';
}

class SaleTarget extends NotifTarget {
  const SaleTarget(this.saleId);
  final String saleId;
  @override
  String? get location => null;
  @override
  bool operator ==(Object other) => other is SaleTarget && other.saleId == saleId;
  @override
  int get hashCode => saleId.hashCode;
  @override
  String toString() => 'SaleTarget($saleId)';
}

class InboxTarget extends NotifTarget {
  const InboxTarget();
  @override
  String get location => '/alerts?tab=inbox';
  @override
  bool operator ==(Object other) => other is InboxTarget;
  @override
  int get hashCode => 0;
}

int? _int(Object? v) => v is num ? v.toInt() : int.tryParse('${v ?? ''}');
String? _str(Object? v) => v == null || '$v'.isEmpty ? null : '$v';

/// [data]: notification data (jsonb) or a push's data payload (all strings).
NotifTarget targetFor(String type, Map<String, dynamic> data) {
  switch (type) {
    case 'price_alert':
    case 'digest':
    case 'forecast':
      final id = _int(data['mandi_id']);
      if (id == null) return const InboxTarget();
      return MandiTarget(id,
          crop: _str(data['crop']), variety: _str(data['variety']), forecast: type == 'forecast');
    case 'trip_request':
    case 'request_accepted':
    case 'request_rejected':
    case 'trip_cancelled':
      final id = _int(data['trip_id']);
      return id == null ? const InboxTarget() : TripTarget(id);
    case 'mandi_busy':
      final id = _int(data['mandi_id']);
      return id == null ? const InboxTarget() : MandiTarget(id);
    case 'payment_due':
    case 'payment_overdue':
      final id = _str(data['sale_id']);
      return id == null ? const InboxTarget() : SaleTarget(id);
    default:
      return const InboxTarget();
  }
}

/// Android notification channel per type (same ids as send-push).
String channelFor(String type) => switch (type) {
      'price_alert' || 'price_summary' => 'price_alerts',
      'trip_request' || 'request_accepted' || 'request_rejected' || 'trip_cancelled' => 'pooling',
      'payment_due' || 'payment_overdue' => 'payments',
      'mandi_busy' => 'mandi_status',
      _ => 'forecast_digest',
    };

// ------------------------------------------------------------------ inbox

class InboxDay {
  const InboxDay(this.day, this.items);
  final DateTime day; // local midnight
  final List<AppNotification> items;
}

/// Newest day first, newest item first within a day (phone's local time).
List<InboxDay> groupByDay(List<AppNotification> items) {
  final sorted = [...items]..sort((a, b) {
      final c = b.createdAt.compareTo(a.createdAt);
      return c != 0 ? c : b.id.compareTo(a.id);
    });
  final out = <InboxDay>[];
  for (final n in sorted) {
    final t = n.createdAt.toLocal();
    final d = DateTime(t.year, t.month, t.day);
    if (out.isEmpty || out.last.day != d) out.add(InboxDay(d, []));
    out.last.items.add(n);
  }
  return out;
}

int unreadCount(List<AppNotification> items) => items.where((n) => !n.isRead).length;
