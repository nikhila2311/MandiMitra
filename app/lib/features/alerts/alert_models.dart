/// Module 9 data: price alert rules, notification preferences, inbox items
/// (010_alerts.sql).
library;

enum RuleType {
  above('price_above'),
  below('price_below'),
  changePct('price_change_pct');

  const RuleType(this.db);
  final String db;

  static RuleType fromDb(String? s) => RuleType.values.firstWhere((t) => t.db == s, orElse: () => RuleType.above);
}

/// One price rule. Offline-first like sales: the phone makes the uuid, edits merge
/// last-write-wins on [updatedAt]. [mandiId] null = any verified mandi within
/// [radiusKm] of the farmer's village.
class AlertRule {
  const AlertRule({
    required this.id,
    required this.userId,
    required this.type,
    required this.crop,
    this.variety,
    this.mandiId,
    this.mandiName,
    this.radiusKm,
    required this.threshold,
    this.active = true,
    required this.createdAt,
    required this.updatedAt,
    this.synced = false,
  });

  final String id;
  final String userId;
  final RuleType type;
  final String crop;
  final String? variety;
  final int? mandiId;

  /// For display only (join on mandis / picked in the form); not a DB column.
  final String? mandiName;
  final int? radiusKm;

  /// ₹ per quintal, or percent for [RuleType.changePct].
  final double threshold;
  final bool active;
  final DateTime createdAt;
  final DateTime updatedAt;

  /// Saved on the server (false = waiting to sync).
  final bool synced;

  AlertRule copyWith({
    RuleType? type,
    String? crop,
    String? Function()? variety,
    int? Function()? mandiId,
    String? Function()? mandiName,
    int? Function()? radiusKm,
    double? threshold,
    bool? active,
    DateTime? updatedAt,
    bool? synced,
  }) =>
      AlertRule(
        id: id,
        userId: userId,
        type: type ?? this.type,
        crop: crop ?? this.crop,
        variety: variety != null ? variety() : this.variety,
        mandiId: mandiId != null ? mandiId() : this.mandiId,
        mandiName: mandiName != null ? mandiName() : this.mandiName,
        radiusKm: radiusKm != null ? radiusKm() : this.radiusKm,
        threshold: threshold ?? this.threshold,
        active: active ?? this.active,
        createdAt: createdAt,
        updatedAt: updatedAt ?? this.updatedAt,
        synced: synced ?? this.synced,
      );

  factory AlertRule.fromJson(Map<String, dynamic> j) => AlertRule(
        id: j['id'] as String,
        userId: j['user_id'] as String,
        type: RuleType.fromDb(j['type'] as String?),
        crop: j['crop'] as String,
        variety: j['variety'] as String?,
        mandiId: (j['mandi_id'] as num?)?.toInt(),
        mandiName: (j['mandi_name'] as String?) ?? ((j['mandis'] as Map?)?['name'] as String?),
        radiusKm: (j['radius_km'] as num?)?.toInt(),
        threshold: (j['threshold'] as num).toDouble(),
        active: (j['active'] as bool?) ?? true,
        createdAt: DateTime.parse(j['created_at'] as String),
        updatedAt: DateTime.parse(j['updated_at'] as String),
        synced: (j['synced'] as bool?) ?? false,
      );

  /// Columns sent to the server.
  Map<String, dynamic> toDb() => {
        'id': id,
        'user_id': userId,
        'type': type.db,
        'crop': crop,
        'variety': variety,
        'mandi_id': mandiId,
        'radius_km': mandiId == null ? radiusKm : null,
        'threshold': threshold,
        'active': active,
        'created_at': createdAt.toUtc().toIso8601String(),
        'updated_at': updatedAt.toUtc().toIso8601String(),
      };

  Map<String, dynamic> toLocal() => {...toDb(), 'mandi_name': mandiName, 'synced': synced};
}

/// Minutes since midnight.
typedef DayMinutes = int;

int? parseDbTime(Object? v) {
  final m = RegExp(r'^(\d{1,2}):(\d{2})').firstMatch('${v ?? ''}');
  return m == null ? null : int.parse(m.group(1)!) * 60 + int.parse(m.group(2)!);
}

String dbTime(DayMinutes m) => '${(m ~/ 60).toString().padLeft(2, '0')}:${(m % 60).toString().padLeft(2, '0')}';

enum PrefKind { priceAlerts, bestMandiDigest, forecastAlerts, pooling, payments, mandiBusy }

class NotificationPrefs {
  const NotificationPrefs({
    this.priceAlerts = true,
    this.bestMandiDigest = false,
    this.forecastAlerts = false,
    this.pooling = true,
    this.payments = true,
    this.mandiBusy = true,
    this.quietStart = 21 * 60,
    this.quietEnd = 7 * 60,
  });

  final bool priceAlerts, bestMandiDigest, forecastAlerts, pooling, payments, mandiBusy;
  final DayMinutes quietStart, quietEnd;

