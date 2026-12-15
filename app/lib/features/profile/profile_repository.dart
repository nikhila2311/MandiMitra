import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'profile.dart';

abstract class ProfileRepository {
  Future<Profile?> fetch(String userId);
  Future<void> upsert(Profile profile);
  Future<void> saveCropVarieties(String userId, Map<String, String?> varieties);
  Future<void> saveCostOverrides(String userId, Map<String, Object?> overrides);
}

class SupabaseProfileRepository implements ProfileRepository {
  SupabaseProfileRepository(this._db);
  final SupabaseClient _db;

  @override
  Future<Profile?> fetch(String userId) async {
    final row = await _db.from('profiles').select().eq('id', userId).maybeSingle();
    return row == null ? null : Profile.fromJson(row);
  }

  @override
  Future<void> upsert(Profile profile) =>
      _db.from('profiles').upsert(profile.toJson());

  @override
  Future<void> saveCropVarieties(String userId, Map<String, String?> varieties) =>
      _db.from('profiles').update({'crop_varieties': varieties}).eq('id', userId);

  @override
  Future<void> saveCostOverrides(String userId, Map<String, Object?> overrides) =>
      _db.from('profiles').update({'cost_overrides': overrides}).eq('id', userId);
}

final profileRepositoryProvider = Provider<ProfileRepository>(
  (ref) => SupabaseProfileRepository(Supabase.instance.client),
);
