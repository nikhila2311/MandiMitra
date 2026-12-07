import 'dart:async';
import 'dart:io';

import 'package:flutter/services.dart' show ByteData, FontLoader;

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mandimitra/app.dart';
import 'package:mandimitra/core/connectivity.dart';
import 'package:mandimitra/core/locale.dart';
import 'package:mandimitra/features/auth/auth_repository.dart';
import 'package:mandimitra/features/auth/session.dart';
import 'package:mandimitra/features/compare/compare_logic.dart';
import 'package:mandimitra/features/compare/compare_repository.dart';
import 'package:mandimitra/features/forecast/forecast_logic.dart';
import 'package:mandimitra/features/forecast/forecast_repository.dart';
import 'package:mandimitra/features/pooling/pooling_models.dart';
import 'package:mandimitra/features/pooling/pooling_providers.dart';
import 'package:mandimitra/features/pooling/pooling_repository.dart';
import 'package:mandimitra/features/prices/price_models.dart';
import 'package:mandimitra/features/prices/price_repository.dart';
import 'package:mandimitra/features/profile/location_service.dart';
import 'package:mandimitra/features/profile/profile.dart';
import 'package:mandimitra/features/profile/profile_repository.dart';
import 'package:mandimitra/features/sales/sale.dart';
import 'package:mandimitra/features/sales/sales_repository.dart';
import 'package:mandimitra/features/sales/sales_widgets.dart';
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

  /// Set to simulate being offline.
  Object? failWith;
  void _check() {
    if (failWith != null) throw failWith!;
  }

  @override
  Future<Profile?> fetch(String userId) async {
    _check();
    return rows[userId];
  }

  @override
  Future<void> upsert(Profile p) async {
    _check();
    rows[p.id] = p;
  }
  final savedVarieties = <Map<String, String?>>[];
  @override
  Future<void> saveCropVarieties(String userId, Map<String, String?> v) async {
    _check();
    savedVarieties.add(v);
    final p = rows[userId];
    if (p != null) rows[userId] = p.copyWith(cropVarieties: v);
  }

  final savedCosts = <Map<String, Object?>>[];
  @override
  Future<void> saveCostOverrides(String userId, Map<String, Object?> o) async {
    _check();
    savedCosts.add(o);
    final p = rows[userId];
    if (p != null) rows[userId] = p.copyWith(costOverrides: o);
  }
}

class FakeConnectivity implements Connectivity {
  FakeConnectivity({this.online = true});
  bool online;
  @override
  Future<bool> isOnline() async => online;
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

  Object? mandisFailWith;
  int mandisCalls = 0;
  @override
  Future<List<Mandi>> mandis() async {
    mandisCalls++;
    if (mandisFailWith != null) throw mandisFailWith!;
    return mandisValue;
  }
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

/// In-memory price backend. Set [failWith] to simulate being offline.
class FakePrices implements PriceRepository {
  FakePrices({List<PriceRow>? rows, Map<String, List<VarietyCount>>? varieties, List<HistoryPoint>? history})
      : rows = rows ?? const [],
        varietiesByCrop = varieties ?? const {},
        historyPoints = history ?? const [];
  List<PriceRow> rows;
  Map<String, List<VarietyCount>> varietiesByCrop;
  List<HistoryPoint> historyPoints;
  Object? failWith;
  final nearbyCalls = <(String, String?, double)>[];

  void _check() {
    if (failWith != null) throw failWith!;
  }

  @override
  Future<List<PriceRow>> nearby({required String crop, String? variety, double? lat, double? lng,
      double radiusKm = 150, int limit = 50}) async {
    nearbyCalls.add((crop, variety, radiusKm));
    _check();
    // like the database: unverified mandis (distance null) are always returned
    return rows
        .where((r) => r.crop == crop && (variety == null || r.variety == variety))
        .where((r) => r.distanceKm == null || r.distanceKm! <= radiusKm)
        .toList();
  }

