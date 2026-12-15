import 'package:flutter_test/flutter_test.dart';
import 'package:mandimitra/features/pooling/pooling_models.dart';
import 'package:mandimitra/features/prices/price_logic.dart';
import 'package:mandimitra/features/prices/price_models.dart';
import 'package:material_ui/material_ui.dart';

import 'helpers.dart';

// Module 6 follow-ups: hand-geocoded ('manual') mandis count as verified, the chart
// uses one grade per day (011) and says which, x-axis labels never collide.

final now = DateTime(2026, 12, 7, 10);

Mandi kotha(String status) => Mandi(
    id: 86, name: 'Kothabommali', district: 'Srikakulam', state: 'Andhra Pradesh', lat: 18.52, lng: 84.16,
    geocodeStatus: status);

HistoryPoint hp(int day, double modal, String? grade) =>
    HistoryPoint(date: DateTime(2026, 12, day), min: modal - 100, max: modal + 100, modal: modal, grade: grade);

Future<void> openKotha(WidgetTester t, {required String savedStatus, required List<HistoryPoint> history}) async {
  await pumpApp(t,
      auth: FakeAuth(userId: 'u1'),
      profiles: FakeProfiles({'u1': completeProfile.copyWith(lat: 18.1, lng: 83.4, crops: ['paddy'])}),
      prices: FakePrices(rows: [
        // the server's latest rows: location verified (manual), 90 km away
        priceRow(mandiId: 86, mandi: 'Kothabommali', district: 'Srikakulam', crop: 'paddy', variety: 'Paddy',
            grade: 'Local', modal: 2400, min: 2400, max: 2400, km: 90, date: DateTime(2026, 12, 6)),
      ], history: history),
      pooling: FakePooling(mandis: [kotha(savedStatus)]),
      now: now);
  await t.tap(find.descendant(of: find.byType(NavigationBar), matching: find.text('Mandis')));
  await t.pumpAndSettle();
  await t.tap(find.byKey(const Key('open-mandi-search')));
  await t.pumpAndSettle();
  await t.tap(find.descendant(of: find.byType(BottomSheet), matching: find.text('Kothabommali')));
  await t.pumpAndSettle();
}

void main() {
  group('manual geocode = verified', () {
    test('Mandi model', () {
      expect(kotha('manual').locationVerified, isTrue);
      expect(kotha('ok').locationVerified, isTrue);
      expect(kotha('needs_review').locationVerified, isFalse);
      expect(kotha('pending').locationVerified, isFalse);
    });

    testWidgets('manual mandi from search: distance shown, not "location not verified"', (t) async {
      await openKotha(t, savedStatus: 'manual', history: [hp(6, 2400, 'Local')]);
      expect(find.text('Kothabommali'), findsWidgets);
      expect(find.textContaining('location not verified'), findsNothing);
      expect(find.byIcon(Icons.place), findsOneWidget);
    });

    testWidgets('saved list still says needs_review: the fresh server rows win', (t) async {
      await openKotha(t, savedStatus: 'needs_review', history: [hp(6, 2400, 'Local')]);
      expect(find.textContaining('location not verified'), findsNothing);
      expect(find.textContaining('90 km'), findsOneWidget);
    });
  });

  group('chart series', () {
    testWidgets('one grade every day: "Grade: Local"', (t) async {
      await openKotha(t, savedStatus: 'manual', history: [hp(4, 2400, 'Local'), hp(5, 2300, 'Local'), hp(6, 2400, 'Local')]);
      await t.ensureVisible(find.byKey(const Key('chart-grade')));
      expect(find.text('Grade: Local'), findsOneWidget);
    });

    testWidgets('FAQ on some days, median on others: says the rule', (t) async {
      await openKotha(t, savedStatus: 'manual', history: [hp(4, 2400, 'FAQ'), hp(5, 2300, null)]);
      await t.ensureVisible(find.byKey(const Key('chart-grade')));
      expect(find.text('Grade: FAQ where reported, otherwise the median of grades'), findsOneWidget);
    });

    test('chartSeriesGrade', () {
      expect(chartSeriesGrade([hp(1, 1, 'FAQ'), hp(2, 1, 'FAQ')]), 'FAQ');
      expect(chartSeriesGrade([hp(1, 1, 'FAQ'), hp(2, 1, 'Local')]), isNull);
      expect(chartSeriesGrade([hp(1, 1, null)]), isNull);
    });

    test('history point keeps its grade in the saved copy', () {
      final p = HistoryPoint.fromJson(hp(6, 2400, 'Local').toJson());
      expect((p.grade, p.modal), ('Local', 2400));
      expect(HistoryPoint.fromJson({'arrival_date': '2026-12-06', 'modal_price': 1}).grade, isNull);
    });
  });

  group('x-axis labels', () {
    test('every 7 days counted back from today; never two labels close together', () {
      final shown = [for (var i = 0; i <= 29; i++) if (showDayLabel(i.toDouble())) i];
      expect(shown, [1, 8, 15, 22, 29]);
      expect(showDayLabel(28.5), isFalse);
      expect(showDayLabel(30), isFalse);
      expect(showDayLabel(-1), isFalse);
    });

    testWidgets('chart shows 5 date labels, the last one is today', (t) async {
      await openKotha(t, savedStatus: 'manual', history: [hp(6, 2400, 'Local')]);
      final chart = find.byKey(const Key('history-chart'));
      for (final d in ['9/11', '16/11', '23/11', '30/11', '7/12']) {
        expect(find.descendant(of: chart, matching: find.text(d)), findsOneWidget, reason: d);
      }
      expect(find.descendant(of: chart, matching: find.text('6/12')), findsNothing);
    });
  });
}
