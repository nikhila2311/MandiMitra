import 'package:material_ui/material_ui.dart';

import '../../core/errors.dart';
import '../../l10n/app_localizations.dart';
import '../prices/price_logic.dart' show haversineKm;
import 'status_models.dart';

/// Phone-side copies of the 012 limits (the server is the authority).
const kReportRadiusM = 2000;
const kStatusWindow = Duration(hours: 4);
const kWaitStep = 15, kWaitMax = 720;
const kVehiclesStep = 5, kVehiclesMax = 500;
const kBuyersStep = 1, kBuyersMax = 200;
const kNoteMax = 140;
const kPostMin = 5, kPostMax = 500;

// ------------------------------------------------------------------ steppers

/// "+" on a stepper: Not sure -> first step; else up one step (capped).
int stepUp(int? v, int step, int max) => v == null ? step : (v + step).clamp(0, max);

/// "−" on a stepper: down one step; from 0 back to "Not sure" (null).
int? stepDown(int? v, int step) => v == null || v == 0 ? null : (v - step).clamp(0, 1 << 30);

// ------------------------------------------------------------------ validation

enum DraftProblem { needCrowd, noteTooLong }

DraftProblem? validateDraft(ReportDraft d) {
  if (d.crowd == null) return DraftProblem.needCrowd;
  if (d.note.trim().length > kNoteMax) return DraftProblem.noteTooLong;
  return null;
}

/// null = fine; otherwise why the tip can't be posted yet.
String? validateTip(AppLocalizations l, String text) {
  final t = text.trim();
  if (t.length < kPostMin) return l.tipTooShort;
  return null;
}

// ------------------------------------------------------------------ formatting

/// 135 -> "2 h 15 min"; 120 -> "2 h"; 45 -> "45 min" (te: గం / ని).
String formatWait(AppLocalizations l, int minutes) {
  final v = minutes < 0 ? 0 : minutes;
  final h = v ~/ 60, m = v % 60;
  if (h == 0) return l.waitM(m);
  return m == 0 ? l.waitH(h) : l.waitHM(h, m);
}

/// "just now", "15 min ago", "1 h 5 min ago".
String formatAgo(AppLocalizations l, DateTime now, DateTime t) {
  final min = now.difference(t).inMinutes;
  if (min < 1) return l.agoJustNow;
  return l.agoText(formatWait(l, min));
}

/// The status still has reports younger than 4 h at [now] (a saved copy may have gone stale).
bool isFresh(MandiStatus s, DateTime now) =>
    s.live && s.newestAt != null && now.difference(s.newestAt!) < kStatusWindow;

String crowdText(AppLocalizations l, CrowdLevel c) => switch (c) {
      CrowdLevel.low => l.crowdLow,
      CrowdLevel.medium => l.crowdMedium,
      CrowdLevel.high => l.crowdHigh,
      CrowdLevel.veryHigh => l.crowdVeryHigh,
    };

String crowdChoiceText(AppLocalizations l, CrowdLevel c) => switch (c) {
      CrowdLevel.low => l.crowdChoiceLow,
      CrowdLevel.medium => l.crowdChoiceMedium,
      CrowdLevel.high => l.crowdChoiceHigh,
      CrowdLevel.veryHigh => l.crowdChoiceVeryHigh,
    };

String badgeWord(AppLocalizations l, CrowdLevel? c) => switch (c) {
      CrowdLevel.low => l.badgeLow,
      CrowdLevel.medium || null => l.badgeMedium,
      CrowdLevel.high => l.badgeHigh,
      CrowdLevel.veryHigh => l.badgeVeryHigh,
    };

/// Small chip text for lists: "Busy · ~2 h wait · 20 min ago".
String badgeText(AppLocalizations l, MandiStatus s, DateTime now) {
  final ago = formatAgo(l, now, s.newestAt ?? now);
  final w = s.unloadWaitMin;
  return w == null
      ? l.statusBadgeNoWait(badgeWord(l, s.crowd), ago)
      : l.statusBadge(badgeWord(l, s.crowd), formatWait(l, w), ago);
}

/// One report as a line of values: "High crowd · 1 h 30 min wait · 40 vehicles · 5 buyers · Market open".
String reportValues(AppLocalizations l, MandiReport r) => [
      crowdText(l, r.crowd),
      if (r.unloadWaitMin != null) l.reportWaitShort(formatWait(l, r.unloadWaitMin!)),
      if (r.vehiclesWaiting != null) l.reportVehiclesShort(r.vehiclesWaiting!),
      if (r.buyersActive != null) l.reportBuyersShort(r.buyersActive!),
      r.marketOpen ? l.statusOpen : l.statusClosed,
    ].join(' · ');

/// Colours (dark text on a light fill, >= 4.5:1) and icon per crowd level.
({Color fg, Color bg, IconData icon}) crowdStyle(CrowdLevel? c) => switch (c) {
      CrowdLevel.low => (fg: const Color(0xFF1B5E20), bg: const Color(0xFFE8F5E9), icon: Icons.sentiment_satisfied_alt),
      CrowdLevel.medium || null =>
        (fg: const Color(0xFF6D4C00), bg: const Color(0xFFFFF8E1), icon: Icons.people_alt_outlined),
      CrowdLevel.high => (fg: const Color(0xFF8A3A00), bg: const Color(0xFFFFE0B2), icon: Icons.groups),
      CrowdLevel.veryHigh => (fg: const Color(0xFFB71C1C), bg: const Color(0xFFFFEBEE), icon: Icons.warning_amber_rounded),
    };

// ------------------------------------------------------------------ distance

/// Metres between two points (haversine).
int distanceM(double lat1, double lng1, double lat2, double lng2) =>
    (haversineKm(lat1, lng1, lat2, lng2) * 1000).round();

// ------------------------------------------------------------------ errors

/// Friendly text for anything the report / vote / tip actions can throw.
String statusErrorText(AppLocalizations l, Object e, {bool post = false}) {
  if (e is StatusException) {
    return switch (e.code) {
      StatusErrorCode.tooFar => e.meters == null
          ? l.reportOnlyAtMandi
          : l.errTooFar((e.meters! / 1000).toStringAsFixed(e.meters! >= 10000 ? 0 : 1)),
      StatusErrorCode.tooSoon => l.errTooSoon(e.minutes ?? 20),
      StatusErrorCode.dailyLimit => l.errDailyLimit,
      StatusErrorCode.mandiUnverified => l.errMandiUnverified,
      StatusErrorCode.noLocation || StatusErrorCode.locationFailed => l.errLocationFailed,
      StatusErrorCode.locationDenied => l.errLocationDenied,
      StatusErrorCode.locationOff => l.errLocationOff,
      StatusErrorCode.badWords => l.errBadWords,
      StatusErrorCode.postLimit => l.errPostLimit,
      StatusErrorCode.ownReport => l.errOwnReport,
      StatusErrorCode.ownPost => l.errOwnPost,
      StatusErrorCode.reportExpired => l.errReportExpired,
      StatusErrorCode.notFound => l.errRemoved,
      StatusErrorCode.badValue || StatusErrorCode.notSignedIn => l.errGeneric,
    };
  }
  if (isNetworkError(e)) return post ? l.errOfflinePost : l.errOfflineReport;
  return l.errGeneric;
}
