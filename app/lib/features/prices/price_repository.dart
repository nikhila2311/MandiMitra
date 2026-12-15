import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../core/errors.dart';
import 'price_models.dart';

/// Read-only price queries (005_price_views.sql). Signed-in users only.
abstract class PriceRepository {
  Future<List<PriceRow>> nearby({
    required String crop,
    String? variety,
    double? lat,
    double? lng,
    double radiusKm = 150,
    int limit = 50,
  });
  Future<List<VarietyCount>> varieties({required String crop, double? lat, double? lng, double radiusKm = 150});
  Future<List<HistoryPoint>> history({required int mandiId, required String crop, String? variety, int days = 30});

  /// Latest prices (last 14 days) for all crops at one mandi.
  Future<List<PriceRow>> mandiLatest(int mandiId);
}

class SupabasePriceRepository implements PriceRepository {
  SupabasePriceRepository(this._db);
  final SupabaseClient _db;
  static const _timeout = Duration(seconds: 20);

  List<Map<String, dynamic>> _rows(Object? data) => (data as List).cast<Map<String, dynamic>>();

  @override
  Future<List<PriceRow>> nearby({
    required String crop,
    String? variety,
    double? lat,
    double? lng,
    double radiusKm = 150,
    int limit = 50,
  }) async {
    final data = await _db.rpc('nearby_latest_prices', params: {
      'p_lat': lat,
      'p_lng': lng,
      'p_crop': crop,
      'p_variety': variety,
      'p_radius_km': radiusKm,
      'p_limit': limit,
    }).timeout(_timeout);
    return _rows(data).map(PriceRow.fromJson).toList();
  }

  @override
  Future<List<VarietyCount>> varieties({required String crop, double? lat, double? lng, double radiusKm = 150}) async {
    final data = await _db.rpc('crop_varieties',
        params: {'p_crop': crop, 'p_lat': lat, 'p_lng': lng, 'p_radius_km': radiusKm}).timeout(_timeout);
    return _rows(data).map(VarietyCount.fromJson).toList();
  }

  @override
  Future<List<HistoryPoint>> history({required int mandiId, required String crop, String? variety, int days = 30}) async {
    final data = await _db.rpc('price_history', params: {
      'p_mandi_id': mandiId,
      'p_crop': crop,
      'p_variety': variety,
      'p_days': days,
    }).timeout(_timeout);
    return _rows(data).map(HistoryPoint.fromJson).toList();
  }

  @override
  Future<List<PriceRow>> mandiLatest(int mandiId) async {
    final data = await _db
        .from('latest_prices')
        .select()
        .eq('mandi_id', mandiId)
        .order('crop_id')
        .order('modal_price', ascending: false)
        .timeout(_timeout);
    return _rows(data).map(PriceRow.fromJson).toList();
  }
}

final priceRepositoryProvider = Provider<PriceRepository>(
  (ref) => SupabasePriceRepository(Supabase.instance.client),
);

/// Last good result per query, kept on the phone (shared_preferences) for offline use.
class PriceCache {
  PriceCache(this._sp);
  final SharedPreferences _sp;
  static const _prefix = 'price_cache_v1:';

  static String key(List<Object?> parts) => parts.map((p) => p ?? '*').join('|');

  Future<void> put(String key, DateTime at, Object? json) => _sp.setString(
      '$_prefix$key', jsonEncode({'at': at.toIso8601String(), 'data': json}));

  (DateTime, Object?)? get(String key) {
    final s = _sp.getString('$_prefix$key');
    if (s == null) return null;
    try {
      final m = jsonDecode(s) as Map<String, dynamic>;
      return (DateTime.parse(m['at'] as String), m['data']);
    } catch (_) {
      return null;
    }
  }

  /// Fetch fresh data and save it; on failure fall back to the saved copy
  /// (flagged fromCache/offline). Rethrows when there is nothing saved.
  Future<Cached<T>> load<T>({
    required String key,
    required Future<T> Function() fetch,
    required Object? Function(T) encode,
    required T Function(Object?) decode,
    required DateTime Function() now,
  }) async {
    try {
      final v = await fetch();
      final at = now();
      try {
        await put(key, at, encode(v));
      } catch (_) {/* cache write is best effort */}
      return Cached(v, at);
    } catch (e) {
      final hit = get(key);
      if (hit == null) rethrow;
      try {
        return Cached(decode(hit.$2), hit.$1, fromCache: true, offline: isNetworkError(e));
      } catch (_) {
        throw e;
      }
    }
  }
}
