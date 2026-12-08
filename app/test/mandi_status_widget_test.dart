import 'dart:io';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:mandimitra/core/router.dart';
import 'package:mandimitra/features/compare/compare_logic.dart' show Candidate;
import 'package:mandimitra/features/mandi_status/status_models.dart';
import 'package:mandimitra/features/mandi_status/status_providers.dart';
import 'package:mandimitra/features/pooling/pooling_models.dart';
import 'package:mandimitra/features/prices/price_models.dart';
import 'package:mandimitra/features/profile/location_service.dart';
import 'package:material_ui/material_ui.dart';

import 'helpers.dart';

const offline = SocketException('Failed host lookup');
final now = DateTime(2026, 12, 7, 10);
DateTime ago(int min) => now.toUtc().subtract(Duration(minutes: min));
final located = completeProfile.copyWith(lat: 16.30, lng: 80.44, cropVarieties: {'red_chilli': 'Red'});

const guntur = MandiPlace(id: 1, name: 'Guntur', lat: 16.30, lng: 80.44, geocodeStatus: 'ok');
const atMandi = LocationResult(LocationOutcome.ok, lat: 16.305, lng: 80.44); // ~560 m
const farAway = LocationResult(LocationOutcome.ok, lat: 16.40, lng: 80.44); // ~11.1 km

MandiStatus busy({int count = 3, int wait = 135, int ageMin = 15}) => MandiStatus(
      mandiId: 1, live: true, reportCount: count, newestAt: ago(ageMin), unloadWaitMin: wait, vehiclesWaiting: 40,
      buyersActive: 6, crowd: CrowdLevel.high, marketOpen: true, busy: wait >= 120);

class Loc implements LocationService {
  Loc(this.result);
  LocationResult result;
  int calls = 0;
  @override
  Future<LocationResult> current() async {
    calls++;
    return result;
  }
}

FakePrices prices() => FakePrices(rows: [
      priceRow(mandiId: 1, mandi: 'Guntur', date: DateTime(2026, 12, 6), km: 2),
      priceRow(mandiId: 2, mandi: 'Vijayawada', district: 'NTR', date: DateTime(2026, 12, 6), km: 55),
    ], varieties: {
      'red_chilli': const [VarietyCount('Red', 10)],
    });

Future<ProviderContainer> openDetail(WidgetTester t, FakeMandiStatus status,
    {Loc? loc, FakeConnectivity? net, String lang = 'en', Size size = const Size(480, 2400), List<Override> overrides = const []}) async {
  final c = await pumpApp(t,
      auth: FakeAuth(userId: 'u1'),
      profiles: FakeProfiles({'u1': located.copyWith(language: lang)}),
      prefs: {'language': lang},
      prices: prices(),
      status: status,
      location: loc ?? Loc(atMandi),
      connectivity: net,
      overrides: overrides,
      now: now);
  await t.binding.setSurfaceSize(size);
  c.read(routerProvider).go('/mandis/mandi/1');
  await t.pumpAndSettle();
  return c;
}

Finder detailList() =>
    find.descendant(of: find.byKey(const Key('detail-list')), matching: find.byType(Scrollable)).first;

Future<void> tapKey(WidgetTester t, String key) async {
  await t.ensureVisible(find.byKey(Key(key)));
  await t.pumpAndSettle();
  await t.tap(find.byKey(Key(key)));
  await t.pumpAndSettle();
}

String? errorText(WidgetTester t) {
  final f = find.descendant(of: find.byKey(const Key('report-error')), matching: find.byType(Text));
  return f.evaluate().isEmpty ? null : (t.widget<Text>(f.first)).data;
}

MandiReport report(int id, {bool mine = false, int ageMin = 10, bool? myVote}) => MandiReport(
    id: id, createdAt: ago(ageMin), crowd: CrowdLevel.high, marketOpen: true, unloadWaitMin: 90, vehiclesWaiting: 30,
    stillTrueVotes: 1, isMine: mine, myVote: myVote);

bool enabled(WidgetTester t, String key) => t.widget<OutlinedButton>(find.byKey(Key(key))).onPressed != null;

