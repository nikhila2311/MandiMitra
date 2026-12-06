/// My Sales: model (sales table, 008_sales.sql) + pure maths (unit-tested).
library;

import 'dart:math';

import '../prices/price_logic.dart' show formatDay, formatRupees;

enum SaleStage { offer, sold }

enum PaymentStatus { pending, partial, paid }

enum Season { kharif, rabi, summer }

class Deduction {
  const Deduction(this.label, this.amount);

  /// 'commission' | 'hamali' | 'weighing' | 'other' or the farmer's own text.
  final String label;
  final double amount;

  factory Deduction.fromJson(Map<String, dynamic> j) =>
      Deduction((j['label'] as String?) ?? 'other', (j['amount'] as num?)?.toDouble() ?? 0);
  Map<String, dynamic> toJson() => {'label': label, 'amount': amount};

  @override
  bool operator ==(Object other) => other is Deduction && other.label == label && other.amount == amount;
  @override
  int get hashCode => Object.hash(label, amount);
}

const kDeductionLabels = ['commission', 'hamali', 'weighing', 'other'];

double? _dn(Object? v) => (v as num?)?.toDouble();
DateTime? _date(Object? v) => v == null ? null : DateTime.parse(v as String);
String _ymd(DateTime d) =>
    '${d.year.toString().padLeft(4, '0')}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

class Sale {
  const Sale({
    required this.id,
    required this.userId,
    required this.createdAt,
    required this.updatedAt,
    required this.saleDate,
    required this.crop,
    this.variety,
    this.grade,
    this.mandiId,
    this.mandiName,
    this.mandiNameText,
    this.traderName,
    required this.quantityQ,
    this.offerPrice,
    this.finalPrice,
    this.referenceModal,
    this.referenceDate,
    this.deductions = const [],
    this.netReceived,
    this.stage = SaleStage.offer,
    this.paymentStatus = PaymentStatus.pending,
    this.amountPaid = 0,
    this.dueDate,
    this.notes,
    this.synced = false,
  });

  final String id, userId;
  final DateTime createdAt, updatedAt, saleDate;
  final String crop;
  final String? variety, grade;
  final int? mandiId;

  /// Name of [mandiId] for display (kept on the phone; not a column).
  final String? mandiName;

  /// Mandi typed by hand (not in the list).
  final String? mandiNameText;
  final String? traderName;
  final double quantityQ;
  final double? offerPrice, finalPrice, referenceModal;
  final DateTime? referenceDate;
  final List<Deduction> deductions;
  final double? netReceived;
  final SaleStage stage;
  final PaymentStatus paymentStatus;
  final double amountPaid;
  final DateTime? dueDate;
  final String? notes;

  /// Saved to Supabase (phone-only flag).
  final bool synced;

  String get mandiLabel => mandiName ?? mandiNameText ?? '';

  /// Price shown for the row: final when sold, else the offer.
  double? get price => finalPrice ?? offerPrice;

  double get balance => netReceived == null ? 0 : max(0, netReceived! - amountPaid);

  factory Sale.fromJson(Map<String, dynamic> j) => Sale(
        id: j['id'] as String,
        userId: j['user_id'] as String,
        createdAt: DateTime.parse(j['created_at'] as String),
        updatedAt: DateTime.parse(j['updated_at'] as String),
        saleDate: DateTime.parse(j['sale_date'] as String),
        crop: j['crop'] as String,
        variety: j['variety'] as String?,
        grade: j['grade'] as String?,
        mandiId: (j['mandi_id'] as num?)?.toInt(),
        mandiName: j['mandi_name'] as String?,
        mandiNameText: j['mandi_name_text'] as String?,
        traderName: j['trader_name'] as String?,
        quantityQ: _dn(j['quantity_q']) ?? 0,
        offerPrice: _dn(j['offer_price']),
        finalPrice: _dn(j['final_price']),
        referenceModal: _dn(j['reference_modal']),
        referenceDate: _date(j['reference_date']),
        deductions: [
          for (final d in (j['deductions'] as List?) ?? const []) Deduction.fromJson(d as Map<String, dynamic>)
        ],
        netReceived: _dn(j['net_received']),
        stage: j['stage'] == 'sold' ? SaleStage.sold : SaleStage.offer,
        paymentStatus: PaymentStatus.values.firstWhere((s) => s.name == j['payment_status'],
            orElse: () => PaymentStatus.pending),
        amountPaid: _dn(j['amount_paid']) ?? 0,
        dueDate: _date(j['due_date']),
        notes: j['notes'] as String?,
        synced: (j['synced'] as bool?) ?? true,
      );

