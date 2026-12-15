import 'package:supabase_flutter/supabase_flutter.dart' show PostgrestException;

/// Crowd level as stored in mandi_reports.crowd_level (012_mandi_status.sql).
enum CrowdLevel {
  low('low'),
  medium('medium'),
  high('high'),
  veryHigh('very_high');

  const CrowdLevel(this.db);
  final String db;

  static CrowdLevel? fromDb(Object? v) => CrowdLevel.values.where((c) => c.db == v).firstOrNull;
}

enum FlagReason {
  wrongInfo('wrong_info'),
  abusive('abusive'),
  spam('spam'),
  other('other');

  const FlagReason(this.db);
  final String db;
}

DateTime? _time(Object? v) => v == null ? null : DateTime.tryParse('$v')?.toUtc();
int? _int(Object? v) => v is num ? v.toInt() : int.tryParse('${v ?? ''}');
double? _dbl(Object? v) => v is num ? v.toDouble() : double.tryParse('${v ?? ''}');

/// Aggregated live status of one mandi (mandi_status / mandi_status_many).
/// Never carries who reported.
class MandiStatus {
  const MandiStatus({
    required this.mandiId,
    this.live = false,
    this.reportCount = 0,
    this.newestAt,
    this.unloadWaitMin,
    this.vehiclesWaiting,
    this.buyersActive,
    this.crowd,
    this.marketOpen,
    this.busy = false,
  });

  final int mandiId;

  /// false = "no reports in the last 4 hours"
  final bool live;
  final int reportCount;
  final DateTime? newestAt;
  final int? unloadWaitMin, vehiclesWaiting, buyersActive;
  final CrowdLevel? crowd;
  final bool? marketOpen;
  final bool busy;

  factory MandiStatus.fromJson(Map<String, dynamic> j) => MandiStatus(
        mandiId: _int(j['mandi_id']) ?? 0,
        live: j['status'] == 'live',
        reportCount: _int(j['report_count']) ?? 0,
        newestAt: _time(j['newest_at']),
        unloadWaitMin: _int(j['unload_wait_min']),
        vehiclesWaiting: _int(j['vehicles_waiting']),
        buyersActive: _int(j['buyers_active']),
        crowd: CrowdLevel.fromDb(j['crowd_level']),
        marketOpen: j['market_open'] as bool?,
        busy: j['busy'] == true,
      );

  Map<String, dynamic> toJson() => {
        'mandi_id': mandiId,
        'status': live ? 'live' : 'no_recent_reports',
        'report_count': reportCount,
        'newest_at': newestAt?.toIso8601String(),
        'unload_wait_min': unloadWaitMin,
        'vehicles_waiting': vehiclesWaiting,
        'buyers_active': buyersActive,
        'crowd_level': crowd?.db,
        'market_open': marketOpen,
        'busy': busy,
      };
}

/// One recent report: time + values only (mandi_reports_recent).
class MandiReport {
  const MandiReport({
    required this.id,
    required this.createdAt,
    required this.crowd,
    required this.marketOpen,
    this.vehiclesWaiting,
    this.unloadWaitMin,
    this.buyersActive,
    this.note,
    this.stillTrueVotes = 0,
    this.notTrueVotes = 0,
    this.isMine = false,
    this.myVote,
  });

  final int id;
  final DateTime createdAt;
  final CrowdLevel crowd;
  final bool marketOpen;
  final int? vehiclesWaiting, unloadWaitMin, buyersActive;
  final String? note;
  final int stillTrueVotes, notTrueVotes;
  final bool isMine;

  /// true = I said "still right", false = "changed", null = not voted
  final bool? myVote;

  factory MandiReport.fromJson(Map<String, dynamic> j) => MandiReport(
        id: _int(j['id'])!,
        createdAt: _time(j['created_at'])!,
        crowd: CrowdLevel.fromDb(j['crowd_level']) ?? CrowdLevel.medium,
        marketOpen: j['market_open'] == true,
        vehiclesWaiting: _int(j['vehicles_waiting']),
        unloadWaitMin: _int(j['unload_wait_min']),
        buyersActive: _int(j['buyers_active']),
        note: j['note'] as String?,
        stillTrueVotes: _int(j['still_true_votes']) ?? 0,
        notTrueVotes: _int(j['not_true_votes']) ?? 0,
        isMine: j['is_mine'] == true,
        myVote: j['my_vote'] as bool?,
      );

  Map<String, dynamic> toJson() => {
        'id': id,
        'created_at': createdAt.toIso8601String(),
        'crowd_level': crowd.db,
        'market_open': marketOpen,
        'vehicles_waiting': vehiclesWaiting,
        'unload_wait_min': unloadWaitMin,
        'buyers_active': buyersActive,
        'note': note,
        'still_true_votes': stillTrueVotes,
        'not_true_votes': notTrueVotes,
        'is_mine': isMine,
        'my_vote': myVote,
      };
}

/// A tip about a mandi (mandi_posts_recent). No author shown.
class MandiPost {
  const MandiPost({
    required this.id,
    required this.createdAt,
    required this.text,
    this.crop,
    this.isMine = false,
    this.flaggedByMe = false,
  });

