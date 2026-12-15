import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mandimitra/core/router.dart';
import 'package:mandimitra/features/pooling/pooling_models.dart';
import 'package:mandimitra/features/pooling/pooling_providers.dart';
import 'package:mandimitra/features/pooling/pooling_repository.dart';
import 'package:material_ui/material_ui.dart';

import 'helpers.dart';

const ownerPhone = '9000000001', myPhone = '9000000002';

Trip _trip({String owner = 'o1', int? cost = 9000, double acceptedQ = 0, TripStatus status = TripStatus.open}) =>
    Trip(
      id: 1, ownerId: owner, ownerName: owner == 'u1' ? 'Ravi' : 'Ramesh', crop: 'red_chilli', quantityQ: 50,
      mandiId: 7, mandiName: 'Guntur (Guntur)', travelDate: DateTime(2026, 12, 10), windowStart: 360,
      windowEnd: 720, pickupVillage: 'Pedakakani', pickupLat: 16.34, pickupLng: 80.49, vehicleType: 'lorry',
      capacityQ: 100, costRs: cost, acceptedQ: acceptedQ, status: status,
    );

TripRequest _req(RequestStatus s, {int id = 5, String who = 'u1', String name = 'Suresh'}) => TripRequest(
    id: id, tripId: 1, requesterId: who, requesterName: name, quantityQ: 30, pickupVillage: 'Tenali', status: s);

/// Viewer is 'u1' (completeProfile). The contacts list deliberately includes the
/// owner's phone even while pending, to prove the screen itself never shows it.
TripDetail _asRequester(RequestStatus s) => TripDetail(
      trip: _trip(acceptedQ: s == RequestStatus.accepted ? 30 : 0),
      requests: [_req(s)],
      contacts: const [
        TripContact(tripId: 1, userId: 'o1', phone: ownerPhone),
        TripContact(tripId: 1, userId: 'u1', phone: myPhone),
      ],
    );

Future<ProviderContainer> _open(WidgetTester t, FakePooling pooling,
    {FakeDialer? dialer, Object? extra, DateTime? now}) async {
  final c = await pumpApp(t,
      auth: FakeAuth(userId: 'u1'), profiles: FakeProfiles({'u1': completeProfile}), pooling: pooling,
      dialer: dialer, now: now);
  await t.binding.setSurfaceSize(const Size(480, 3200));
  c.read(routerProvider).go('/pooling/trip/1', extra: extra);
  await t.pumpAndSettle();
  return c;
}