  /// Row for Supabase (columns of `sales` only).
  Map<String, dynamic> toDb() => {
        'id': id,
        'user_id': userId,
        'created_at': createdAt.toUtc().toIso8601String(),
        'updated_at': updatedAt.toUtc().toIso8601String(),
        'sale_date': _ymd(saleDate),
        'crop': crop,
        'variety': variety,
        'grade': grade,
        'mandi_id': mandiId,
        'mandi_name_text': mandiNameText,
        'trader_name': traderName,
        'quantity_q': quantityQ,
        'offer_price': offerPrice,
        'final_price': finalPrice,
        'reference_modal': referenceModal,
        'reference_date': referenceDate == null ? null : _ymd(referenceDate!),
        'deductions': [for (final d in deductions) d.toJson()],
        'net_received': netReceived,
        'stage': stage.name,
        'payment_status': paymentStatus.name,
        'amount_paid': amountPaid,
        'due_date': dueDate == null ? null : _ymd(dueDate!),
        'notes': notes,
      };

  /// Phone copy (adds display name + sync flag).
  Map<String, dynamic> toLocal() => {...toDb(), 'mandi_name': mandiName, 'synced': synced};

  Sale copyWith({
    DateTime? updatedAt,
    bool? synced,
    String? mandiName,
    PaymentStatus? paymentStatus,
    double? amountPaid,
  }) =>
      Sale(
        id: id, userId: userId, createdAt: createdAt, updatedAt: updatedAt ?? this.updatedAt,
        saleDate: saleDate, crop: crop, variety: variety, grade: grade, mandiId: mandiId,
        mandiName: mandiName ?? this.mandiName, mandiNameText: mandiNameText, traderName: traderName,
        quantityQ: quantityQ, offerPrice: offerPrice, finalPrice: finalPrice,
        referenceModal: referenceModal, referenceDate: referenceDate, deductions: deductions,
        netReceived: netReceived, stage: stage, paymentStatus: paymentStatus ?? this.paymentStatus,
        amountPaid: amountPaid ?? this.amountPaid, dueDate: dueDate, notes: notes,
        synced: synced ?? this.synced,
      );
}

// ------------------------------------------------------------------ maths

/// Random (v4) UUID, made on the phone so a sale has its id before it is synced.
String newUuid([Random? rnd]) {
  final r = rnd ?? Random.secure();
  final b = List<int>.generate(16, (_) => r.nextInt(256));
  b[6] = (b[6] & 0x0f) | 0x40;
  b[8] = (b[8] & 0x3f) | 0x80;
  final h = b.map((x) => x.toRadixString(16).padLeft(2, '0')).join();
  return '${h.substring(0, 8)}-${h.substring(8, 12)}-${h.substring(12, 16)}-${h.substring(16, 20)}-${h.substring(20)}';
}

double sumDeductions(List<Deduction> d) => d.fold(0.0, (s, x) => s + x.amount);

/// net = final price × quantity − deductions (never below 0), rounded to paise.
double? netAmount({required double? finalPrice, required double quantityQ, List<Deduction> deductions = const []}) {
  if (finalPrice == null || quantityQ <= 0) return null;
  final n = finalPrice * quantityQ - sumDeductions(deductions);
  return (max(0, n) * 100).roundToDouble() / 100;
}

/// Status from what was paid: 0 → pending, all → paid, else partial.
PaymentStatus paymentStatusFor(double amountPaid, double? net) {
  if (amountPaid <= 0 || net == null) return PaymentStatus.pending;
  if (amountPaid >= net) return PaymentStatus.paid;
  return PaymentStatus.partial;
}

/// Kharif Jun–Oct, Rabi Nov–Mar, Summer Apr–May.
Season seasonOf(DateTime d) => switch (d.month) {
      >= 6 && <= 10 => Season.kharif,
      4 || 5 => Season.summer,
      _ => Season.rabi,
    };

/// First day of the season containing [d] (Rabi Jan–Mar belongs to the previous Nov).
DateTime seasonStart(DateTime d) => switch (seasonOf(d)) {
      Season.kharif => DateTime(d.year, 6),
      Season.summer => DateTime(d.year, 4),
      Season.rabi => d.month >= 11 ? DateTime(d.year, 11) : DateTime(d.year - 1, 11),
    };

