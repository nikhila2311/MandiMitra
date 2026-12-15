import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'sale.dart';

/// `sales` table (008_sales.sql). RLS: the signed-in farmer's rows only.
abstract class SalesRepository {
  Future<List<Sale>> fetchAll(String userId);
  Future<Sale?> fetchOne(String id);

  /// Insert-or-update by id. Returns the stored row, or null when the server kept
  /// a newer edit (last write wins) — the caller then reads it with [fetchOne].
  Future<Sale?> upsert(Sale s);
  Future<void> delete(String id);
}

const _cols = '*, mandis(name)';

Map<String, dynamic> _flat(Map<String, dynamic> j) =>
    {...j, 'mandi_name': (j['mandis'] as Map<String, dynamic>?)?['name'], 'synced': true};

class SupabaseSalesRepository implements SalesRepository {
  SupabaseSalesRepository(this._db);
  final SupabaseClient _db;
  static const _timeout = Duration(seconds: 20);

  @override
  Future<List<Sale>> fetchAll(String userId) async {
    final rows = await _db
        .from('sales')
        .select(_cols)
        .eq('user_id', userId)
        .order('sale_date', ascending: false)
        .limit(1000)
        .timeout(_timeout);
    return [for (final r in rows) Sale.fromJson(_flat(r))];
  }

  @override
  Future<Sale?> fetchOne(String id) async {
    final r = await _db.from('sales').select(_cols).eq('id', id).maybeSingle().timeout(_timeout);
    return r == null ? null : Sale.fromJson(_flat(r));
  }

  @override
  Future<Sale?> upsert(Sale s) async {
    final rows = await _db.from('sales').upsert(s.toDb(), onConflict: 'id').select(_cols).timeout(_timeout);
    return rows.isEmpty ? null : Sale.fromJson(_flat(rows.first));
  }

  @override
  Future<void> delete(String id) => _db.from('sales').delete().eq('id', id).timeout(_timeout);
}

final salesRepositoryProvider =
    Provider<SalesRepository>((ref) => SupabaseSalesRepository(Supabase.instance.client));
