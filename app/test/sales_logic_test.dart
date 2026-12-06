import 'package:flutter_test/flutter_test.dart';
import 'package:mandimitra/features/sales/sale.dart';

Sale sale({
  String id = 's1',
  DateTime? date,
  SaleStage stage = SaleStage.sold,
  double q = 30,
  double? finalPrice = 9300,
  double? net,
  double paid = 0,
  PaymentStatus? status,
  DateTime? due,
  String? trader,
  String crop = 'red_chilli',
  DateTime? updated,
}) {
  final d = date ?? DateTime(2026, 12, 1);
  final n = net ?? (stage == SaleStage.sold ? netAmount(finalPrice: finalPrice, quantityQ: q) : null);
  return Sale(
    id: id, userId: 'u1', createdAt: d, updatedAt: updated ?? d, saleDate: d, crop: crop, variety: 'Red',
    quantityQ: q, offerPrice: 9300, finalPrice: stage == SaleStage.sold ? finalPrice : null,
    netReceived: n, stage: stage, paymentStatus: status ?? paymentStatusFor(paid, n), amountPaid: paid,
    dueDate: due, traderName: trader, mandiName: 'Guntur',
  );
}

void main() {
  group('sale maths', () {
    test('net = final x q - deductions', () {
      expect(netAmount(finalPrice: 9300, quantityQ: 30), 279000);
      expect(
          netAmount(finalPrice: 9300, quantityQ: 30, deductions: const [
            Deduction('commission', 2790),
            Deduction('hamali', 450),
            Deduction('weighing', 90),
          ]),
          275670);
      expect(netAmount(finalPrice: null, quantityQ: 30), isNull);
      expect(netAmount(finalPrice: 100, quantityQ: 1, deductions: const [Deduction('other', 500)]), 0,
          reason: 'never negative');
    });

    test('payment status from amount paid', () {
      expect(paymentStatusFor(0, 1000), PaymentStatus.pending);
      expect(paymentStatusFor(400, 1000), PaymentStatus.partial);
      expect(paymentStatusFor(1000, 1000), PaymentStatus.paid);
      expect(paymentStatusFor(10, null), PaymentStatus.pending);
    });

    test('season by date: Kharif Jun-Oct, Rabi Nov-Mar, Summer Apr-May', () {
      expect(seasonOf(DateTime(2026, 6, 1)), Season.kharif);
      expect(seasonOf(DateTime(2026, 10, 31)), Season.kharif);
      expect(seasonOf(DateTime(2026, 11, 1)), Season.rabi);
      expect(seasonOf(DateTime(2027, 3, 31)), Season.rabi);
      expect(seasonOf(DateTime(2027, 4, 1)), Season.summer);
      expect(seasonOf(DateTime(2027, 5, 31)), Season.summer);
      expect(sameSeason(DateTime(2026, 12, 6), DateTime(2027, 2, 1)), isTrue, reason: 'Rabi spans the new year');
      expect(sameSeason(DateTime(2026, 10, 31), DateTime(2026, 11, 1)), isFalse);
      expect(seasonYear(DateTime(2027, 2, 1)), '2026-27');
      expect(seasonYear(DateTime(2026, 7, 1)), '2026');
    });

    test('overdue: sold, not paid, due date passed', () {
      final now = DateTime(2026, 12, 6, 9);
      expect(isOverdue(sale(due: DateTime(2026, 12, 5)), now), isTrue);
      expect(isOverdue(sale(due: DateTime(2026, 12, 6)), now), isFalse, reason: 'due today is not overdue yet');
      expect(isOverdue(sale(due: DateTime(2026, 12, 5), paid: 279000), now), isFalse);
      expect(isOverdue(sale(due: DateTime(2026, 12, 5), stage: SaleStage.offer), now), isFalse);
      expect(isOverdue(sale(), now), isFalse);
    });

    test('season summary: quantity sold, received, pending dues, overdue', () {
      final now = DateTime(2026, 12, 6);
      final s = seasonSummary([
        sale(id: 'a', paid: 279000), // paid in full
        sale(id: 'b', paid: 100000, due: DateTime(2026, 12, 1)), // partial, overdue: 179000 due
        sale(id: 'c', q: 10, finalPrice: 10000), // pending 100000
        sale(id: 'd', stage: SaleStage.offer), // offers don't count
        sale(id: 'e', date: DateTime(2026, 9, 1)), // Kharif: other season
      ], now);
      expect(s.sales, 3);
      expect(s.quantitySold, 70);
      expect(s.received, 379000);
      expect(s.pendingDues, 279000);
      expect(s.overdue, 1);
    });

    test('filters', () {
      final now = DateTime(2026, 12, 6);
      final paid = sale(paid: 279000), part = sale(paid: 1000), pend = sale(), offer = sale(stage: SaleStage.offer);
      expect(matchesFilter(offer, SalesFilter.offer, now), isTrue);
      expect(matchesFilter(offer, SalesFilter.pending, now), isFalse);
      expect(matchesFilter(pend, SalesFilter.pending, now), isTrue);
      expect(matchesFilter(part, SalesFilter.partial, now), isTrue);
      expect(matchesFilter(paid, SalesFilter.paid, now), isTrue);
      expect(matchesFilter(paid, SalesFilter.sold, now), isTrue);
    });

    test('last write wins by updated_at; tie keeps the server copy', () {
      final a = sale(updated: DateTime(2026, 12, 6, 10));
      final b = sale(updated: DateTime(2026, 12, 6, 11));
      expect(newerOf(a, b), same(b));
      expect(newerOf(b, a), same(b));
      expect(newerOf(a, a.copyWith(synced: true)).synced, isTrue);
    });

    test('client uuid is v4', () {
      final ids = {for (var i = 0; i < 200; i++) newUuid()};
      expect(ids.length, 200);
      for (final id in ids) {
        expect(id, matches(RegExp(r'^[0-9a-f]{8}-[0-9a-f]{4}-4[0-9a-f]{3}-[89ab][0-9a-f]{3}-[0-9a-f]{12}$')));
      }
    });

    test('db json round trip', () {
      final s = sale(paid: 1000, due: DateTime(2026, 12, 20), trader: 'X');
      final back = Sale.fromJson(s.toLocal());
      expect(back.toDb(), s.toDb());
      expect(s.toDb().containsKey('synced'), isFalse);
      expect(s.toDb().containsKey('mandi_name'), isFalse);
    });
  });

  group('share text', () {
    const labels = ShareLabels(title: 'Summary', crop: 'Crop', quantity: 'Quantity', price: 'Price', net: 'Net',
        payment: 'Payment', date: 'Date', mandi: 'Mandi', trader: 'Trader', q: 'q');
    final s = sale(paid: 100000, trader: 'Ramesh Traders');

    test('has crop, quantity, price, net, payment, date; Indian format', () {
      final t = shareText(s, labels, cropName: 'Red chilli', paymentText: 'Partial');
      expect(t, contains('Crop: Red chilli (Red)'));
      expect(t, contains('Quantity: 30 q'));
      expect(t, contains('Price: ₹9,300/q'));
      expect(t, contains('Net: ₹2,79,000'));
      expect(t, contains('Payment: Partial'));
      expect(t, contains('Date: 01-12-2026'));
      expect(t, isNot(contains('Ramesh')), reason: 'trader not included by default');
    });

    test('trader name only when ticked', () {
      expect(shareText(s, labels, cropName: 'x', paymentText: 'y', includeTrader: true),
          contains('Trader: Ramesh Traders'));
    });
  });
}
