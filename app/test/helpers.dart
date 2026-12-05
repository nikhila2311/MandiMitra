import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mandimitra/app.dart';
import 'package:mandimitra/core/locale.dart';
import 'package:mandimitra/features/auth/auth_repository.dart';
import 'package:mandimitra/features/auth/session.dart';
import 'package:mandimitra/features/profile/location_service.dart';
import 'package:mandimitra/features/profile/profile.dart';
import 'package:mandimitra/features/profile/profile_repository.dart';
import 'package:shared_preferences/shared_preferences.dart';

class FakeAuth implements AuthRepository {
  FakeAuth({this.userId});
  String? userId;
  final _ctrl = StreamController<String?>.broadcast();
  int signInCalls = 0;
  Object? signInError;

  @override
  String? get currentUserId => userId;
  @override
  Stream<String?> get userIdChanges => _ctrl.stream;
  @override
  String? get displayName => 'Ravi';

  @override
  Future<void> signInWithGoogle() async {
    signInCalls++;
    if (signInError != null) throw signInError!;
    userId = 'u1';
    _ctrl.add(userId);
  }

  @override
  Future<void> signOut() async {
    userId = null;
    _ctrl.add(null);
  }
}

class FakeProfiles implements ProfileRepository {
  FakeProfiles([Map<String, Profile>? rows]) : rows = rows ?? {};
  final Map<String, Profile> rows;
  @override
  Future<Profile?> fetch(String userId) async => rows[userId];
  @override
  Future<void> upsert(Profile p) async => rows[p.id] = p;
}

class FakeLocation implements LocationService {
  FakeLocation(this.result);
  final LocationResult result;
  @override
  Future<LocationResult> current() async => result;
}

const completeProfile = Profile(
  id: 'u1',
  fullName: 'Ravi',
  village: 'Pedakakani',
  district: 'Guntur',
  state: 'Andhra Pradesh',
  language: 'en',
  crops: ['red_chilli', 'cotton'],
);

Future<ProviderContainer> pumpApp(
  WidgetTester tester, {
  FakeAuth? auth,
  FakeProfiles? profiles,
  LocationService? location,
  Map<String, Object> prefs = const {'language': 'en'},
}) async {
  SharedPreferences.setMockInitialValues(prefs);
  final sp = await SharedPreferences.getInstance();
  final container = ProviderContainer(overrides: [
    sharedPrefsProvider.overrideWithValue(sp),
    appConfiguredProvider.overrideWithValue(true),
    authRepositoryProvider.overrideWithValue(auth ?? FakeAuth()),
    profileRepositoryProvider.overrideWithValue(profiles ?? FakeProfiles()),
    locationServiceProvider.overrideWithValue(
        location ?? FakeLocation(const LocationResult(LocationOutcome.denied))),
  ]);
  addTearDown(container.dispose);
  await tester.binding.setSurfaceSize(const Size(480, 1400));
  addTearDown(() => tester.binding.setSurfaceSize(null));
  await tester.pumpWidget(
      UncontrolledProviderScope(container: container, child: const MandiMitraApp()));
  await tester.pumpAndSettle();
  return container;
}

abstract final class SignInCancelledForTest {
  static Object make() => SignInCancelled();
}
