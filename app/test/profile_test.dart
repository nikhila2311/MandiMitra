import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mandimitra/features/profile/location_service.dart';
import 'package:mandimitra/features/profile/profile.dart';
import 'package:mandimitra/features/profile/profile_validation.dart';

import 'helpers.dart';

void main() {
  group('validation (pure)', () {
    test('name, village, district required; at least one crop', () {
      expect(
          validateProfileFields(name: ' ', village: '', district: null, crops: const []),
          {ProfileError.nameRequired, ProfileError.villageRequired,
           ProfileError.districtRequired, ProfileError.cropsRequired});
      expect(
          validateProfileFields(
              name: 'Ravi', village: 'Pedakakani', district: 'Guntur', crops: const ['cotton']),
          isEmpty);
    });
  });

  group('Profile JSON', () {
    test('round-trip to/from a Supabase row', () {
      final p = completeProfile.copyWith(lat: 16.3, lng: 80.4);
      final row = {...p.toJson(), 'created_at': '2026-12-05T10:00:00Z', 'updated_at': null};
      expect(Profile.fromJson(row), p);
      expect(row['full_name'], 'Ravi');
      expect(row['crops'], ['red_chilli', 'cotton']);
    });
    test('handles nulls and int lat/lng from Postgres', () {
      final p = Profile.fromJson({'id': 'x', 'lat': 16, 'lng': null, 'crops': null});
      expect(p.lat, 16.0);
      expect(p.crops, isEmpty);
      expect(p.language, 'te');
      expect(p.isComplete, isFalse);
    });
    test('toJson trims and omits timestamps', () {
      final j = const Profile(id: 'x', fullName: '  Ravi ').toJson();
      expect(j['full_name'], 'Ravi');
      expect(j.containsKey('created_at'), isFalse);
    });
  });

  group('form', () {
    testWidgets('empty submit shows all required messages, nothing saved', (t) async {
      final profiles = FakeProfiles();
      final auth = FakeAuth(userId: 'u1');
      await pumpApp(t, auth: auth, profiles: profiles);
      await t.enterText(find.byKey(const Key('name')), '');
      await t.tap(find.byKey(const Key('save')));
      await t.pumpAndSettle();
      expect(find.text('Please enter your name'), findsOneWidget);
      expect(find.text('Please enter your village'), findsOneWidget);
      expect(find.text('Please choose your district'), findsOneWidget);
      expect(find.text('Please choose at least one crop'), findsOneWidget);
      expect(profiles.rows, isEmpty);
    });

    testWidgets('location denied still allows typing village and saving', (t) async {
      final profiles = FakeProfiles();
      await pumpApp(t,
          auth: FakeAuth(userId: 'u1'),
          profiles: profiles,
          location: FakeLocation(const LocationResult(LocationOutcome.denied)));
      await t.tap(find.byKey(const Key('use-location')));
      await t.pumpAndSettle();
      expect(find.textContaining('Location permission denied'), findsOneWidget);
      await t.enterText(find.byKey(const Key('village')), 'Pedakakani');
      await t.tap(find.byType(DropdownButtonFormField<String>));
      await t.pumpAndSettle();
      await t.tap(find.text('Bapatla').last);
      await t.pumpAndSettle();
      await t.tap(find.byKey(const Key('crop-cotton')));
      await t.pump();
      await t.tap(find.byKey(const Key('save')));
      await t.pumpAndSettle();
      final saved = profiles.rows['u1']!;
      expect(saved.village, 'Pedakakani');
      expect(saved.district, 'Bapatla');
      expect(saved.crops, ['cotton']);
      expect(saved.lat, isNull);
      expect(find.text('Namaste, Ravi!'), findsOneWidget); // went to Home
    });

    testWidgets('location ok stores lat/lng', (t) async {
      final profiles = FakeProfiles();
      await pumpApp(t,
          auth: FakeAuth(userId: 'u1'),
          profiles: profiles,
          location: FakeLocation(const LocationResult(LocationOutcome.ok, lat: 16.3, lng: 80.4)));
      await t.tap(find.byKey(const Key('use-location')));
      await t.pumpAndSettle();
      expect(find.textContaining('Location saved'), findsOneWidget);
    });
  });
}