  bool get quietOff => quietStart == quietEnd;

  bool of(PrefKind k) => switch (k) {
        PrefKind.priceAlerts => priceAlerts,
        PrefKind.bestMandiDigest => bestMandiDigest,
        PrefKind.forecastAlerts => forecastAlerts,
        PrefKind.pooling => pooling,
        PrefKind.payments => payments,
        PrefKind.mandiBusy => mandiBusy,
      };

  NotificationPrefs withKind(PrefKind k, bool v) => copyWith(
        priceAlerts: k == PrefKind.priceAlerts ? v : null,
        bestMandiDigest: k == PrefKind.bestMandiDigest ? v : null,
        forecastAlerts: k == PrefKind.forecastAlerts ? v : null,
        pooling: k == PrefKind.pooling ? v : null,
        payments: k == PrefKind.payments ? v : null,
        mandiBusy: k == PrefKind.mandiBusy ? v : null,
      );

  NotificationPrefs copyWith({
    bool? priceAlerts,
    bool? bestMandiDigest,
    bool? forecastAlerts,
    bool? pooling,
    bool? payments,
    bool? mandiBusy,
    DayMinutes? quietStart,
    DayMinutes? quietEnd,
  }) =>
      NotificationPrefs(
        priceAlerts: priceAlerts ?? this.priceAlerts,
        bestMandiDigest: bestMandiDigest ?? this.bestMandiDigest,
        forecastAlerts: forecastAlerts ?? this.forecastAlerts,
        pooling: pooling ?? this.pooling,
        payments: payments ?? this.payments,
        mandiBusy: mandiBusy ?? this.mandiBusy,
        quietStart: quietStart ?? this.quietStart,
        quietEnd: quietEnd ?? this.quietEnd,
      );

  factory NotificationPrefs.fromJson(Map<String, dynamic> j) => NotificationPrefs(
        priceAlerts: (j['price_alerts'] as bool?) ?? true,
        bestMandiDigest: (j['best_mandi_digest'] as bool?) ?? false,
        forecastAlerts: (j['forecast_alerts'] as bool?) ?? false,
        pooling: (j['pooling'] as bool?) ?? true,
        payments: (j['payments'] as bool?) ?? true,
        mandiBusy: (j['mandi_busy'] as bool?) ?? true,
        quietStart: parseDbTime(j['quiet_start']) ?? 21 * 60,
        quietEnd: parseDbTime(j['quiet_end']) ?? 7 * 60,
      );

  Map<String, dynamic> toDb() => {
        'price_alerts': priceAlerts,
        'best_mandi_digest': bestMandiDigest,
        'forecast_alerts': forecastAlerts,
        'pooling': pooling,
        'payments': payments,
        'mandi_busy': mandiBusy,
        'quiet_start': dbTime(quietStart),
        'quiet_end': dbTime(quietEnd),
      };

  @override
  bool operator ==(Object other) =>
      other is NotificationPrefs &&
      other.priceAlerts == priceAlerts &&
      other.bestMandiDigest == bestMandiDigest &&
      other.forecastAlerts == forecastAlerts &&
      other.pooling == pooling &&
      other.payments == payments &&
      other.mandiBusy == mandiBusy &&
      other.quietStart == quietStart &&
      other.quietEnd == quietEnd;

  @override
  int get hashCode =>
      Object.hash(priceAlerts, bestMandiDigest, forecastAlerts, pooling, payments, mandiBusy, quietStart, quietEnd);
}

/// One inbox row (`notifications`). Texts are composed on the phone from [type] +
/// [data] in the current app language; [title]/[body] (server, profile language) are
/// a fallback for types this app version doesn't know.
class AppNotification {
  const AppNotification({
    required this.id,
    required this.type,
    this.title = '',
    this.body = '',
    this.data = const {},
    required this.createdAt,
    this.readAt,
  });

  final int id;
  final String type;
  final String title, body;
  final Map<String, dynamic> data;
  final DateTime createdAt;
  final DateTime? readAt;

  bool get isRead => readAt != null;

  AppNotification markedRead(DateTime at) => AppNotification(
      id: id, type: type, title: title, body: body, data: data, createdAt: createdAt, readAt: readAt ?? at);

  factory AppNotification.fromJson(Map<String, dynamic> j) => AppNotification(
        id: (j['id'] as num).toInt(),
        type: j['type'] as String,
        title: (j['title'] as String?) ?? '',
        body: (j['body'] as String?) ?? '',
        data: ((j['data'] as Map?) ?? const {}).cast<String, dynamic>(),
        createdAt: DateTime.parse(j['created_at'] as String),
        readAt: j['read_at'] == null ? null : DateTime.parse(j['read_at'] as String),
      );

  Map<String, dynamic> toJson() => {
        'id': id,
        'type': type,
        'title': title,
        'body': body,
        'data': data,
        'created_at': createdAt.toUtc().toIso8601String(),
        'read_at': readAt?.toUtc().toIso8601String(),
      };
}