  @override
  Future<List<VarietyCount>> varieties({required String crop, double? lat, double? lng, double radiusKm = 150}) async {
    _check();
    return varietiesByCrop[crop] ?? const [];
  }

  @override
  Future<List<HistoryPoint>> history({required int mandiId, required String crop, String? variety, int days = 30}) async {
    _check();
    return historyPoints;
  }

  @override
  Future<List<PriceRow>> mandiLatest(int mandiId) async {
    _check();
    return rows.where((r) => r.mandiId == mandiId).toList();
  }
}

/// In-memory forecast_for. [byKey] 'mandiId|crop|variety' -> rows; anything else
/// returns 4 rows with no forecast (tier none). [failWith] = offline.
class FakeForecasts implements ForecastRepository {
  FakeForecasts([Map<String, List<HorizonForecast>>? byKey, Map<String, DateTime>? lastMadeOn])
      : byKey = byKey ?? {},
        lastMadeOn = lastMadeOn ?? {};
  Map<String, List<HorizonForecast>> byKey;

  /// 'mandiId|crop|variety' -> newest forecast ever made (for "out of date").
  Map<String, DateTime> lastMadeOn;
  final lastDateCalls = <String>[];
  Object? failWith;
  final calls = <String>[];

  @override
  Future<List<HorizonForecast>> forecastFor({required int mandiId, required String crop, required String variety}) async {
    final k = '$mandiId|$crop|$variety';
    calls.add(k);
    if (failWith != null) throw failWith!;
    return byKey[k] ?? [for (final h in const [1, 3, 5, 7]) HorizonForecast(horizonDays: h)];
  }

  @override
  Future<DateTime?> lastForecastDate({required int mandiId, required String crop, required String variety}) async {
    final k = '$mandiId|$crop|$variety';
    lastDateCalls.add(k);
    if (failWith != null) throw failWith!;
    return lastMadeOn[k];
  }
}

/// A published forecast row (metrics included).
HorizonForecast forecastRow({
  required int h,
  required double low,
  required double mid,
  required double high,
  double last = 2000,
  ForecastTier tier = ForecastTier.direction,
  DateTime? madeOn,
  double mae = 53,
  double coverage = 0.86,
}) =>
    HorizonForecast(
      horizonDays: h, madeOn: madeOn ?? DateTime(2026, 12, 6), low: low, mid: mid, high: high,
      lastPrice: last, lastPriceDate: madeOn ?? DateTime(2026, 12, 6), tier: tier, modelVersion: 'test',
      n: 1000, maeModel: mae, maeBaseline: mae * 1.07, improvementPct: 7, hitRate: 0.6, coverage: coverage,
      avgWidthPct: 6, metricsTier: tier,
    );

const testVehicles = [
  VehicleType(code: 'tractor_trolley', nameEn: 'Tractor with trolley', nameTe: 'ట్రాక్టర్ ట్రాలీ',
      capacityQ: 40, ratePerKm: 35, minCharge: 1500, avgSpeedKmh: 30),
  VehicleType(code: 'lorry_10w', nameEn: '10-wheel lorry', nameTe: '10 చక్రాల లారీ',
      capacityQ: 160, ratePerKm: 60, minCharge: 5000, avgSpeedKmh: 50),
];

class FakeCompare implements CompareRepository {
  FakeCompare({List<Candidate>? candidates, this.road = const {}, this.noRecentRows = const [],
      this.defaults = const CostSettings(commissionPct: 1, marketFeePct: 1, hamaliPerQ: 15, weighingPerQ: 3, miscPerQ: 5),
      this.vehicleList = testVehicles})
      : candidateRows = candidates ?? const [];
  List<Candidate> candidateRows;
  Map<int, RoadDistance> road;
  List<NoRecentPrice> noRecentRows;
  CostSettings defaults;
  List<VehicleType> vehicleList;
  Object? failWith;
  Object? roadFailWith;
  final candidateCalls = <(String, String?, double, double)>[];
  final radiusCalls = <double>[];
  final roadCalls = <List<int>>[];