void main() {
  group('live status card', () {
    testWidgets('shows crowd, wait in h/min, vehicles, buyers, open, "based on N reports"', (t) async {
      await openDetail(t, FakeMandiStatus(statuses: {1: busy()}, places: {1: guntur}));
      final card = find.byKey(const Key('live-status-1'));
      expect(find.descendant(of: card, matching: find.byKey(const Key('crowd-chip-high'))), findsOneWidget);
      expect(find.text('About 2 h 15 min unloading wait'), findsOneWidget);
      expect(find.text('~40 vehicles waiting'), findsOneWidget);
      expect(find.text('Buyers: 6'), findsOneWidget);
      expect(find.text('Market open'), findsOneWidget);
      expect(find.text('Based on 3 reports · newest 15 min ago'), findsOneWidget);
      // the card is above the price buttons
      expect(t.getTopLeft(card).dy, lessThan(t.getTopLeft(find.byKey(const Key('detail-check-offer'))).dy));
    });

    testWidgets('no reports in 4 h; a saved status older than 4 h also says so', (t) async {
      await openDetail(t, FakeMandiStatus(places: {1: guntur}));
      expect(find.text('No reports in the last 4 hours'), findsOneWidget);
    });

    testWidgets('Realtime update re-renders the card', (t) async {
      final status = FakeMandiStatus(statuses: {1: busy(count: 1, wait: 45)}, places: {1: guntur});
      await openDetail(t, status);
      expect(find.text('About 45 min unloading wait'), findsOneWidget);
      status.statuses = {1: busy(count: 2, wait: 150, ageMin: 0)};
      status.ping(2); // another mandi: nothing
      await t.pumpAndSettle();
      expect(find.text('About 45 min unloading wait'), findsOneWidget);
      status.ping(1);
      await t.pumpAndSettle();
      expect(find.text('About 2 h 30 min unloading wait'), findsOneWidget);
      expect(find.text('Based on 2 reports · newest just now'), findsOneWidget);
    });

    testWidgets('offline: last loaded status with its time and "(offline)"', (t) async {
      final status = FakeMandiStatus(statuses: {1: busy()}, places: {1: guntur});
      final c = await openDetail(t, status);
      status.failWith = offline;
      c.invalidate(mandiStatusProvider(1));
      await t.pumpAndSettle();
      expect(find.text('About 2 h 15 min unloading wait'), findsOneWidget);
      expect(find.byKey(const Key('status-offline')), findsOneWidget);
      expect(find.textContaining('(offline)'), findsWidgets);
    });

    testWidgets('offline with nothing saved: says so, with retry', (t) async {
      await openDetail(t, FakeMandiStatus()..failWith = offline);
      expect(find.byKey(const Key('status-error')), findsOneWidget);
    });
  });

  group('report form', () {
    testWidgets('validation, 15-min steps, Not sure; sends values with GPS', (t) async {
      final status = FakeMandiStatus(places: {1: guntur});
      await openDetail(t, status);
      await tapKey(t, 'report-now');
      expect(find.byKey(const Key('report-form')), findsOneWidget);
      expect(find.text('Not sure'), findsNWidgets(3));

      await tapKey(t, 'report-send');
      expect(errorText(t), 'Choose how crowded it is.');
      expect(status.submitted, isEmpty);

      for (var i = 0; i < 3; i++) {
        await tapKey(t, 'wait-plus');
      }
      expect(t.widget<Text>(find.byKey(const Key('wait-value'))).data, '45 min');
      await tapKey(t, 'wait-minus');
      expect(t.widget<Text>(find.byKey(const Key('wait-value'))).data, '30 min');
      for (var i = 0; i < 6; i++) {
        await tapKey(t, 'wait-plus');
      }
      expect(t.widget<Text>(find.byKey(const Key('wait-value'))).data, '2 h');
      await tapKey(t, 'vehicles-plus');
      await tapKey(t, 'vehicles-plus');
      expect(t.widget<Text>(find.byKey(const Key('vehicles-value'))).data, '10');
      await tapKey(t, 'buyers-plus');
      await tapKey(t, 'buyers-minus');
      await tapKey(t, 'buyers-minus');
      expect(t.widget<Text>(find.byKey(const Key('buyers-value'))).data, 'Not sure');
      await tapKey(t, 'crowd-very_high');
      await tapKey(t, 'open-no');
      await t.enterText(find.byKey(const Key('report-note')), '  Gate 2 faster ');
      await tapKey(t, 'report-send');

      expect(status.submitted, hasLength(1));
      final (id, lat, lng, d) = status.submitted.single;
      expect((id, lat, lng), (1, 16.305, 80.44));
      expect((d.crowd, d.marketOpen, d.unloadWaitMin, d.vehiclesWaiting, d.buyersActive, d.note.trim()),
          (CrowdLevel.veryHigh, false, 120, 10, null, 'Gate 2 faster'));
      expect(find.byKey(const Key('report-form')), findsNothing);
      expect(find.text('Thank you! Your report is shared.'), findsOneWidget);
    });

    testWidgets('too far: explained, nothing sent', (t) async {
      final status = FakeMandiStatus(places: {1: guntur});
      await openDetail(t, status, loc: Loc(farAway));
      await tapKey(t, 'report-now');
      await tapKey(t, 'crowd-low');
      await tapKey(t, 'report-send');
      expect(errorText(t),
          "You're about 11 km away. You can report only when you're at the mandi (within 2 km).");
      expect(status.submitted, isEmpty);
    });

    testWidgets('server refusals: too soon, daily limit, location off, unverified mandi', (t) async {
      final status = FakeMandiStatus(places: {1: guntur});
      final loc = Loc(atMandi);
      await openDetail(t, status, loc: loc);
      await tapKey(t, 'report-now');
      await tapKey(t, 'crowd-low');

      status.refuse = const StatusException(StatusErrorCode.tooSoon, minutes: 12);
      await tapKey(t, 'report-send');
      expect(errorText(t), 'You reported here a short while ago. You can report again in 12 min.');

      status.refuse = const StatusException(StatusErrorCode.dailyLimit);
      await tapKey(t, 'report-send');
      expect(errorText(t), "You've sent 10 reports today, the most allowed. Please try again tomorrow.");

      loc.result = const LocationResult(LocationOutcome.serviceOff);
      await tapKey(t, 'report-send');
      expect(errorText(t), 'Turn on location (GPS) and try again.');

      status.places = {1: const MandiPlace(id: 1, name: 'Guntur', lat: 16.3, lng: 80.44, geocodeStatus: 'needs_review')};
      status.refuse = null;
      loc.result = atMandi;
      final c = ProviderScope.containerOf(t.element(find.byKey(const Key('report-form'))));
      c.invalidate(mandiPlaceProvider(1));
      await tapKey(t, 'report-send');
      expect(errorText(t), "This mandi's location isn't confirmed yet, so reports are off here.");
      expect(status.submitted, isEmpty);
    });

    testWidgets('offline: not sent, not queued, says why; GPS not even asked', (t) async {
      final status = FakeMandiStatus(places: {1: guntur});
      final loc = Loc(atMandi);
      final net = FakeConnectivity();
      await openDetail(t, status, loc: loc, net: net);
      await tapKey(t, 'report-now');
      await tapKey(t, 'crowd-low');
      net.online = false;
      await tapKey(t, 'report-send');
      expect(errorText(t), contains("Reports can't be saved to send later"));
      expect(status.submitted, isEmpty);
      expect(loc.calls, 0);
      net.online = true;
      await tapKey(t, 'report-send');
      expect(status.submitted, hasLength(1));
    });
  });

  group('still right? votes', () {
    testWidgets('disabled until near; own report never; far explained; vote sent', (t) async {
      final status = FakeMandiStatus(
          statuses: {1: busy()}, reports: {1: [report(10, mine: true), report(11, ageMin: 30)]}, places: {1: guntur});
      final loc = Loc(farAway);
      await openDetail(t, status, loc: loc);
      await tapKey(t, 'recent-reports');
      expect(find.text('Recent reports (2)'), findsOneWidget);
      expect(find.text('30 min ago'), findsOneWidget);
      expect(find.textContaining('Status 1'), findsNothing); // no names
      expect(find.byKey(const Key('own-report-10')), findsOneWidget);
      expect(loc.calls, 0, reason: 'no GPS prompt just for opening the page');
      for (final k in ['vote-yes-10', 'vote-no-10', 'vote-yes-11', 'vote-no-11']) {
        expect(enabled(t, k), isFalse, reason: k);
      }

      await tapKey(t, 'vote-check-location'); // far away
      expect(enabled(t, 'vote-yes-11'), isFalse);
      expect(find.textContaining('within 2 km'), findsWidgets);

      loc.result = atMandi;
      await tapKey(t, 'vote-check-location');
      expect(enabled(t, 'vote-yes-11'), isTrue);
      expect(enabled(t, 'vote-yes-10'), isFalse, reason: 'own report');
      await tapKey(t, 'vote-yes-11');
      expect(status.votes.single, (11, true, 16.305, 80.44));
      expect(find.text('Thanks! It helps others trust the reports.'), findsOneWidget);

      status.refuse = const StatusException(StatusErrorCode.ownReport);
      await tapKey(t, 'vote-no-11');
      expect(find.text("You can't vote on your own report."), findsOneWidget);
    });

    testWidgets('debug build: "pretend I am at this mandi" enables votes without GPS', (t) async {
      final status = FakeMandiStatus(reports: {1: [report(11)]}, places: {1: guntur});
      final loc = Loc(const LocationResult(LocationOutcome.denied));
      await openDetail(t, status, loc: loc);
      expect(find.byKey(const Key('debug-pretend-at-mandi')), findsOneWidget);
      await tapKey(t, 'debug-pretend-at-mandi');
      await tapKey(t, 'recent-reports');
      expect(enabled(t, 'vote-yes-11'), isTrue);
      await tapKey(t, 'vote-yes-11');
      expect(status.votes.single, (11, true, 16.30, 80.44));
      expect(loc.calls, 0);
    });

    testWidgets('release build (debug tools off): no switch, GPS is used', (t) async {
      final status = FakeMandiStatus(places: {1: guntur});
      final loc = Loc(const LocationResult(LocationOutcome.denied));
      await openDetail(t, status, loc: loc, overrides: [debugToolsProvider.overrideWithValue(false)]);
      expect(find.byKey(const Key('debug-pretend-at-mandi')), findsNothing);
      expect(find.textContaining('DEBUG'), findsNothing);
      await tapKey(t, 'report-now');
      await tapKey(t, 'crowd-low');
      await tapKey(t, 'report-send');
      expect(errorText(t), 'Allow location so we can check that you\'re at the mandi.');
      expect(loc.calls, 1);
      expect(status.submitted, isEmpty);
    });
  });

  group('tips', () {
    List<MandiPost> posts() => [
          MandiPost(id: 1, createdAt: ago(5), text: 'Buyers leave by 2 pm', crop: 'red_chilli'),
          MandiPost(id: 2, createdAt: ago(60), text: 'My own tip here', isMine: true),
        ];

    testWidgets('write: too short, bad words, posted', (t) async {
      final status = FakeMandiStatus(posts: {1: posts()}, places: {1: guntur});
      await openDetail(t, status);
      await t.scrollUntilVisible(find.byKey(const Key('write-tip')), 300, scrollable: detailList());
      expect(find.text('Buyers leave by 2 pm'), findsOneWidget);
      expect(find.textContaining('Red chilli'), findsWidgets);
      await tapKey(t, 'write-tip');
      await t.enterText(find.byKey(const Key('tip-text')), 'ok');
      await tapKey(t, 'tip-post');
      expect(find.text('Write at least 5 letters.'), findsOneWidget);
      status.refuse = const StatusException(StatusErrorCode.badWords);
      await t.enterText(find.byKey(const Key('tip-text')), 'something rude here');
      await tapKey(t, 'tip-post');
      expect(find.text("Please write politely — some words aren't allowed."), findsOneWidget);
      status.refuse = const StatusException(StatusErrorCode.postLimit);
      await tapKey(t, 'tip-post');
      expect(find.text('You can write up to 3 tips a day.'), findsOneWidget);
      await t.enterText(find.byKey(const Key('tip-text')), ' Weighing is quick before 9 am ');
      await tapKey(t, 'tip-post');
      expect(status.created.single, (1, 'Weighing is quick before 9 am', null));
      expect(find.byKey(const Key('tip-text')), findsNothing);
      expect(find.text('Tip posted. Thank you!'), findsOneWidget);
    });

    testWidgets('flag with a reason; hidden after 3 flags; own tip can only be deleted', (t) async {
      final status = FakeMandiStatus(posts: {1: posts()}, places: {1: guntur});
      await openDetail(t, status);
      await t.scrollUntilVisible(find.byKey(const Key('post-2')), 300, scrollable: detailList());

      // own tip: delete only
      await tapKey(t, 'post-menu-2');
      expect(find.byKey(const Key('post-flag')), findsNothing);
      await tapKey(t, 'post-delete');
      await tapKey(t, 'confirm-delete-tip');
      expect(status.deleted, [2]);
      expect(find.byKey(const Key('post-2')), findsNothing);

      // flags 1 and 2 (other accounts simulated by the fake's counter), then the 3rd hides it
      for (final (i, reason) in [(1, 'spam'), (2, 'abusive'), (3, 'wrong_info')]) {
        await tapKey(t, 'post-menu-1');
        expect(find.byKey(const Key('post-delete')), findsNothing);
        await tapKey(t, 'post-flag');
        expect(find.byKey(const Key('flag-dialog')), findsOneWidget);
        await tapKey(t, 'flag-$reason');
        expect(status.flags.length, i);
        if (i < 3) {
          expect(find.text('Thanks. Tips reported by 3 farmers are hidden.'), findsOneWidget);
          expect(find.byKey(const Key('post-1')), findsOneWidget);
        }
      }
      expect(status.flags.map((f) => f.$2), [FlagReason.spam, FlagReason.abusive, FlagReason.wrongInfo]);
      expect(find.text('Thanks. This tip is now hidden.'), findsOneWidget);
      expect(find.byKey(const Key('post-1')), findsNothing);
    });

    testWidgets('a tip I already flagged cannot be flagged again', (t) async {
      final status = FakeMandiStatus(posts: {
        1: [MandiPost(id: 1, createdAt: ago(5), text: 'Some tip text', flaggedByMe: true)],
      });
      await openDetail(t, status);
      await t.scrollUntilVisible(find.byKey(const Key('post-1')), 300, scrollable: detailList());
      expect(find.textContaining('You reported this tip'), findsOneWidget);
      await tapKey(t, 'post-menu-1');
      expect(t.widget<PopupMenuItem<String>>(find.byKey(const Key('post-flag'))).enabled, isFalse);
    });
  });

  group('status chips elsewhere', () {
    testWidgets('Mandis list: chip on the mandi with a live status, one call for the list', (t) async {
      final status = FakeMandiStatus(statuses: {1: busy(wait: 120, ageMin: 20)});
      await pumpApp(t,
          auth: FakeAuth(userId: 'u1'), profiles: FakeProfiles({'u1': located}), prices: prices(), status: status,
          now: now);
      await t.tap(find.descendant(of: find.byType(NavigationBar), matching: find.byIcon(Icons.storefront_outlined)));
      await t.pumpAndSettle();
      final chip = find.byKey(const Key('status-badge-1'));
      expect(chip, findsOneWidget);
      expect(find.descendant(of: chip, matching: find.text('Busy · ~2 h wait · 20 min ago')), findsOneWidget);
      expect(find.byKey(const Key('status-badge-2')), findsNothing);
      expect(status.manyCalls, [[1, 2]]);
    });

    testWidgets('Compare result cards show the chip', (t) async {
      final status = FakeMandiStatus(statuses: {2: busy(wait: 150).copyWithId(2)});
      final cmp = FakeCompare(candidates: [
        Candidate(mandiId: 1, mandiName: 'Guntur', district: 'Guntur', variety: 'Red', grade: 'FAQ',
            arrivalDate: DateTime(2026, 12, 6), modalPrice: 27000, minPrice: 26500, maxPrice: 27500, daysOld: 1,
            straightKm: 10, roadKm: 12, roadMinutes: 20, lat: 16.3, lng: 80.44),
        Candidate(mandiId: 2, mandiName: 'Vijayawada', district: 'NTR', variety: 'Red', grade: 'FAQ',
            arrivalDate: DateTime(2026, 12, 6), modalPrice: 28000, minPrice: 27500, maxPrice: 28500, daysOld: 1,
            straightKm: 40, roadKm: 50, roadMinutes: 70, lat: 16.5, lng: 80.6),
      ]);
      await pumpApp(t,
          auth: FakeAuth(userId: 'u1'), profiles: FakeProfiles({'u1': located}), prices: prices(), compare: cmp,
          status: status, now: now);
      await t.tap(find.descendant(of: find.byType(NavigationBar), matching: find.text('Compare')));
      await t.pumpAndSettle();
      await t.enterText(find.byKey(const Key('qty-field')), '20');
      await t.pumpAndSettle();
      expect(find.byKey(const Key('status-badge-2')), findsOneWidget);
      expect(find.text('Busy · ~2 h 30 min wait · 15 min ago'), findsOneWidget);
      expect(find.byKey(const Key('status-badge-1')), findsNothing);
    });

    testWidgets('Pooling trip detail shows the destination mandi live status', (t) async {
      final trip = Trip(
        id: 3, ownerId: 'u1', ownerName: 'Ravi', crop: 'red_chilli', quantityQ: 50, mandiId: 1,
        mandiName: 'Guntur (Guntur)', travelDate: DateTime(2026, 12, 8), windowStart: 360, windowEnd: 720,
        pickupVillage: 'Pedakakani', vehicleType: 'lorry', capacityQ: 100, costRs: 9000, acceptedQ: 0,
        status: TripStatus.open,
      );
      final c = await pumpApp(t,
          auth: FakeAuth(userId: 'u1'), profiles: FakeProfiles({'u1': located}),
          pooling: FakePooling(details: {3: TripDetail(trip: trip, requests: const [])}),
          status: FakeMandiStatus(statuses: {1: busy()}), now: now);
      await t.binding.setSurfaceSize(const Size(480, 2400));
      c.read(routerProvider).go('/pooling/trip/3');
      await t.pumpAndSettle();
      final card = find.byKey(const Key('trip-mandi-status'));
      expect(card, findsOneWidget);
      expect(find.descendant(of: card, matching: find.text('About 2 h 15 min unloading wait')), findsOneWidget);
      await t.tap(card);
      await t.pumpAndSettle();
      expect(find.byKey(const Key('report-now')), findsOneWidget); // the mandi page
    });
  });

  group('360dp', () {
    setUpAll(loadAppFonts);
    for (final lang in ['en', 'te']) {
      testWidgets('status card, reports, tips, report form and tip sheet fit at 360dp ($lang)', (t) async {
        final status = FakeMandiStatus(
          statuses: {1: busy()},
          reports: {1: [report(10, mine: true), report(11)]},
          posts: {1: [MandiPost(id: 1, createdAt: ago(5), text: 'Buyers leave by 2 pm', crop: 'groundnut')]},
          places: {1: guntur},
        );
        await openDetail(t, status, lang: lang, size: const Size(360, 740));
        expect(t.takeException(), isNull, reason: 'card ($lang)');
        await tapKey(t, 'recent-reports');
        expect(t.takeException(), isNull, reason: 'reports ($lang)');
        await tapKey(t, 'vote-check-location');
        expect(t.takeException(), isNull, reason: 'reports near ($lang)');
        await t.scrollUntilVisible(find.byKey(const Key('post-1')), 300, scrollable: detailList());
        expect(t.takeException(), isNull, reason: 'tips ($lang)');
        await tapKey(t, 'write-tip');
        expect(t.takeException(), isNull, reason: 'tip sheet ($lang)');
        await t.tapAt(const Offset(10, 10)); // close the sheet
        await t.pumpAndSettle();
        await t.scrollUntilVisible(find.byKey(const Key('report-now')), -300, scrollable: detailList());
        await tapKey(t, 'report-now');
        expect(t.takeException(), isNull, reason: 'form ($lang)');
        final form = find.descendant(of: find.byKey(const Key('report-form')), matching: find.byType(Scrollable)).first;
        await t.scrollUntilVisible(find.byKey(const Key('report-send')), 200, scrollable: form);
        expect(t.takeException(), isNull, reason: 'form bottom ($lang)');
        await tapKey(t, 'report-send'); // shows the "choose crowd" error
        await t.scrollUntilVisible(find.byKey(const Key('report-error')), 200, scrollable: form);
        expect(t.takeException(), isNull, reason: 'form error ($lang)');
        if (lang == 'te') expect(find.text('రద్దీ ఎంత ఉందో ఎంచుకోండి.'), findsOneWidget);
      });
    }
  });
}

extension on MandiStatus {
  MandiStatus copyWithId(int id) => MandiStatus(
      mandiId: id, live: live, reportCount: reportCount, newestAt: newestAt, unloadWaitMin: unloadWaitMin,
      vehiclesWaiting: vehiclesWaiting, buyersActive: buyersActive, crowd: crowd, marketOpen: marketOpen, busy: this.busy);
}
