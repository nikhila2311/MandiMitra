/// A row of `public.profiles`.
class Profile {
  const Profile({
    required this.id,
    this.fullName = '',
    this.village = '',
    this.district = '',
    this.state = '',
    this.lat,
    this.lng,
    this.language = 'te',
    this.crops = const [],
    this.cropVarieties = const {},
  });

  final String id;
  final String fullName;
  final String village;
  final String district;
  final String state;
  final double? lat;
  final double? lng;
  final String language;
  final List<String> crops;

  /// Chosen variety per crop (Mandis tab). Missing key or null = "All varieties".
  final Map<String, String?> cropVarieties;

  bool get isComplete =>
      fullName.trim().isNotEmpty &&
      village.trim().isNotEmpty &&
      district.isNotEmpty &&
      state.isNotEmpty &&
      crops.isNotEmpty;

  factory Profile.fromJson(Map<String, dynamic> j) => Profile(
        id: j['id'] as String,
        fullName: (j['full_name'] as String?) ?? '',
        village: (j['village'] as String?) ?? '',
        district: (j['district'] as String?) ?? '',
        state: (j['state'] as String?) ?? '',
        lat: (j['lat'] as num?)?.toDouble(),
        lng: (j['lng'] as num?)?.toDouble(),
        language: (j['language'] as String?) ?? 'te',
        crops: ((j['crops'] as List?) ?? const []).cast<String>(),
        cropVarieties: {
          for (final e in ((j['crop_varieties'] as Map?) ?? const {}).entries)
            if (e.value == null || e.value is String) e.key as String: e.value as String?,
        },
      );

  /// Columns we write (created_at/updated_at are set by the DB).
  Map<String, dynamic> toJson() => {
        'id': id,
        'full_name': fullName.trim(),
        'village': village.trim(),
        'district': district,
        'state': state,
        'lat': lat,
        'lng': lng,
        'language': language,
        'crops': crops,
        'crop_varieties': cropVarieties,
      };

  Profile copyWith({
    String? fullName,
    String? village,
    String? district,
    String? state,
    double? lat,
    double? lng,
    String? language,
    List<String>? crops,
    Map<String, String?>? cropVarieties,
  }) =>
      Profile(
        id: id,
        fullName: fullName ?? this.fullName,
        village: village ?? this.village,
        district: district ?? this.district,
        state: state ?? this.state,
        lat: lat ?? this.lat,
        lng: lng ?? this.lng,
        language: language ?? this.language,
        crops: crops ?? this.crops,
        cropVarieties: cropVarieties ?? this.cropVarieties,
      );

  @override
  bool operator ==(Object other) =>
      other is Profile &&
      other.id == id &&
      other.fullName == fullName &&
      other.village == village &&
      other.district == district &&
      other.state == state &&
      other.lat == lat &&
      other.lng == lng &&
      other.language == language &&
      _listEq(other.crops, crops) &&
      _mapEq(other.cropVarieties, cropVarieties);

  @override
  int get hashCode =>
      Object.hash(id, fullName, village, district, state, lat, lng, language, Object.hashAll(crops),
      Object.hashAllUnordered(cropVarieties.entries.map((e) => Object.hash(e.key, e.value))));

  static bool _mapEq(Map a, Map b) {
    if (a.length != b.length) return false;
    for (final k in a.keys) {
      if (!b.containsKey(k) || a[k] != b[k]) return false;
    }
    return true;
  }

  static bool _listEq(List a, List b) {
    if (a.length != b.length) return false;
    for (var i = 0; i < a.length; i++) {
      if (a[i] != b[i]) return false;
    }
    return true;
  }
}