/// Season's agricultural year label: Kharif 2026, Rabi 2026-27, Summer 2027.
String seasonYear(DateTime d) {
  final s = seasonStart(d);
  return seasonOf(d) == Season.rabi ? '${s.year}-${(s.year + 1) % 100}' : '${s.year}';
}

bool sameSeason(DateTime a, DateTime b) => seasonStart(a) == seasonStart(b);

DateTime _day(DateTime d) => DateTime(d.year, d.month, d.day);

/// Sold, money still owed, and the due date has passed.
bool isOverdue(Sale s, DateTime now) =>
    s.stage == SaleStage.sold &&
    s.paymentStatus != PaymentStatus.paid &&
    s.dueDate != null &&
    _day(s.dueDate!).isBefore(_day(now));

class SeasonSummary {
  const SeasonSummary({this.quantitySold = 0, this.received = 0, this.pendingDues = 0, this.overdue = 0, this.sales = 0});
  final double quantitySold, received, pendingDues;
  final int overdue, sales;
}

/// Sold rows of the season containing [now].
SeasonSummary seasonSummary(Iterable<Sale> all, DateTime now) {
  var q = 0.0, rec = 0.0, due = 0.0;
  var od = 0, n = 0;
  for (final s in all) {
    if (s.stage != SaleStage.sold || !sameSeason(s.saleDate, now)) continue;
    n++;
    q += s.quantityQ;
    rec += s.amountPaid;
    due += s.balance;
    if (isOverdue(s, now)) od++;
  }
  return SeasonSummary(quantitySold: q, received: rec, pendingDues: due, overdue: od, sales: n);
}

/// Newest first (sale date, then last edit).
List<Sale> sortSales(Iterable<Sale> s) => s.toList()
  ..sort((a, b) {
    final c = b.saleDate.compareTo(a.saleDate);
    return c != 0 ? c : b.updatedAt.compareTo(a.updatedAt);
  });

/// My Sales filter chips.
enum SalesFilter { all, offer, sold, pending, partial, paid, overdue }

bool matchesFilter(Sale s, SalesFilter f, DateTime now) => switch (f) {
      SalesFilter.all => true,
      SalesFilter.offer => s.stage == SaleStage.offer,
      SalesFilter.sold => s.stage == SaleStage.sold,
      SalesFilter.pending => s.stage == SaleStage.sold && s.paymentStatus == PaymentStatus.pending,
      SalesFilter.partial => s.stage == SaleStage.sold && s.paymentStatus == PaymentStatus.partial,
      SalesFilter.paid => s.stage == SaleStage.sold && s.paymentStatus == PaymentStatus.paid,
      SalesFilter.overdue => isOverdue(s, now),
    };

/// Last write wins (by updated_at); a tie keeps the server copy.
Sale newerOf(Sale local, Sale server) => local.updatedAt.isAfter(server.updatedAt) ? local : server;

/// Labels the share text needs (localised by the caller).
class ShareLabels {
  const ShareLabels({
    required this.title,
    required this.crop,
    required this.quantity,
    required this.price,
    required this.net,
    required this.payment,
    required this.date,
    required this.mandi,
    required this.trader,
    required this.q,
  });
  final String title, crop, quantity, price, net, payment, date, mandi, trader, q;
}

/// Plain text for WhatsApp etc. Trader name only when [includeTrader].
String shareText(Sale s, ShareLabels l, {required String cropName, required String paymentText, bool includeTrader = false}) {
  String qty(double v) => v == v.roundToDouble() ? v.toInt().toString() : v.toStringAsFixed(2);
  final lines = <String>[
    l.title,
    '${l.crop}: $cropName${s.variety == null || s.variety!.isEmpty ? '' : ' (${s.variety})'}',
    '${l.quantity}: ${qty(s.quantityQ)} ${l.q}',
    if (s.price != null) '${l.price}: ${formatRupees(s.price!)}/${l.q}',
    if (s.netReceived != null) '${l.net}: ${formatRupees(s.netReceived!)}',
    '${l.payment}: $paymentText',
    '${l.date}: ${formatDay(s.saleDate)}',
    if (s.mandiLabel.isNotEmpty) '${l.mandi}: ${s.mandiLabel}',
    if (includeTrader && (s.traderName?.trim().isNotEmpty ?? false)) '${l.trader}: ${s.traderName!.trim()}',
  ];
  return lines.join('\n');
}