void main() {
  testWidgets('trip detail: cost split table; phone hidden before acceptance', (t) async {
    final pooling = FakePooling(details: {1: _asRequester(RequestStatus.pending)});
    await _open(t, pooling);

    expect(find.byKey(const Key('cost-split')), findsOneWidget);
    expect(find.text('Cost split (total ₹9,000)'), findsOneWidget);
    expect(find.text('Ramesh'), findsOneWidget);
    expect(find.byKey(const Key('tag-owner')), findsOneWidget); // chip, not '(owner)' in brackets
    expect(find.textContaining('(owner)'), findsNothing);
    expect(find.byKey(const Key('share-o1')), findsOneWidget);
    expect(find.text('9,000'), findsOneWidget); // only the owner is confirmed so far

    expect(find.byKey(const Key('phone-hidden')), findsOneWidget);
    expect(find.byKey(const Key('confirmed-card')), findsNothing);
    expect(find.textContaining(ownerPhone), findsNothing);
    expect(find.byIcon(Icons.call), findsNothing);
    expect(find.text('Waiting'), findsOneWidget);
    expect(find.byKey(const Key('cancel-request')), findsOneWidget);
  });

  testWidgets('after acceptance: split 5,625 + 3,375, phones visible, tap to call', (t) async {
    final dialer = FakeDialer();
    await _open(t, FakePooling(details: {1: _asRequester(RequestStatus.accepted)}), dialer: dialer);

    expect(find.text('5,625'), findsOneWidget);
    expect(find.text('3,375'), findsOneWidget);
    expect(find.byKey(const Key('tag-you')), findsNWidgets(2)); // table + confirmed card
    expect(find.textContaining('(you)'), findsNothing);
    expect(find.byKey(const Key('confirmed-card')), findsOneWidget);
    expect(find.byKey(const Key('phone-o1')), findsOneWidget);
    expect(find.text(ownerPhone), findsOneWidget);
    expect(find.byKey(const Key('call-u1')), findsNothing); // no call button for myself
    await t.tap(find.byKey(const Key('call-o1')));
    await t.pumpAndSettle();
    expect(dialer.dialed, [ownerPhone]);
  });

  testWidgets('realtime: acceptance appears without refreshing', (t) async {
    final pooling = FakePooling(details: {1: _asRequester(RequestStatus.pending)});
    await _open(t, pooling);
    expect(find.byKey(const Key('confirmed-card')), findsNothing);

    pooling.details[1] = _asRequester(RequestStatus.accepted); // owner accepted on another phone
    pooling.changeCtrl.add(1); // Supabase Realtime event
    await t.pumpAndSettle();
    expect(find.byKey(const Key('confirmed-card')), findsOneWidget);
    expect(find.text(ownerPhone), findsOneWidget);
  });

  testWidgets('owner sees pending requests and can accept / reject', (t) async {
    final pooling = FakePooling(details: {
      1: TripDetail(trip: _trip(owner: 'u1'), requests: [
        _req(RequestStatus.pending, id: 5, who: 'r2', name: 'Suresh'),
        _req(RequestStatus.pending, id: 6, who: 'r3', name: 'Mahesh'),
      ]),
    });
    await _open(t, pooling);
    expect(find.text('Requests waiting for you'), findsOneWidget);
    expect(find.text('Mahesh'), findsOneWidget);
    expect(find.textContaining('9000000'), findsNothing); // pending requesters' phones never shown
    await t.tap(find.byKey(const Key('accept-5')));
    await t.pumpAndSettle();
    await t.tap(find.byKey(const Key('reject-6')));
    await t.pumpAndSettle();
    expect(pooling.calls, ['request 5 accepted', 'request 6 rejected']);
  });

  testWidgets('"Mark as completed" only from the travel date, after "Did this trip happen?"', (t) async {
    final pooling = FakePooling(details: {1: TripDetail(trip: _trip(owner: 'u1'))}); // travels 2026-12-10
    await _open(t, pooling, now: DateTime(2026, 12, 9, 18));
    expect(find.byKey(const Key('mark-completed')), findsNothing); // the day before: hidden
    expect(find.byKey(const Key('cancel-trip')), findsOneWidget);
  });

  testWidgets('mark completed on the travel day asks first; No does nothing, Yes completes', (t) async {
    final pooling = FakePooling(details: {1: TripDetail(trip: _trip(owner: 'u1'))});
    await _open(t, pooling, now: DateTime(2026, 12, 10, 7));
    await t.tap(find.byKey(const Key('mark-completed')));
    await t.pumpAndSettle();
    expect(find.text('Did this trip happen?'), findsOneWidget);
    await t.tap(find.byKey(const Key('confirm-no')));
    await t.pumpAndSettle();
    expect(pooling.calls, isEmpty);
    await t.tap(find.byKey(const Key('mark-completed')));
    await t.pumpAndSettle();
    await t.tap(find.byKey(const Key('confirm-yes')));
    await t.pumpAndSettle();
    expect(pooling.calls, ['trip 1 completed']);
  });

  testWidgets('no "Mark as completed" on a closed trip or for a requester', (t) async {
    await _open(t, FakePooling(details: {1: TripDetail(trip: _trip(owner: 'u1', status: TripStatus.cancelled))}),
        now: DateTime(2026, 12, 11));
    expect(find.byKey(const Key('mark-completed')), findsNothing);
  });

  testWidgets('over-capacity accept shows a friendly error from the DB rule', (t) async {
    final pooling = FakePooling(details: {
      1: TripDetail(trip: _trip(owner: 'u1'), requests: [_req(RequestStatus.pending, who: 'r2')]),
    });
    await _open(t, pooling);
    pooling.failWith = const PoolingException(PoolingErrorCode.overCapacity);
    await t.tap(find.byKey(const Key('accept-5')));
    await t.pump();
    expect(find.text('Not enough space left in the vehicle.'), findsOneWidget);
  });

  testWidgets('non-member sends a request with quantity prefilled from Find', (t) async {
    final pooling = FakePooling(details: {1: TripDetail(trip: _trip())});
    await _open(t, pooling, extra: 30.0);
    expect(find.text('Ask to join'), findsOneWidget);
    expect(find.text('Your share about ₹3,375'), findsOneWidget); // 9000 * 30/80
    await t.enterText(find.byKey(const Key('req-phone')), '98480 22338');
    await t.tap(find.byKey(const Key('send-request')));
    await t.pumpAndSettle();
    expect(pooling.seatRequests.single.quantityQ, 30);
    expect(pooling.seatRequests.single.phone, '9848022338');
    expect(pooling.seatRequests.single.pickupVillage, 'Pedakakani'); // from profile
  });

  testWidgets('request form refuses more than the space left', (t) async {
    final pooling = FakePooling(details: {1: TripDetail(trip: _trip(acceptedQ: 40))}); // 10 q left
    await _open(t, pooling, extra: 30.0);
    await t.enterText(find.byKey(const Key('req-phone')), '9848022338');
    await t.tap(find.byKey(const Key('send-request')));
    await t.pumpAndSettle();
    expect(find.text('Not enough space left in the vehicle.'), findsOneWidget);
    expect(pooling.seatRequests, isEmpty);
  });

  testWidgets('post-trip form validation shows errors and does not submit', (t) async {
    final pooling = FakePooling();
    final c = await pumpApp(t,
        auth: FakeAuth(userId: 'u1'), profiles: FakeProfiles({'u1': completeProfile}), pooling: pooling);
    await t.binding.setSurfaceSize(const Size(480, 3200));
    c.read(routerProvider).go('/pooling/post');
    await t.pumpAndSettle();
    await t.enterText(find.byKey(const Key('qty')), '50');
    await t.enterText(find.byKey(const Key('capacity')), '40');
    await t.tap(find.byKey(const Key('submit-trip')));
    await t.pumpAndSettle();
    expect(find.text('Capacity must be at least your own quantity'), findsOneWidget);
    expect(find.text('Please choose a mandi'), findsOneWidget);
    expect(find.text('Enter a 10-digit mobile number'), findsOneWidget);
    expect(pooling.posted, isEmpty);

    await t.enterText(find.byKey(const Key('qty')), '0');
    await t.tap(find.byKey(const Key('submit-trip')));
    await t.pumpAndSettle();
    expect(find.text('Enter a quantity more than 0'), findsOneWidget);
  });

  testWidgets('pooling home lists my trips and requests with status chips', (t) async {
    final pooling = FakePooling()
      ..overviewValue = PoolingOverview(
        myTrips: [_trip(owner: 'u1')],
        myRequests: [TripRequest(id: 8, tripId: 2, requesterId: 'u1', quantityQ: 20, pickupVillage: 'Tenali',
            status: RequestStatus.accepted, trip: _trip())],
        pendingByTrip: const {1: 2},
      );
    final c = await pumpApp(t,
        auth: FakeAuth(userId: 'u1'), profiles: FakeProfiles({'u1': completeProfile}), pooling: pooling);
    c.read(routerProvider).go('/pooling');
    await t.pumpAndSettle();
    expect(find.text('My trips'), findsOneWidget);
    expect(find.text('Open'), findsOneWidget);
    expect(find.text('2 waiting'), findsOneWidget);
    expect(find.text('Accepted'), findsOneWidget);
  });

  testWidgets('pooling home empty and error states', (t) async {
    final pooling = FakePooling();
    final c = await pumpApp(t,
        auth: FakeAuth(userId: 'u1'), profiles: FakeProfiles({'u1': completeProfile}), pooling: pooling);
    c.read(routerProvider).go('/pooling');
    await t.pumpAndSettle();
    expect(find.text('You have not posted any trips yet.'), findsOneWidget);
    expect(find.text('You have not asked to join any trip yet.'), findsOneWidget);

    pooling.failWith = Exception('boom');
    c.invalidate(poolingOverviewProvider);
    await t.pumpAndSettle();
    expect(find.text('Something went wrong. Please try again.'), findsOneWidget);
    pooling.failWith = null;
    await t.tap(find.text('Try again'));
    await t.pumpAndSettle();
    expect(find.text('You have not posted any trips yet.'), findsOneWidget);
  });
}
