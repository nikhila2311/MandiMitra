import 'dart:async';
import 'dart:io';

import 'package:flutter/services.dart' show ByteData, FontLoader;

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mandimitra/app.dart';
import 'package:mandimitra/core/connectivity.dart';
import 'package:mandimitra/core/locale.dart';
import 'package:mandimitra/features/alerts/alert_models.dart';
import 'package:mandimitra/features/alerts/alerts_repository.dart';
import 'package:mandimitra/features/alerts/push_service.dart';
import 'package:mandimitra/features/auth/auth_repository.dart';
import 'package:mandimitra/features/auth/session.dart';
import 'package:mandimitra/features/compare/compare_logic.dart';
import 'package:mandimitra/features/compare/compare_repository.dart';
import 'package:mandimitra/features/forecast/forecast_logic.dart';
import 'package:mandimitra/features/forecast/forecast_repository.dart';
import 'package:mandimitra/features/mandi_status/status_models.dart';
import 'package:mandimitra/features/mandi_status/status_providers.dart';
import 'package:mandimitra/features/mandi_status/status_repository.dart';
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
import 'package:mandimitra/core/permission_rationale.dart';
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

  int deleteCalls = 0;
  Object? deleteError;

  @override
  Future<void> deleteAccount() async {
    deleteCalls++;
    if (deleteError != null) throw deleteError!;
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
  AlertsRepository? alerts,
  PushService? push,
  Connectivity? connectivity,
  MandiStatusRepository? status,
  DateTime? now,
  Map<String, Object> prefs = const {'language': 'en'},
  List<Override> overrides = const [],
  bool realPermissionExplainer = false,
}) async {
  // first-run welcome already seen unless a test says otherwise
  SharedPreferences.setMockInitialValues({'welcome_done': true, ...prefs});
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
    alertsRepositoryProvider.overrideWithValue(alerts ?? FakeAlerts()),
    pushServiceProvider.overrideWithValue(push ?? FakePush()),
    reconnectIntervalProvider.overrideWithValue(null), // tests call checkConnection() themselves
    mandiStatusRepositoryProvider.overrideWithValue(status ?? FakeMandiStatus()),
    statusRefreshIntervalProvider.overrideWithValue(null),
    // Module 11 "why we ask" dialog: accepted unless a test checks the dialog itself
    if (!realPermissionExplainer) permissionExplainerProvider.overrideWithValue((_) async => true),
    if (now != null) clockProvider.overrideWithValue(() => now),
    ...overrides,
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

/// In-memory Module 9 tables (010_alerts.sql rules: last-write-wins, 10-rule limit,
/// read_at only). [failWith] = offline.
class FakeAlerts implements AlertsRepository {
  final rules = <String, AlertRule>{};
  NotificationPrefs? prefs;
  final savedPrefs = <NotificationPrefs>[];
  List<AppNotification> inbox = [];
  final readCalls = <List<int>>[];
  final tokens = <String, String>{}; // token -> user (register_device_token)
  final tokenCalls = <String>[];
  Object? failWith;
  int fetchInboxCalls = 0;
  final changeCtrl = StreamController<void>.broadcast();
  String userId = 'u1';

  void _check() {
    if (failWith != null) throw failWith!;
  }

  @override
  Future<List<AlertRule>> fetchRules(String userId) async {
    _check();
    return rules.values.where((r) => r.userId == userId).toList();
  }

  @override
  Future<AlertRule?> upsertRule(AlertRule r) async {
    _check();
    final old = rules[r.id];
    if (old == null && rules.values.where((x) => x.userId == r.userId).length >= 10) {
      throw const RuleLimitException();
    }
    if (old != null && r.updatedAt.isBefore(old.updatedAt)) return null;
    return rules[r.id] = r.copyWith(synced: true);
  }

  @override
  Future<void> deleteRule(String id) async {
    _check();
    rules.remove(id);
  }

  @override
  Future<NotificationPrefs?> fetchPrefs(String userId) async {
    _check();
    return prefs;
  }

  @override
  Future<void> savePrefs(String userId, NotificationPrefs p) async {
    _check();
    savedPrefs.add(p);
    prefs = p;
  }

  @override
  Future<List<AppNotification>> fetchInbox(String userId, {int limit = 100}) async {
    fetchInboxCalls++;
    _check();
    return [...inbox]..sort((a, b) => b.createdAt.compareTo(a.createdAt));
  }

  @override
  Future<void> markRead(List<int> ids, DateTime at) async {
    _check();
    readCalls.add(ids);
    inbox = [for (final n in inbox) ids.contains(n.id) ? n.markedRead(at) : n];
  }

  @override
  Future<void> registerToken(String token, {required String platform, String? appVersion}) async {
    _check();
    tokenCalls.add('register $token');
    tokens[token] = userId;
  }

  @override
  Future<void> deleteToken(String token) async {
    _check();
    tokenCalls.add('delete $token');
    tokens.remove(token);
  }

  @override
  Stream<void> inboxChanges(String userId) => changeCtrl.stream;
}

/// Fake FCM + local notifications. [initial] = the push that cold-started the app.
class FakePush implements PushService {
  FakePush({this.perm = PushPermission.notDetermined, this.answer = PushPermission.granted, this.initial, this.tokenValue = 'fcm-token-1'});
  PushPermission perm;

  /// What the user taps in the Android 13 dialog.
  PushPermission answer;
  Map<String, String>? initial;
  String? tokenValue;
  int requests = 0;
  int deletes = 0;
  final shown = <(ForegroundPush, String)>[];
  final channels = <ChannelNames>[];
  final tapCtrl = StreamController<Map<String, String>>.broadcast();
  final fgCtrl = StreamController<ForegroundPush>.broadcast();
  final refreshCtrl = StreamController<String>.broadcast();

  @override
  Future<void> init(ChannelNames c) async => channels.add(c);
  @override
  Future<PushPermission> permission() async => perm;
  @override
  Future<PushPermission> requestPermission() async {
    requests++;
    return perm = answer;
  }

  @override
  Future<String?> token() async => tokenValue;
  @override
  Stream<String> get tokenRefresh => refreshCtrl.stream;
  @override
  Future<void> deleteToken() async {
    deletes++;
    tokenValue = null;
  }

  @override
  Future<Map<String, String>?> initialTap() async {
    final i = initial;
    initial = null;
    return i;
  }

  @override
  Stream<Map<String, String>> get taps => tapCtrl.stream;
  @override
  Stream<ForegroundPush> get foreground => fgCtrl.stream;
  @override
  Future<void> showLocal(ForegroundPush p, {required String channel}) async => shown.add((p, channel));
  @override
  Future<String?> appVersion() async => '1.0.0+1';
}

/// In-memory 012 backend (live status, reports, votes, tips). [failWith] = offline;
/// [refuse] makes the next write throw (e.g. StatusException(tooSoon)).
/// [ping] simulates a Realtime change on mandi_activity.
class FakeMandiStatus implements MandiStatusRepository {
  FakeMandiStatus({Map<int, MandiStatus>? statuses, Map<int, List<MandiReport>>? reports,
      Map<int, List<MandiPost>>? posts, Map<int, MandiPlace>? places})
      : statuses = statuses ?? {},
        reportsBy = reports ?? {},
        postsBy = posts ?? {},
        places = places ?? {};
  Map<int, MandiStatus> statuses;
  Map<int, List<MandiReport>> reportsBy;
  Map<int, List<MandiPost>> postsBy;
  Map<int, MandiPlace> places;
  Object? failWith;
  Object? refuse;
  final statusCalls = <int>[];
  final manyCalls = <List<int>>[];
  final submitted = <(int, double, double, ReportDraft)>[];
  final votes = <(int, bool, double, double)>[];
  final created = <(int, String, String?)>[];
  final flags = <(int, FlagReason)>[];
  final deleted = <int>[];
  final activityCtrl = StreamController<int>.broadcast();

  void ping(int mandiId) => activityCtrl.add(mandiId);

  void _check() {
    if (failWith != null) throw failWith!;
  }

  void _write() {
    _check();
    final r = refuse;
    if (r != null) {
      refuse = null;
      throw r;
    }
  }

  @override
  Future<MandiStatus> status(int mandiId) async {
    statusCalls.add(mandiId);
    _check();
    return statuses[mandiId] ?? MandiStatus(mandiId: mandiId);
  }

  @override
  Future<Map<int, MandiStatus>> statusMany(List<int> mandiIds) async {
    manyCalls.add(mandiIds);
    _check();
    return {for (final id in mandiIds) if (statuses[id]?.live ?? false) id: statuses[id]!};
  }

  @override
  Future<List<MandiReport>> reports(int mandiId) async {
    _check();
    return reportsBy[mandiId] ?? const [];
  }

  @override
  Future<List<MandiPost>> posts(int mandiId) async {
    _check();
    return postsBy[mandiId] ?? const [];
  }

  @override
  Future<MandiPlace?> place(int mandiId) async {
    _check();
    return places[mandiId];
  }

  @override
  Future<void> submitReport(int mandiId, double lat, double lng, ReportDraft d) async {
    _write();
    submitted.add((mandiId, lat, lng, d));
  }

  @override
  Future<void> vote(int reportId, bool stillTrue, double lat, double lng) async {
    _write();
    votes.add((reportId, stillTrue, lat, lng));
  }

  @override
  Future<void> createPost(int mandiId, String text, String? crop) async {
    _write();
    created.add((mandiId, text.trim(), crop));
  }

  @override
  Future<void> deletePost(int postId) async {
    _write();
    deleted.add(postId);
    postsBy = {for (final e in postsBy.entries) e.key: e.value.where((p) => p.id != postId).toList()};
  }

  int flagsToHide = 3;
  final _flagCount = <int, int>{};
  @override
  Future<bool> flagPost(int postId, FlagReason reason) async {
    _write();
    flags.add((postId, reason));
    final n = _flagCount[postId] = (_flagCount[postId] ?? 0) + 1;
    if (n >= flagsToHide) {
      postsBy = {for (final e in postsBy.entries) e.key: e.value.where((p) => p.id != postId).toList()};
      return true;
    }
    return false;
  }

  @override
  Stream<int> activity({int? mandiId}) =>
      activityCtrl.stream.where((id) => mandiId == null || id == mandiId);
}
