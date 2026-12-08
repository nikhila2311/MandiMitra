import 'dart:io';
import 'dart:math' as math;

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:mandimitra/features/alerts/alert_logic.dart';
import 'package:mandimitra/features/alerts/alert_models.dart';
import 'package:mandimitra/features/alerts/notification_texts.dart';
import 'package:mandimitra/features/mandi_status/status_logic.dart';
import 'package:mandimitra/features/mandi_status/status_models.dart';
import 'package:mandimitra/features/mandi_status/status_providers.dart';
import 'package:mandimitra/features/mandi_status/status_repository.dart';
import 'package:mandimitra/features/profile/location_service.dart';
import 'package:mandimitra/l10n/app_localizations.dart';
import 'package:material_ui/material_ui.dart';
import 'package:supabase_flutter/supabase_flutter.dart' show PostgrestException;

import 'helpers.dart';

final en = lookupAppLocalizations(const Locale('en'));
final te = lookupAppLocalizations(const Locale('te'));

double _lum(Color c) {
  double ch(double v) => v <= 0.03928 ? v / 12.92 : math.pow((v + 0.055) / 1.055, 2.4).toDouble();
  return 0.2126 * ch(c.r) + 0.7152 * ch(c.g) + 0.0722 * ch(c.b);
}

double contrast(Color a, Color b) {
  final x = _lum(a), y = _lum(b);
  return (math.max(x, y) + 0.05) / (math.min(x, y) + 0.05);
}

class _CountingLocation implements LocationService {
  int calls = 0;
  @override
  Future<LocationResult> current() async {
    calls++;
    return const LocationResult(LocationOutcome.ok, lat: 17.0, lng: 81.0); // far from the mandi
  }
}

