import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'compare_logic.dart';

/// One answer from the road-distances Edge Function.
class RoadDistance {
  const RoadDistance({required this.mandiId, this.km, this.minutes, this.provider});
  final int mandiId;
  final double? km, minutes;

  /// 'ors' / 'manual' (road), 'estimate' (server fallback), null (unknown mandi).
  final String? provider;

  factory RoadDistance.fromJson(Map<String, dynamic> j) => RoadDistance(
        mandiId: (j['mandi_id'] as num).toInt(),
        km: (j['distance_km'] as num?)?.toDouble(),
        minutes: (j['duration_min'] as num?)?.toDouble(),
        provider: j['provider'] as String?,
      );
}

/// Compare data (006_compare.sql + the road-distances Edge Function).
/// Signed-in users only; the OpenRouteService key stays on the server.
abstract class CompareRepository {
  Future<List<Candidate>> candidates({
    required double lat,
    required double lng,
    required String crop,
    String? variety,
    double radiusKm = 200,
    int max = 10,
  });

  Future<List<NoRecentPrice>> noRecent({
    required double lat,
    required double lng,
    required String crop,
    String? variety,
    double radiusKm = 200,
  });

  Future<List<RoadDistance>> roadDistances({required double lat, required double lng, required List<int> mandiIds});

  /// Defaults for a state + crop: the crop's own row, else the all-crops row.
  Future<CostSettings> costDefaults({required String state, required String crop});

  Future<List<VehicleType>> vehicles();
}

class SupabaseCompareRepository implements CompareRepository {
  SupabaseCompareRepository(this._db);
  final SupabaseClient _db;
  static const _timeout = Duration(seconds: 20);

  List<Map<String, dynamic>> _rows(Object? data) => (data as List).cast<Map<String, dynamic>>();

  @override
  Future<List<Candidate>> candidates({
    required double lat,
    required double lng,
    required String crop,
    String? variety,
    double radiusKm = 200,
    int max = 10,
  }) async {
    final data = await _db.rpc('compare_candidates', params: {
      'p_lat': lat, 'p_lng': lng, 'p_crop': crop, 'p_variety': variety,
      'p_radius_km': radiusKm, 'p_max': max,
    }).timeout(_timeout);
    return _rows(data).map(Candidate.fromJson).toList();
  }

  @override
  Future<List<NoRecentPrice>> noRecent({
    required double lat,
    required double lng,
    required String crop,
    String? variety,
    double radiusKm = 200,
  }) async {
    final data = await _db.rpc('compare_no_recent', params: {
      'p_lat': lat, 'p_lng': lng, 'p_crop': crop, 'p_variety': variety, 'p_radius_km': radiusKm,
    }).timeout(_timeout);
    return _rows(data).map(NoRecentPrice.fromJson).toList();
  }

  @override
  Future<List<RoadDistance>> roadDistances({
    required double lat,
    required double lng,
    required List<int> mandiIds,
  }) async {
    final r = await _db.functions
        .invoke('road-distances', body: {'lat': lat, 'lng': lng, 'mandi_ids': mandiIds})
        .timeout(const Duration(seconds: 30));
    final body = r.data as Map<String, dynamic>;
    return _rows(body['results']).map(RoadDistance.fromJson).toList();
  }

  @override
  Future<CostSettings> costDefaults({required String state, required String crop}) async {
    final data = await _db
        .from('cost_defaults')
        .select()
        .eq('state', state)
        .or('crop.is.null,crop.eq.$crop')
        .timeout(_timeout);
    final rows = _rows(data);
    final own = rows.where((r) => r['crop'] == crop);
    final all = rows.where((r) => r['crop'] == null);
    final row = own.isNotEmpty ? own.first : (all.isNotEmpty ? all.first : null);
    return row == null ? const CostSettings() : CostSettings.fromJson(row);
  }

  @override
  Future<List<VehicleType>> vehicles() async {
    final data = await _db.from('vehicle_types').select().order('sort_order').timeout(_timeout);
    return _rows(data).map(VehicleType.fromJson).toList();
  }
}

final compareRepositoryProvider = Provider<CompareRepository>(
  (ref) => SupabaseCompareRepository(Supabase.instance.client),
);
