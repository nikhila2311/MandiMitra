import 'package:flutter_test/flutter_test.dart';
import 'package:mandimitra/features/prices/price_models.dart';
import 'package:mandimitra/features/sales/fair_price.dart';

import 'helpers.dart';

void main() {
  final now = DateTime(2026, 12, 6, 10);
  OfferReference ref({double modal = 10000, double? min = 8000, double? max = 11000, int daysAgo = 0, String grade = 'FAQ'}) =>
      OfferReference(modal: modal, min: min, max: max, date: DateTime(2026, 12, 6 - daysAgo), grade: grade,
          variety: 'Red', mandiName: 'Guntur');

  group('verdict bands', () {
    test('exactly modal -> fair or better', () {
      expect(assessOffer(10000, ref(), now: now).verdict, Verdict.fairOrBetter);
      expect(assessOffer(10500, ref(), now: now).verdict, Verdict.fairOrBetter);
    });
    test('modal x 0.95 is slightly below; just under modal too', () {
      expect(assessOffer(9500, ref(), now: now).verdict, Verdict.slightlyBelow);
      expect(assessOffer(9999, ref(), now: now).verdict, Verdict.slightlyBelow);
    });
    test('just below modal x 0.95 down to min -> below typical', () {
      expect(assessOffer(9499, ref(), now: now).verdict, Verdict.belowTypical);
      expect(assessOffer(8000, ref(), now: now).verdict, Verdict.belowTypical);
    });
    test('below min -> very low', () {
      expect(assessOffer(7999, ref(), now: now).verdict, Verdict.veryLow);
    });
    test('no min price: never "very low"', () {
      expect(assessOffer(5000, ref(min: null), now: now).verdict, Verdict.belowTypical);
    });
    test('Guntur Red style example: four offers, four verdicts', () {
      final r = ref(modal: 27000, min: 18000, max: 28500);
      expect([for (final o in [27500.0, 26500.0, 20000.0, 15000.0]) assessOffer(o, r, now: now).verdict],
          [Verdict.fairOrBetter, Verdict.slightlyBelow, Verdict.belowTypical, Verdict.veryLow]);
    });
  });

  test('difference per quintal and total for my quantity (₹700 x 30 = ₹21,000)', () {
    final a = assessOffer(9300, ref(), now: now, quantityQ: 30);
    expect(a.diffPerQ, -700);
    expect(a.diffTotal, -21000);
    expect(assessOffer(9300, ref(), now: now).diffTotal, isNull, reason: 'no quantity -> no total');
  });

  group('freshness', () {
    test('<= 3 days: verdict, not stale', () {
      final a = assessOffer(9000, ref(daysAgo: 3), now: now);
      expect(a.hasVerdict, isTrue);
      expect(a.stale, isFalse);
    });
    test('> 3 days: verdict + stale (show date, may have changed)', () {
      final a = assessOffer(9000, ref(daysAgo: 4), now: now);
      expect(a.hasVerdict, isTrue);
      expect(a.stale, isTrue);
      expect(a.referenceDays, 4);
    });
    test('14 days still used; > 14 days -> no verdict', () {
      expect(assessOffer(9000, ref(daysAgo: 14), now: now).hasVerdict, isTrue);
      final a = assessOffer(9000, ref(daysAgo: 15), now: now, nearbyModals: [9800, 10200, 10000]);
      expect(a.hasVerdict, isFalse);
      expect(a.reference, isNull);
      expect(a.diffPerQ, isNull);
      expect(a.nearbyMedian, 10000, reason: 'nearby context still shown');
    });
    test('no reference -> no verdict, nearby only', () {
      final a = assessOffer(9000, null, now: now, nearbyModals: [9000, 11000]);
      expect(a.verdict, isNull);
      expect(a.nearbyMedian, 10000);
      expect(a.nearbyCount, 2);
    });
  });

  test('grade mismatch warning (case-insensitive), none when grade not given', () {
    expect(assessOffer(9000, ref(grade: 'FAQ'), now: now, grade: 'Medium').gradeMismatch, isTrue);
    expect(assessOffer(9000, ref(grade: 'FAQ'), now: now, grade: 'faq').gradeMismatch, isFalse);
    expect(assessOffer(9000, ref(grade: 'FAQ'), now: now).gradeMismatch, isFalse);
  });

  test('7-day trend from history', () {
    HistoryPoint p(int day, double modal) =>
        HistoryPoint(date: DateTime(2026, 12, day), min: modal, max: modal, modal: modal);
    final up = assessOffer(9000, ref(), now: now, history: [p(-2, 5000), p(2, 9000), p(6, 10000)]);
    expect(up.trend, Trend.up, reason: 'Nov 28 is outside the 7-day window');
    expect(up.trendChange, 1000);
    expect(assessOffer(9000, ref(), now: now, history: [p(3, 10000), p(6, 9500)]).trend, Trend.down);
    expect(assessOffer(9000, ref(), now: now, history: [p(3, 10000), p(6, 10100)]).trend, Trend.flat);
    expect(assessOffer(9000, ref(), now: now, history: [p(6, 10100)]).trend, isNull);
  });

  test('median', () {
    expect(median([]), isNull);
    expect(median([3, 1, 2]), 2);
    expect(median([4, 1, 3, 2]), 2.5);
  });

  test('reference row: my grade, else FAQ, else most recent; variety filter', () {
    final rows = [
      priceRow(date: DateTime(2026, 12, 5), grade: 'Medium', modal: 9000),
      priceRow(date: DateTime(2026, 12, 4), grade: 'FAQ', modal: 10000),
      priceRow(date: DateTime(2026, 12, 6), variety: 'Teja', grade: 'FAQ', modal: 15000),
    ];
    expect(pickReferenceRow(rows, crop: 'red_chilli', variety: 'Red', grade: 'medium')!.modalPrice, 9000);
    expect(pickReferenceRow(rows, crop: 'red_chilli', variety: 'Red')!.modalPrice, 10000);
    expect(pickReferenceRow(rows, crop: 'red_chilli', variety: 'Teja')!.modalPrice, 15000);
    expect(pickReferenceRow(rows, crop: 'cotton', variety: null), isNull);
  });
}