  void _check() {
    if (failWith != null) throw failWith!;
  }

  @override
  Future<List<Candidate>> candidates({required double lat, required double lng, required String crop,
      String? variety, double radiusKm = 200, int max = 10}) async {
    candidateCalls.add((crop, variety, lat, lng));
    radiusCalls.add(radiusKm);
    _check();
    return candidateRows
        .where((c) => variety == null || c.variety == variety)
        .where((c) => c.straightKm <= radiusKm)
        .toList();
  }

  @override
  Future<List<NoRecentPrice>> noRecent({required double lat, required double lng, required String crop,
      String? variety, double radiusKm = 200}) async {
    _check();
    return noRecentRows;
  }

  @override
  Future<List<RoadDistance>> roadDistances({required double lat, required double lng, required List<int> mandiIds}) async {
    roadCalls.add(mandiIds);
    _check();
    if (roadFailWith != null) throw roadFailWith!;
    return [for (final id in mandiIds) road[id] ?? RoadDistance(mandiId: id)];
  }

  @override
  Future<CostSettings> costDefaults({required String state, required String crop}) async {
    _check();
    return defaults;
  }

  @override
  Future<List<VehicleType>> vehicles() async {
    _check();
    return vehicleList;
  }
}

PriceRow priceRow({
  int mandiId = 1,
  String mandi = 'Guntur',
  String district = 'Guntur',
  String crop = 'red_chilli',
  String variety = 'Red',
  String grade = 'FAQ',
  required DateTime date,
  double modal = 27500,
  double? min = 27000,
  double? max = 28000,
  double? km = 2,
}) =>
    PriceRow(
      mandiId: mandiId, mandiName: mandi, district: district, state: 'Andhra Pradesh',
      lat: km == null ? null : 16.3, lng: km == null ? null : 80.4, locationVerified: km != null,
      crop: crop, variety: variety, grade: grade, arrivalDate: date,
      minPrice: min, maxPrice: max, modalPrice: modal, distanceKm: km,
    );

/// In-memory `sales` table with the 008 last-write-wins trigger. [failWith] = offline.
class FakeSales implements SalesRepository {
  final rows = <String, Sale>{};
  Object? failWith;
  int upserts = 0;
  void _check() {
    if (failWith != null) throw failWith!;
  }

  @override
  Future<List<Sale>> fetchAll(String userId) async {
    _check();
    return rows.values.where((s) => s.userId == userId).toList();
  }

  @override
  Future<Sale?> fetchOne(String id) async {
    _check();
    return rows[id];
  }

  @override
  Future<Sale?> upsert(Sale s) async {
    _check();
    upserts++;
    final old = rows[s.id];
    if (old != null && s.updatedAt.isBefore(old.updatedAt)) return null; // older edit ignored
    return rows[s.id] = Sale.fromJson({...s.toDb(), 'mandi_name': s.mandiName, 'synced': true});
  }

  @override
  Future<void> delete(String id) async {
    _check();
    rows.remove(id);
  }
}

class FakeSharer implements Sharer {
  final shared = <String>[];
  @override
  Future<void> share(String text) async => shared.add(text);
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
  PriceRepository? prices,
  CompareRepository? compare,
  ForecastRepository? forecasts,
  SalesRepository? sales,
  Sharer? sharer,
  Connectivity? connectivity,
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
    priceRepositoryProvider.overrideWithValue(prices ?? FakePrices()),
    compareRepositoryProvider.overrideWithValue(compare ?? FakeCompare()),
    forecastRepositoryProvider.overrideWithValue(forecasts ?? FakeForecasts()),
    connectivityProvider.overrideWithValue(connectivity ?? FakeConnectivity()),
    salesRepositoryProvider.overrideWithValue(sales ?? FakeSales()),
    sharerProvider.overrideWithValue(sharer ?? FakeSharer()),
    reconnectIntervalProvider.overrideWithValue(null), // tests call checkConnection() themselves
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
