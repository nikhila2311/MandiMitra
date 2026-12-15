/// Pure price helpers (unit-tested): Indian number format, freshness, sorting,
/// "All varieties" grouping.
library;

import 'dart:math' as math;

import 'price_models.dart';

/// Straight-line km (same haversine as the database).
double haversineKm(double lat1, double lng1, double lat2, double lng2) {
  double rad(double d) => d * math.pi / 180;
  final a = math.pow(math.sin(rad(lat2 - lat1) / 2), 2) +
      math.cos(rad(lat1)) * math.cos(rad(lat2)) * math.pow(math.sin(rad(lng2 - lng1) / 2), 2);
  return 2 * 6371 * math.asin(math.min(1, math.sqrt(a)));
}

/// 27500 -> "27,500"; 125000 -> "1,25,000" (Indian lakh grouping). Rounds to rupees.
String formatIndian(num value) {
  final neg = value < 0;
  final s = value.abs().round().toString();
  String out;
  if (s.length <= 3) {
    out = s;
  } else {
    final last3 = s.substring(s.length - 3);
    var rest = s.substring(0, s.length - 3);
    final parts = <String>[];
    while (rest.length > 2) {
      parts.insert(0, rest.substring(rest.length - 2));
      rest = rest.substring(0, rest.length - 2);
    }
    if (rest.isNotEmpty) parts.insert(0, rest);
    out = '${parts.join(',')},$last3';
  }
  return neg ? '-$out' : out;
}

/// 27500 -> "₹27,500".
String formatRupees(num value) => '₹${formatIndian(value)}';

/// "₹15,500 – ₹27,500", or one price when equal.
String formatRange(num low, num high) =>
    low.round() == high.round() ? formatRupees(low) : '${formatRupees(low)} – ${formatRupees(high)}';

/// dd-MM-yyyy (same style farmers see on Agmarknet).
String formatDay(DateTime d) =>
    '${d.day.toString().padLeft(2, '0')}-${d.month.toString().padLeft(2, '0')}-${d.year}';

/// "14:05, 06-12-2026".
String formatStamp(DateTime d) =>
    '${d.hour.toString().padLeft(2, '0')}:${d.minute.toString().padLeft(2, '0')}, ${formatDay(d)}';

DateTime _day(DateTime d) => DateTime(d.year, d.month, d.day);

/// Whole days between the price date and today (never negative).
int daysOld(DateTime priceDate, DateTime now) {
  final diff = _day(now).difference(_day(priceDate)).inHours;
  final days = (diff / 24).round();
  return days < 0 ? 0 : days;
}

enum FreshnessKind { today, yesterday, daysOld }

/// Prices older than this many days are shown grey with a warning icon.
const kStaleAfterDays = 7;

class Freshness {
  const Freshness(this.kind, this.days);
  final FreshnessKind kind;
  final int days;
  bool get stale => days > kStaleAfterDays;

  factory Freshness.of(DateTime priceDate, DateTime now) {
    final d = daysOld(priceDate, now);
    return Freshness(
        d == 0 ? FreshnessKind.today : (d == 1 ? FreshnessKind.yesterday : FreshnessKind.daysOld), d);
  }
}

enum PriceSort { nearest, highestPrice }

int _byDistance(double? a, double? b) {
  if (a == null && b == null) return 0;
  if (a == null) return 1; // unknown distance always last
  if (b == null) return -1;
  return a.compareTo(b);
}

/// Stable sort. Nearest: distance asc. Highest price: modal desc.
/// Either way, mandis with unknown distance (location not verified) go last.
List<PriceRow> sortRows(List<PriceRow> rows, PriceSort sort) {
  final indexed = rows.indexed.toList();
  indexed.sort((x, y) {
    final a = x.$2, b = y.$2;
    final unknown = (a.distanceKm == null ? 1 : 0) - (b.distanceKm == null ? 1 : 0);
    if (unknown != 0) return unknown;
    final c = switch (sort) {
      PriceSort.nearest => _byDistance(a.distanceKm, b.distanceKm),
      PriceSort.highestPrice => b.modalPrice.compareTo(a.modalPrice),
    };
    if (c != 0) return c;
    final tie = switch (sort) {
      PriceSort.nearest => b.modalPrice.compareTo(a.modalPrice),
      PriceSort.highestPrice => _byDistance(a.distanceKm, b.distanceKm),
    };
    return tie != 0 ? tie : x.$1.compareTo(y.$1);
  });
  return [for (final e in indexed) e.$2];
}

