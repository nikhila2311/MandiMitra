/// "Is this offer fair?" â€” pure logic (unit-tested). Information only, never advice.
library;

import '../prices/price_logic.dart' show daysOld;
import '../prices/price_models.dart';

// ------------------------------------------------------------------ bands (configurable)

/// offer >= modal x this (and < modal) -> "slightly below".
const kSlightlyBelowFactor = 0.95;

/// Reference older than this many days -> show its date + "prices may have changed".
const kReferenceStaleDays = 3;

/// Reference older than this -> no verdict at all.
const kReferenceMaxDays = 14;

/// Nearby context: median modal of other mandis within this distance.
const kNearbyRadiusKm = 50.0;

/// 7-day trend: a change smaller than this (fraction) is "steady".
const kTrendFlatFraction = 0.02;
const kTrendDays = 7;

enum Verdict { fairOrBetter, slightlyBelow, belowTypical, veryLow }

enum Trend { up, down, flat }

/// Latest recorded price for one mandi + crop + variety (+ grade).
class OfferReference {
  const OfferReference({
    required this.modal,
    this.min,
    this.max,
    required this.date,
    this.grade = 'FAQ',
    this.variety = '',
    this.mandiId,
    this.mandiName = '',
  });
  final double modal;
  final double? min, max;
  final DateTime date;
  final String grade, variety, mandiName;
  final int? mandiId;

  factory OfferReference.fromRow(PriceRow r) => OfferReference(
        modal: r.modalPrice,
        min: r.minPrice,
        max: r.maxPrice,
        date: r.arrivalDate,
        grade: r.grade,
        variety: r.variety,
        mandiId: r.mandiId,
        mandiName: r.mandiName,
      );
}

class OfferAssessment {
  const OfferAssessment({
    required this.offer,
    required this.quantityQ,
    this.reference,
    this.verdict,
    this.referenceDays,
    this.stale = false,
    this.gradeMismatch = false,
    this.nearbyMedian,
    this.nearbyCount = 0,
    this.trend,
    this.trendChange,
  });

  final double offer;
  final double? quantityQ;

  /// The usable reference (null when none within [kReferenceMaxDays]).
  final OfferReference? reference;

  /// Null = no verdict ("No recent price for this variety here").
  final Verdict? verdict;
  final int? referenceDays;

  /// Reference older than [kReferenceStaleDays]: show its date + "may have changed".
  final bool stale;
  final bool gradeMismatch;
  final double? nearbyMedian;
  final int nearbyCount;
  final Trend? trend;

  /// Latest âˆ’ earliest modal in the last 7 days (â‚¹/q).
  final double? trendChange;

  bool get hasVerdict => verdict != null;

  /// offer âˆ’ modal (negative = below).
  double? get diffPerQ => reference == null ? null : offer - reference!.modal;

  /// [diffPerQ] Ã— my quantity.
  double? get diffTotal => diffPerQ == null || quantityQ == null ? null : diffPerQ! * quantityQ!;
}

/// Band for one offer against modal/min (rules in PLAN Module 5).
/// Without a min price the "very low" band can't be told apart: falls back to "below typical".
Verdict verdictFor(double offer, double modal, double? min) {
  if (offer >= modal) return Verdict.fairOrBetter;
  if (offer >= modal * kSlightlyBelowFactor) return Verdict.slightlyBelow;
  if (min == null || offer >= min) return Verdict.belowTypical;
  return Verdict.veryLow;
}

/// Median of a list (null when empty).
double? median(Iterable<double> values) {
  final v = values.toList()..sort();
  if (v.isEmpty) return null;
  final m = v.length ~/ 2;
  return v.length.isOdd ? v[m] : (v[m - 1] + v[m]) / 2;
}

/// 7-day trend from daily history (latest point vs first point in the window).
(Trend, double)? trendOf(List<HistoryPoint> history, DateTime now) {
  final pts = history.where((p) => daysOld(p.date, now) < kTrendDays).toList()
    ..sort((a, b) => a.date.compareTo(b.date));
  if (pts.length < 2) return null;
  final change = pts.last.modal - pts.first.modal;
  final rel = pts.first.modal == 0 ? 0 : change / pts.first.modal;
  final t = rel.abs() < kTrendFlatFraction ? Trend.flat : (change > 0 ? Trend.up : Trend.down);
  return (t, change);
}

/// Compares a trader's [offer] (â‚¹/q) with the [reference] price.
/// [nearbyModals]: one modal per other mandi within [kNearbyRadiusKm] (recent).
OfferAssessment assessOffer(
  double offer,
  OfferReference? reference, {
  required DateTime now,
  double? quantityQ,
  String? grade,
  Iterable<double> nearbyModals = const [],
  List<HistoryPoint> history = const [],
}) {
  final days = reference == null ? null : daysOld(reference.date, now);
  final usable = reference != null && days! <= kReferenceMaxDays && reference.modal > 0;
  final ref = usable ? reference : null;
  final near = nearbyModals.where((m) => m > 0).toList();
  final tr = usable ? trendOf(history, now) : null;
  final g = grade?.trim() ?? '';
  return OfferAssessment(
    offer: offer,
    quantityQ: quantityQ != null && quantityQ > 0 ? quantityQ : null,
    reference: ref,
    verdict: ref == null ? null : verdictFor(offer, ref.modal, ref.min),
    referenceDays: usable ? days : null,
    stale: usable && days > kReferenceStaleDays,
    gradeMismatch: ref != null && g.isNotEmpty && g.toLowerCase() != ref.grade.trim().toLowerCase(),
    nearbyMedian: median(near),
    nearbyCount: near.length,
    trend: tr?.$1,
    trendChange: tr?.$2,
  );
}

/// The reference row for mandi + crop + variety: the farmer's grade if listed,
/// else FAQ, else the most recent row. Null when nothing matches.
PriceRow? pickReferenceRow(List<PriceRow> mandiRows,
    {required String crop, required String? variety, String? grade}) {
  final rows = mandiRows.where((r) => r.crop == crop && (variety == null || r.variety == variety)).toList()
    ..sort((a, b) => b.arrivalDate.compareTo(a.arrivalDate));
  if (rows.isEmpty) return null;
  final g = grade?.trim().toLowerCase() ?? '';
  if (g.isNotEmpty) {
    for (final r in rows) {
      if (r.grade.toLowerCase() == g) return r;
    }
  }
  for (final r in rows) {
    if (r.grade.toUpperCase() == 'FAQ') return r;
  }
  return rows.first;
}
