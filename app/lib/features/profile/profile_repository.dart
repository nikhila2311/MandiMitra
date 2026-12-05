import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'profile.dart';

abstract class ProfileRepository {
  Future<Profile?> fetch(String userId);
  Future<void> upsert(Profile profile);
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
}

final profileRepositoryProvider = Provider<ProfileRepository>(
  (ref) => SupabaseProfileRepository(Supabase.instance.client),
);
