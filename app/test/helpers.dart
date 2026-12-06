import 'dart:async';
import 'dart:io';

import 'package:flutter/services.dart' show ByteData, FontLoader;

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mandimitra/app.dart';
import 'package:mandimitra/core/locale.dart';
import 'package:mandimitra/features/auth/auth_repository.dart';
import 'package:mandimitra/features/auth/session.dart';
import 'package:mandimitra/features/pooling/pooling_models.dart';
import 'package:mandimitra/features/pooling/pooling_providers.dart';
import 'package:mandimitra/features/pooling/pooling_repository.dart';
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

/// In-memory pooling backend. [changes] lets a test simulate a Realtime event.
class FakePooling implements PoolingRepository {
  FakePooling({List<Mandi>? mandis, Map<int, TripDetail>? details, this.overviewValue = const PoolingOverview()})
      : mandisValue = mandis ?? const [],
        details = details ?? {};
  List<Mandi> mandisValue;
  Map<int, TripDetail> details;
  PoolingOverview overviewValue;
  List<Trip> open = [];
  final calls = <String>[];
  final posted = <(Trip, String)>[];
  final seatRequests = <SeatRequest>[];
  Object? failWith;
  final changeCtrl = StreamController<int>.broadcast();

  void _check() {
    if (failWith != null) throw failWith!;
  }

  @override
  Future<List<Mandi>> mandis() async => mandisValue;
  @override
  Future<PoolingOverview> overview(String userId) async {
    _check();
    return overviewValue;
  }

  @override
  Future<List<Trip>> openTrips({required int mandiId, required DateTime date}) async => open;
  @override
  Future<TripDetail> tripDetail(int tripId) async {
    _check();
    final d = details[tripId];
    if (d == null) throw const PoolingException(PoolingErrorCode.notFound);
    return d;
  }

  @override
  Future<int> postTrip(Trip trip, String phone) async {
    _check();
    posted.add((trip, phone));
    return 99;
  }

  @override
  Future<void> requestSeat(String userId, SeatRequest r) async {
    _check();
    seatRequests.add(r);
  }

  @override
  Future<void> setRequestStatus(int requestId, RequestStatus status) async {
    _check();
    calls.add('request $requestId ${status.name}');
  }

  @override
  Future<void> setTripStatus(int tripId, TripStatus status) async {
    _check();
    calls.add('trip $tripId ${status.name}');
  }

  @override
  Stream<int> changes() => changeCtrl.stream;
}

class FakeDialer implements Dialer {
  final dialed = <String>[];
  @override
  Future<bool> call(String phone) async {
    dialed.add(phone);
    return true;
  }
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
  PoolingRepository? pooling,
  Dialer? dialer,
  DateTime? now,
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
    poolingRepositoryProvider.overrideWithValue(pooling ?? FakePooling()),
    dialerProvider.overrideWithValue(dialer ?? FakeDialer()),
    if (now != null) clockProvider.overrideWithValue(() => now),
  ], retry: (_, _) => null);
  addTearDown(container.dispose);
  await tester.binding.setSurfaceSize(const Size(480, 1400));
  addTearDown(() => tester.binding.setSurfaceSize(null));
  await tester.pumpWidget(
      UncontrolledProviderScope(container: container, child: const MandiMitraApp()));
  await tester.pumpAndSettle();
  return container;
}

/// Loads the bundled Noto fonts so text is measured with real (Telugu) shaping.
Future<void> loadAppFonts() async {
  const files = {
    'NotoSans': ['Regular', 'Medium', 'SemiBold', 'Bold'],
    'NotoSansTelugu': ['Regular', 'Medium', 'SemiBold', 'Bold'],
  };
  for (final e in files.entries) {
    final loader = FontLoader(e.key);
    for (final w in e.value) {
      final bytes = File('assets/fonts/${e.key}-$w.ttf').readAsBytesSync();
      loader.addFont(Future.value(ByteData.view(bytes.buffer)));
    }
    await loader.load();
  }
}

abstract final class SignInCancelledForTest {
  static Object make() => SignInCancelled();
}
