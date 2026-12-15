/// Rows returned by supabase/migrations/005_price_views.sql.
library;

double? _dn(Object? v) => (v as num?)?.toDouble();
double _d(Object? v) => (v as num?)?.toDouble() ?? 0;

/// One latest price (one mandi, crop, variety, grade) from `latest_prices` /
/// `nearby_latest_prices`.
class PriceRow {
  const PriceRow({
    required this.mandiId,
    required this.mandiName,
    this.district = '',
    this.state = '',
    this.lat,
    this.lng,
    this.locationVerified = false,
    required this.crop,
    required this.variety,
    required this.grade,
    required this.arrivalDate,
    this.minPrice,
    this.maxPrice,
    required this.modalPrice,
    this.distanceKm,
  });

  final int mandiId;
  final String mandiName, district, state;
  final double? lat, lng;
  final bool locationVerified;
  final String crop, variety, grade;
  final DateTime arrivalDate;
  final double? minPrice, maxPrice;
  final double modalPrice;

  /// Straight-line km; null when the mandi's location is not verified.
  final double? distanceKm;

  factory PriceRow.fromJson(Map<String, dynamic> j) => PriceRow(
        mandiId: (j['mandi_id'] as num).toInt(),
        mandiName: j['mandi_name'] as String,
        district: (j['district'] as String?) ?? '',
        state: (j['state'] as String?) ?? '',
        lat: _dn(j['lat']),
        lng: _dn(j['lng']),
        locationVerified: (j['location_verified'] as bool?) ?? false,
        crop: j['crop'] as String,
        variety: (j['variety'] as String?) ?? 'Other',
        grade: (j['grade'] as String?) ?? 'FAQ',
        arrivalDate: DateTime.parse(j['arrival_date'] as String),
        minPrice: _dn(j['min_price']),
        maxPrice: _dn(j['max_price']),
        modalPrice: _d(j['modal_price']),
        distanceKm: _dn(j['distance_km']),
      );

  Map<String, dynamic> toJson() => {
        'mandi_id': mandiId,
        'mandi_name': mandiName,
        'district': district,
        'state': state,
        'lat': lat,
        'lng': lng,
        'location_verified': locationVerified,
        'crop': crop,
        'variety': variety,
        'grade': grade,
        'arrival_date': _ymd(arrivalDate),
        'min_price': minPrice,
        'max_price': maxPrice,
        'modal_price': modalPrice,
        'distance_km': distanceKm,
      };
}

class VarietyCount {
  const VarietyCount(this.variety, this.rows);
  final String variety;
  final int rows;

  factory VarietyCount.fromJson(Map<String, dynamic> j) =>
      VarietyCount(j['variety'] as String, (j['row_count'] as num).toInt());
  Map<String, dynamic> toJson() => {'variety': variety, 'row_count': rows};
}

/// One day of `price_history`: the FAQ grade when reported that day, else the
/// median of the grades (same rule as the forecast, 011_chart_series.sql).
class HistoryPoint {
  const HistoryPoint({required this.date, required this.min, required this.max, required this.modal, this.grade});
  final DateTime date;
  final double min, max, modal;

  /// Grade used that day; null = median of several grades.
  final String? grade;

  factory HistoryPoint.fromJson(Map<String, dynamic> j) => HistoryPoint(
        date: DateTime.parse(j['arrival_date'] as String),
        min: _d(j['min_price']),
        max: _d(j['max_price']),
        modal: _d(j['modal_price']),
        grade: j['grade'] as String?,
      );
  Map<String, dynamic> toJson() =>
      {'arrival_date': _ymd(date), 'min_price': min, 'max_price': max, 'modal_price': modal, 'grade': grade};
}

String _ymd(DateTime d) =>
    '${d.year.toString().padLeft(4, '0')}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

/// A result list plus where it came from. [fromCache] = network failed, showing
/// the last saved copy; [offline] = the failure was a network error.
class Cached<T> {
  const Cached(this.value, this.fetchedAt, {this.fromCache = false, this.offline = false});
  final T value;
  final DateTime fetchedAt;
  final bool fromCache, offline;
}