  final int id;
  final DateTime createdAt;
  final String text;
  final String? crop;
  final bool isMine, flaggedByMe;

  factory MandiPost.fromJson(Map<String, dynamic> j) => MandiPost(
        id: _int(j['id'])!,
        createdAt: _time(j['created_at'])!,
        text: (j['text'] as String?) ?? '',
        crop: j['crop'] as String?,
        isMine: j['is_mine'] == true,
        flaggedByMe: j['flagged_by_me'] == true,
      );

  Map<String, dynamic> toJson() => {
        'id': id,
        'created_at': createdAt.toIso8601String(),
        'text': text,
        'crop': crop,
        'is_mine': isMine,
        'flagged_by_me': flaggedByMe,
      };
}

/// Where a mandi is (for the 2 km check on the phone and the "pretend" debug switch).
class MandiPlace {
  const MandiPlace({required this.id, required this.name, this.lat, this.lng, this.geocodeStatus});
  final int id;
  final String name;
  final double? lat, lng;
  final String? geocodeStatus;

  bool get verified => lat != null && lng != null && (geocodeStatus == 'ok' || geocodeStatus == 'manual');

  factory MandiPlace.fromJson(Map<String, dynamic> j) => MandiPlace(
        id: _int(j['id'])!,
        name: (j['name'] as String?) ?? '',
        lat: _dbl(j['lat']),
        lng: _dbl(j['lng']),
        geocodeStatus: j['geocode_status'] as String?,
      );

  Map<String, dynamic> toJson() => {'id': id, 'name': name, 'lat': lat, 'lng': lng, 'geocode_status': geocodeStatus};
}

/// What the farmer fills in on "Report how it is now".
class ReportDraft {
  const ReportDraft({this.crowd, this.marketOpen = true, this.vehiclesWaiting, this.unloadWaitMin, this.buyersActive,
      this.note = ''});
  final CrowdLevel? crowd;
  final bool marketOpen;
  final int? vehiclesWaiting, unloadWaitMin, buyersActive;
  final String note;

  ReportDraft copyWith({
    CrowdLevel? crowd,
    bool? marketOpen,
    int? Function()? vehiclesWaiting,
    int? Function()? unloadWaitMin,
    int? Function()? buyersActive,
    String? note,
  }) =>
      ReportDraft(
        crowd: crowd ?? this.crowd,
        marketOpen: marketOpen ?? this.marketOpen,
        vehiclesWaiting: vehiclesWaiting != null ? vehiclesWaiting() : this.vehiclesWaiting,
        unloadWaitMin: unloadWaitMin != null ? unloadWaitMin() : this.unloadWaitMin,
        buyersActive: buyersActive != null ? buyersActive() : this.buyersActive,
        note: note ?? this.note,
      );
}

// ------------------------------------------------------------------ refusals

/// Server refusal codes (012: raised as 'code: detail') plus phone-side ones.
enum StatusErrorCode {
  tooFar,
  tooSoon,
  dailyLimit,
  mandiUnverified,
  noLocation,
  badValue,
  badWords,
  postLimit,
  ownReport,
  ownPost,
  reportExpired,
  notFound,
  notSignedIn,
  // phone side
  locationDenied,
  locationOff,
  locationFailed,
}

class StatusException implements Exception {
  const StatusException(this.code, {this.minutes, this.meters});
  final StatusErrorCode code;

  /// too_soon: minutes until the next report is allowed
  final int? minutes;

  /// too_far: how far away the farmer is
  final int? meters;

  @override
  String toString() => 'StatusException(${code.name})';
}

const _codes = {
  'too_far': StatusErrorCode.tooFar,
  'too_soon': StatusErrorCode.tooSoon,
  'daily_limit': StatusErrorCode.dailyLimit,
  'mandi_unverified': StatusErrorCode.mandiUnverified,
  'no_location': StatusErrorCode.noLocation,
  'bad_value': StatusErrorCode.badValue,
  'bad_words': StatusErrorCode.badWords,
  'post_limit': StatusErrorCode.postLimit,
  'own_report': StatusErrorCode.ownReport,
  'own_post': StatusErrorCode.ownPost,
  'report_expired': StatusErrorCode.reportExpired,
  'not_found': StatusErrorCode.notFound,
  'not_signed_in': StatusErrorCode.notSignedIn,
};

/// 'too_soon: wait 12 min' -> StatusException(tooSoon, minutes: 12);
/// 'too_far: 3300 m away, limit 2000 m' -> (tooFar, meters: 3300). Anything else unchanged.
Object mapStatusError(Object e) {
  final msg = e is PostgrestException ? e.message : e.toString();
  final m = RegExp(r'^([a-z_]+):\s*(.*)$', dotAll: true).firstMatch(msg.trim());
  final code = m == null ? null : _codes[m.group(1)];
  if (code == null) return e;
  final n = int.tryParse(RegExp(r'\d+').firstMatch(m!.group(2) ?? '')?.group(0) ?? '');
  return StatusException(code,
      minutes: code == StatusErrorCode.tooSoon ? n : null, meters: code == StatusErrorCode.tooFar ? n : null);
}