/// All latest rows of one mandi ("All varieties" view).
class MandiGroup {
  MandiGroup(this.rows) : assert(rows.isNotEmpty);

  /// Sorted by modal price, highest first.
  final List<PriceRow> rows;

  PriceRow get first => rows.first;
  int get mandiId => first.mandiId;
  double? get distanceKm => first.distanceKm;
  double get lowModal => rows.map((r) => r.modalPrice).reduce((a, b) => a < b ? a : b);
  double get highModal => rows.map((r) => r.modalPrice).reduce((a, b) => a > b ? a : b);
  int get varietyCount => rows.map((r) => r.variety).toSet().length;
  DateTime get latestDate => rows.map((r) => r.arrivalDate).reduce((a, b) => a.isAfter(b) ? a : b);

  /// "₹15,500 – ₹27,500" (modal prices across varieties/grades).
  String get rangeText => formatRange(lowModal, highModal);
}

/// Groups rows by mandi, then sorts groups (nearest, or highest top price).
List<MandiGroup> groupByMandi(List<PriceRow> rows, PriceSort sort) {
  final by = <int, List<PriceRow>>{};
  for (final r in rows) {
    by.putIfAbsent(r.mandiId, () => []).add(r);
  }
  final groups = [
    for (final list in by.values)
      MandiGroup(list.toList()..sort((a, b) => b.modalPrice.compareTo(a.modalPrice))),
  ];
  // Sorting each group's best row gives the group order.
  final order = sortRows([for (final g in groups) g.first], sort);
  final byId = {for (final g in groups) g.mandiId: g};
  return [for (final r in order) byId[r.mandiId]!];
}

/// Which crop the mandi chart opens on: the farmer's crop if this mandi has a
/// recent price for it, else the crop with the most recent price here.
String pickChartCrop(List<PriceRow> mandiRows, String preferred) {
  if (mandiRows.isEmpty || mandiRows.any((r) => r.crop == preferred)) return preferred;
  return mandiRows.reduce((a, b) => b.arrivalDate.isAfter(a.arrivalDate) ? b : a).crop;
}

/// Crop list for the selector: the farmer's crops first (their order), then the rest.
List<String> orderedCrops(List<String> profileCrops, List<String> all) =>
    [...profileCrops.where(all.contains), ...all.where((c) => !profileCrops.contains(c))];

/// Home card summary for one crop: nearest located mandi and best price within [radiusKm].
class CropSummary {
  const CropSummary({this.nearest, this.best});
  final PriceRow? nearest, best;
}

CropSummary summarize(List<PriceRow> rows, {double radiusKm = 100}) {
  final located = rows.where((r) => r.distanceKm != null && r.distanceKm! <= radiusKm).toList();
  if (located.isEmpty) return const CropSummary();
  final nearest = sortRows(located, PriceSort.nearest).first;
  final best = sortRows(located, PriceSort.highestPrice).first;
  return CropSummary(nearest: nearest, best: best);
}

/// Chart x-axis (day index 0..[lastDay], [lastDay] = today): a label every
/// [every] days counted back from today, so labels never touch.
bool showDayLabel(double v, {int lastDay = 29, int every = 7}) {
  final i = v.round();
  if ((v - i).abs() > 1e-6 || i < 0 || i > lastDay) return false;
  return (lastDay - i) % every == 0;
}

/// Grade line under the chart: the single grade used on every day, else null
/// (FAQ where reported, otherwise the median of grades).
String? chartSeriesGrade(List<HistoryPoint> pts) {
  final g = pts.map((p) => p.grade).toSet();
  return g.length == 1 ? g.first : null;
}