void main() {
  setUpAll(() async {
    await initializeDateFormatting('en');
    await initializeDateFormatting('te');
  });

  group('formatting', () {
    test('unloading wait in h / min', () {
      expect(formatWait(en, 0), '0 min');
      expect(formatWait(en, 45), '45 min');
      expect(formatWait(en, 60), '1 h');
      expect(formatWait(en, 135), '2 h 15 min');
      expect(formatWait(te, 135), '2 గం 15 ని');
      expect(formatWait(te, 120), '2 గం');
    });

    test('"15 min ago"', () {
      final now = DateTime.utc(2026, 12, 7, 10);
      expect(formatAgo(en, now, now.subtract(const Duration(seconds: 30))), 'just now');
      expect(formatAgo(en, now, now.subtract(const Duration(minutes: 15))), '15 min ago');
      expect(formatAgo(en, now, now.subtract(const Duration(minutes: 65))), '1 h 5 min ago');
      expect(formatAgo(te, now, now.subtract(const Duration(minutes: 15))), '15 ని క్రితం');
      expect(formatAgo(te, now, now), 'ఇప్పుడే');
    });

    test('status line and list badge', () {
      final now = DateTime.utc(2026, 12, 7, 10);
      final s = MandiStatus(
          mandiId: 1, live: true, reportCount: 3, newestAt: now.subtract(const Duration(minutes: 20)),
          unloadWaitMin: 120, crowd: CrowdLevel.high);
      expect(badgeText(en, s, now), 'Busy · ~2 h wait · 20 min ago');
      expect(badgeText(te, s, now), 'రద్దీ · ~2 గం నిరీక్షణ · 20 ని క్రితం');
      final noWait = MandiStatus(mandiId: 1, live: true, reportCount: 1, newestAt: now, crowd: CrowdLevel.low);
      expect(badgeText(en, noWait, now), 'Not busy · just now');
      expect(en.statusBasedOn(1, 'just now'), 'Based on 1 report · newest just now');
      expect(en.statusBasedOn(3, '15 min ago'), 'Based on 3 reports · newest 15 min ago');
      final r = MandiReport(id: 1, createdAt: now, crowd: CrowdLevel.veryHigh, marketOpen: false,
          unloadWaitMin: 90, vehiclesWaiting: 40, buyersActive: 5);
      expect(reportValues(en, r), 'Very high crowd · 1 h 30 min wait · 40 vehicles · 5 buyers · Market closed');
    });

    test('4-hour cut-off also applies to a saved copy', () {
      final now = DateTime.utc(2026, 12, 7, 10);
      MandiStatus at(Duration age) =>
          MandiStatus(mandiId: 1, live: true, reportCount: 1, newestAt: now.subtract(age), crowd: CrowdLevel.low);
      expect(isFresh(at(const Duration(hours: 3, minutes: 59)), now), isTrue);
      expect(isFresh(at(const Duration(hours: 4)), now), isFalse);
      expect(isFresh(const MandiStatus(mandiId: 1), now), isFalse);
    });

    test('crowd colours have >= 4.5:1 contrast', () {
      for (final c in [...CrowdLevel.values, null]) {
        final s = crowdStyle(c);
        expect(contrast(s.fg, s.bg), greaterThanOrEqualTo(4.5), reason: '$c');
      }
    });
  });

  group('form', () {
    test('wait goes in 15-min steps, Not sure <-> 0, capped at 12 h', () {
      expect(stepUp(null, kWaitStep, kWaitMax), 15);
      expect(stepUp(15, kWaitStep, kWaitMax), 30);
      expect(stepUp(715, kWaitStep, kWaitMax), 720);
      expect(stepUp(720, kWaitStep, kWaitMax), 720);
      expect(stepDown(30, kWaitStep), 15);
      expect(stepDown(15, kWaitStep), 0);
      expect(stepDown(0, kWaitStep), isNull);
      expect(stepDown(null, kWaitStep), isNull);
      expect(stepUp(null, kVehiclesStep, kVehiclesMax), 5);
      expect(stepUp(500, kVehiclesStep, kVehiclesMax), 500);
      expect(stepUp(199, kBuyersStep, kBuyersMax), 200);
    });

    test('validation: crowd required, note <= 140', () {
      expect(validateDraft(const ReportDraft()), DraftProblem.needCrowd);
      expect(validateDraft(const ReportDraft(crowd: CrowdLevel.low)), isNull);
      expect(validateDraft(ReportDraft(crowd: CrowdLevel.low, note: 'x' * 141)), DraftProblem.noteTooLong);
      expect(validateDraft(ReportDraft(crowd: CrowdLevel.low, note: ' ${'x' * 140} ')), isNull);
      expect(validateTip(en, ' ab  '), en.tipTooShort);
      expect(validateTip(en, 'Gate 2'), isNull);
    });
  });

  group('refusals -> friendly text', () {
    StatusException map(String msg) => mapStatusError(PostgrestException(message: msg, code: 'P0001')) as StatusException;

    test('server codes', () {
      final far = map('too_far: 3300 m away, limit 2000 m');
      expect((far.code, far.meters), (StatusErrorCode.tooFar, 3300));
      final soon = map('too_soon: wait 12 min');
      expect((soon.code, soon.minutes), (StatusErrorCode.tooSoon, 12));
      expect(map('daily_limit: at most 10 reports a day').code, StatusErrorCode.dailyLimit);
      expect(map('mandi_unverified: x').code, StatusErrorCode.mandiUnverified);
      expect(map('bad_words: please write politely').code, StatusErrorCode.badWords);
      expect(map('post_limit: at most 3 tips a day').code, StatusErrorCode.postLimit);
      expect(map('own_report: x').code, StatusErrorCode.ownReport);
      expect(map('report_expired: x').code, StatusErrorCode.reportExpired);
      final other = PostgrestException(message: 'permission denied for table x');
      expect(mapStatusError(other), same(other));
      const net = SocketException('Failed host lookup: x.supabase.co');
      expect(mapStatusError(net), same(net));
    });

    test('texts (en + te)', () {
      expect(statusErrorText(en, const StatusException(StatusErrorCode.tooFar, meters: 3300)),
          "You're about 3.3 km away. You can report only when you're at the mandi (within 2 km).");
      expect(statusErrorText(en, const StatusException(StatusErrorCode.tooFar)),
          "You can report only when you're at the mandi (within 2 km).");
      expect(statusErrorText(en, const StatusException(StatusErrorCode.tooSoon, minutes: 12)),
          'You reported here a short while ago. You can report again in 12 min.');
      expect(statusErrorText(en, const StatusException(StatusErrorCode.dailyLimit)), en.errDailyLimit);
      expect(statusErrorText(en, const StatusException(StatusErrorCode.mandiUnverified)), en.errMandiUnverified);
      expect(statusErrorText(en, const StatusException(StatusErrorCode.locationDenied)), en.errLocationDenied);
      expect(statusErrorText(en, const SocketException('offline')), en.errOfflineReport);
      expect(statusErrorText(en, const SocketException('offline'), post: true), en.errOfflinePost);
      expect(statusErrorText(te, const StatusException(StatusErrorCode.tooFar, meters: 3300)), contains('3.3 కి.మీ.'));
      expect(statusErrorText(te, const StatusException(StatusErrorCode.tooSoon, minutes: 12)), contains('12 నిమిషాల'));
      for (final c in StatusErrorCode.values) {
        expect(statusErrorText(te, StatusException(c)), isNot(statusErrorText(en, StatusException(c))), reason: '$c');
      }
    });
  });

  group('privacy', () {
    test('models carry no reporter identity or GPS', () {
      final s = MandiStatus.fromJson({'mandi_id': 1, 'status': 'live', 'report_count': 2, 'user_id': 'x'});
      final r = MandiReport.fromJson({
        'id': 1, 'created_at': '2026-12-07T10:00:00Z', 'crowd_level': 'low', 'market_open': true,
        'user_id': 'x', 'reporter_lat': 16.3, 'reporter_lng': 80.4,
      });
      final p = MandiPost.fromJson({'id': 1, 'created_at': '2026-12-07T10:00:00Z', 'text': 'hello', 'user_id': 'x'});
      for (final j in [s.toJson(), r.toJson(), p.toJson()]) {
        expect(j.keys, isNot(anyOf(contains('user_id'), contains('reporter_lat'), contains('reporter_lng'),
            contains('distance_m'), contains('name'))));
      }
    });
  });

  group('mandi_busy notification', () {
    test('deep link, channel, inbox text en + te', () {
      expect(targetFor('mandi_busy', {'mandi_id': '7', 'trip_id': '3'}).location, '/mandis/mandi/7');
      expect(targetFor('mandi_busy', const {}), isA<InboxTarget>());
      expect(channelFor('mandi_busy'), 'mandi_status');
      final n = AppNotification(
        id: 1, type: 'mandi_busy', createdAt: DateTime.utc(2026, 12, 7),
        data: const {'mandi_id': 7, 'mandi_name': 'Guntur', 'unload_wait_min': 135, 'vehicles_waiting': 40,
            'travel_date': '2026-12-08'},
      );
      expect(notificationText(en, n, 'en'),
          ('Guntur is busy', "About 2 h 15 min unloading wait now (~40 vehicles). Your trip is on Dec 8. Based on farmers' reports."));
      final (tt, tb) = notificationText(te, n, 'te');
      expect(tt, 'Guntur మండీలో రద్దీ');
      expect(tb, contains('2 గం 15 ని'));
      expect(tb, contains('(~40 వాహనాలు)'));
    });

    test('pref round-trips and defaults on', () {
      expect(const NotificationPrefs().mandiBusy, isTrue);
      expect(NotificationPrefs.fromJson(const {}).mandiBusy, isTrue);
      final off = const NotificationPrefs().withKind(PrefKind.mandiBusy, false);
      expect(off.toDb()['mandi_busy'], isFalse);
      expect(NotificationPrefs.fromJson(off.toDb()), off);
    });
  });

  group('debug-only "pretend I am at this mandi"', () {
    const place = MandiPlace(id: 1, name: 'Guntur', lat: 16.30, lng: 80.44, geocodeStatus: 'ok');

    ProviderContainer container(bool debugTools, LocationService gps) => ProviderContainer(overrides: [
          debugToolsProvider.overrideWithValue(debugTools),
          locationServiceProvider.overrideWithValue(gps),
          mandiStatusRepositoryProvider.overrideWithValue(FakeMandiStatus(places: {1: place})),
        ]);

    test('as in a release build (debug tools off): switch cannot turn on, real GPS is used', () async {
      final gps = _CountingLocation();
      final c = container(false, gps);
      addTearDown(c.dispose);
      c.read(pretendAtMandiProvider.notifier).set(true);
      expect(c.read(pretendAtMandiProvider), isFalse);
      final p = Provider((ref) => ref);
      final r = await locateFor(c.read(p), place);
      expect((r.lat, gps.calls), (17.0, 1));
    });

    test('debug build: switch on -> the mandi position, GPS not asked', () async {
      final gps = _CountingLocation();
      final c = container(true, gps);
      addTearDown(c.dispose);
      c.read(pretendAtMandiProvider.notifier).set(true);
      final p = Provider((ref) => ref);
      final r = await locateFor(c.read(p), place);
      expect((r.lat, r.lng, gps.calls), (16.30, 80.44, 0));
      // an unverified mandi never gets a pretend position
      final r2 = await locateFor(c.read(p), const MandiPlace(id: 2, name: 'X', lat: 1, lng: 1, geocodeStatus: 'needs_review'));
      expect(gps.calls, 1);
      expect(r2.lat, 17.0);
    });

    test('every use in lib/ is behind the compile-time kDebugMode (removed from release builds)', () {
      final uses = <String>[];
      for (final f in Directory('lib').listSync(recursive: true).whereType<File>().where((f) => f.path.endsWith('.dart'))) {
        final lines = f.readAsLinesSync();
        for (final (i, line) in lines.indexed) {
          if (line.trimLeft().startsWith('//') || line.trimLeft().startsWith('///')) continue;
          final usesSwitch = line.contains('_DebugPretendSwitch()') && !line.contains('const _DebugPretendSwitch();');
          final usesPretend = line.contains('read(pretendAtMandiProvider)') ||
              (line.contains('pretendAtMandiProvider') && line.contains('&&'));
          if (usesSwitch || usesPretend) {
            uses.add('${f.path}:${i + 1}');
            expect(line, contains('kDebugMode &&'), reason: '${f.path}:${i + 1} must be guarded by kDebugMode');
          }
        }
      }
      // the section's switch + the location override
      expect(uses.length, greaterThanOrEqualTo(2), reason: uses.join('\n'));
    });
  });
}
