import 'package:flutter/services.dart' show FilteringTextInputFormatter;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/crops.dart';
import '../../core/router.dart';
import '../../core/theme.dart' show appFont;
import '../../l10n/app_localizations.dart';
import '../auth/session.dart';
import '../pooling/pooling_providers.dart' show clockProvider;
import '../pooling/pooling_ui.dart' show fmtQ;
import '../prices/price_logic.dart';
import '../prices/price_models.dart';
import '../prices/price_providers.dart';
import '../prices/price_widgets.dart';
import 'check_offer_screen.dart' show parseAmount, kOfferMandiRadiusKm;
import 'sale.dart';
import 'sales_store.dart';
import 'sales_widgets.dart';

class SaleFormArgs {
  const SaleFormArgs({required this.draft, this.isNew = false});
  final Sale draft;
  final bool isNew;
}

String _num(double? v) => v == null ? '' : (v == v.roundToDouble() ? v.toInt().toString() : v.toStringAsFixed(2));

class _DedRow {
  _DedRow(this.label, double? amount) : ctrl = TextEditingController(text: _num(amount));
  String label;
  final TextEditingController ctrl;
  double get amount => parseAmount(ctrl.text) ?? 0;
}

class SaleFormScreen extends ConsumerStatefulWidget {
  const SaleFormScreen({super.key, required this.args});
  final SaleFormArgs args;

  @override
  ConsumerState<SaleFormScreen> createState() => _SaleFormScreenState();
}

class _SaleFormScreenState extends ConsumerState<SaleFormScreen> {
  Sale get _d => widget.args.draft;
  late DateTime _date = _d.saleDate;
  late SaleStage _stage = _d.stage;
  late String _crop = _d.crop;
  late int? _mandiId = _d.mandiId;
  late String? _mandiName = _d.mandiName;
  late DateTime? _due = _d.dueDate;
  late final _variety = TextEditingController(text: _d.variety ?? '');
  late final _grade = TextEditingController(text: _d.grade ?? '');
  late final _mandiText = TextEditingController(text: _d.mandiNameText ?? '');
  late final _trader = TextEditingController(text: _d.traderName ?? '');
  late final _qty = TextEditingController(text: _d.quantityQ > 0 ? _num(_d.quantityQ) : '');
  late final _offer = TextEditingController(text: _num(_d.offerPrice));
  late final _final = TextEditingController(text: _num(_d.finalPrice));
  late final _paid = TextEditingController(text: _d.amountPaid > 0 ? _num(_d.amountPaid) : '');
  late final _notes = TextEditingController(text: _d.notes ?? '');
  late final List<_DedRow> _deds = [for (final x in _d.deductions) _DedRow(x.label, x.amount)];
  bool _tried = false;

  /// Net amount at which the sale was fully paid (amount received = net). When
  /// the net later changes, the farmer is asked whether to update the amount.
  late double? _paidAtNet = _d.paymentStatus == PaymentStatus.paid ? _d.netReceived : null;

  /// Fully paid, then the net changed while the amount received stayed the same.
  bool get _netChangedSincePaid {
    final net = _net, at = _paidAtNet;
    return at != null && net != null && (net - at).abs() > 0.005 && (_paidV - at).abs() < 0.005;
  }

  void _setPaidToNet() {
    final net = _net;
    if (net == null) return;
    setState(() {
      _paid.text = _num(net);
      _paidAtNet = net;
    });
  }

  Future<bool?> _askNetChanged() {
    final l = AppLocalizations.of(context);
    return showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        content: Text(l.netChangedAsk(formatRupees(_net!)), style: const TextStyle(fontSize: 18)),
        actions: [
          TextButton(key: const Key('net-dialog-no'), onPressed: () => Navigator.pop(c, false), child: Text(l.no)),
          FilledButton(
              key: const Key('net-dialog-yes'),
              style: FilledButton.styleFrom(minimumSize: const Size(96, 48)),
              onPressed: () => Navigator.pop(c, true),
              child: Text(l.yes)),
        ],
      ),
    );
  }

  @override
  void dispose() {
    for (final c in [_variety, _grade, _mandiText, _trader, _qty, _offer, _final, _paid, _notes]) {
      c.dispose();
    }
    for (final d in _deds) {
      d.ctrl.dispose();
    }
    super.dispose();
  }

  double? get _qtyV => parseAmount(_qty.text);
  double? get _finalV => parseAmount(_final.text);
  List<Deduction> get _dedList => [for (final d in _deds) if (d.amount > 0) Deduction(d.label, d.amount)];
  double? get _net => _stage == SaleStage.sold
      ? netAmount(finalPrice: _finalV, quantityQ: _qtyV ?? 0, deductions: _dedList)
      : null;
  double get _paidV => _stage == SaleStage.sold ? (double.tryParse(_paid.text.replaceAll(',', '').trim()) ?? 0) : 0;

  String? _errQty(AppLocalizations l) => _qtyV == null ? l.saleQtyRequired : null;
  String? _errFinal(AppLocalizations l) => _stage == SaleStage.sold && _finalV == null ? l.saleFinalRequired : null;
  String? _errPaid(AppLocalizations l) {
    final p = _paidV;
    if (p < 0) return l.salePaidInvalid;
    if (p > 0 && (_net == null || p > _net! + 0.001)) return l.salePaidTooMuch;
    return null;
  }

  Sale _build() {
    final net = _net;
    final paid = net == null ? 0.0 : (_paidV > net ? net : _paidV);
    String? t(TextEditingController c) => c.text.trim().isEmpty ? null : c.text.trim();
    return Sale(
      id: _d.id,
      userId: _d.userId.isEmpty ? (ref.read(sessionProvider).userId ?? '') : _d.userId,
      createdAt: _d.createdAt,
      updatedAt: _d.updatedAt,
      saleDate: _date,
      crop: _crop,
      variety: t(_variety),
      grade: t(_grade),
      mandiId: _mandiId,
      mandiName: _mandiId == null ? null : _mandiName,
      mandiNameText: _mandiId == null ? t(_mandiText) : null,
      traderName: t(_trader),
      quantityQ: _qtyV ?? 0,
      offerPrice: parseAmount(_offer.text),
      finalPrice: _stage == SaleStage.sold ? _finalV : null,
      referenceModal: _d.referenceModal,
      referenceDate: _d.referenceDate,
      deductions: _stage == SaleStage.sold ? _dedList : const [],
      netReceived: net,
      stage: _stage,
      paymentStatus: paymentStatusFor(paid, net),
      amountPaid: paid,
      dueDate: _stage == SaleStage.sold ? _due : null,
      notes: t(_notes),
    );
  }

  Future<void> _save() async {
    final l = AppLocalizations.of(context);
    if (_netChangedSincePaid) {
      final yes = await _askNetChanged();
      if (yes == null || !mounted) return;
      if (yes) {
        _setPaidToNet();
      } else {
        setState(() => _paidAtNet = null);
      }
    }
    setState(() => _tried = true);
    if (_errQty(l) != null || _errFinal(l) != null || _errPaid(l) != null) {
      showNotice(context, l.saleFixErrors);
      return;
    }
    await ref.read(salesProvider.notifier).save(_build());
    if (!mounted) return;
    showNotice(context, l.saleSaved);
    if (widget.args.isNew) {
      context.go(Routes.sales);
    } else {
      context.pop();
    }
  }

  Future<void> _delete() async {
    final l = AppLocalizations.of(context);
    final ok = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: Text(l.saleDeleteTitle),
        content: Text(l.saleDeleteBody),
        actions: [
          TextButton(onPressed: () => Navigator.pop(c, false), child: Text(l.cancel)),
          FilledButton(
              key: const Key('confirm-delete'),
              style: FilledButton.styleFrom(backgroundColor: const Color(0xFFB71C1C), minimumSize: const Size(96, 48)),
              onPressed: () => Navigator.pop(c, true),
              child: Text(l.delete)),
        ],
      ),
    );
    if (ok != true || !mounted) return;
    await ref.read(salesProvider.notifier).delete(_d.id);
    if (mounted) context.pop();
  }

  Future<void> _partPayment() async {
    final v = await showDialog<double>(context: context, builder: (_) => const _PartPaymentDialog());
    if (v == null || !mounted) return;
    final net = _net ?? 0;
    final total = _paidV + v > net ? net : _paidV + v;
    setState(() {
      _paid.text = _num(total);
      _paidAtNet = total == net ? net : null;
    });
  }

  Future<void> _pickDate({required bool due}) async {
    final now = ref.read(clockProvider)();
    final init = due ? (_due ?? now) : _date;
    final d = await showDatePicker(
      context: context,
      initialDate: init,
      firstDate: DateTime(now.year - 3),
      lastDate: DateTime(now.year + 2),
    );
    if (d == null) return;
    setState(() {
      if (due) {
        _due = d;
      } else {
        _date = d;
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final existing = !widget.args.isNew && ref.watch(salesProvider).byId(_d.id) != null;
    final net = _net;
    final paid = _paidV;
    final status = paymentStatusFor(net == null ? 0 : paid, net);
    final sold = _stage == SaleStage.sold;
    final rows = ref.watch(nearbyPricesProvider((crop: _crop, variety: null, radiusKm: kOfferMandiRadiusKm))).value?.value ??
        const <PriceRow>[];

    InputDecoration dec(String label, {String? err, String? prefix}) =>
        InputDecoration(labelText: label, errorText: _tried ? err : null, prefixText: prefix, errorMaxLines: 2);
    Widget gap([double h = 12]) => SizedBox(height: h);
    final numFmt = [FilteringTextInputFormatter.allow(RegExp(r'[0-9.,]'))];
    const numKb = TextInputType.numberWithOptions(decimal: true);

    return Scaffold(
      appBar: AppBar(
        title: Text(widget.args.isNew ? l.saleNewTitle : l.saleEditTitle),
        actions: [
          if (existing)
            IconButton(key: const Key('share-sale'), tooltip: l.shareSummary, iconSize: 28,
                icon: const Icon(Icons.share), onPressed: () => showShareDialog(context, ref, _build())),
          if (existing)
            IconButton(key: const Key('delete-sale'), tooltip: l.delete, iconSize: 28,
                icon: const Icon(Icons.delete_outline), onPressed: _delete),
        ],
      ),
      body: ListView(
        key: const Key('sale-form'),
        padding: const EdgeInsets.fromLTRB(14, 12, 14, 40),
        children: [
          SegmentedButton<SaleStage>(
            key: const Key('sale-stage'),
            segments: [
              ButtonSegment(value: SaleStage.offer, label: Text(l.stageOffer, key: const Key('stage-offer'))),
              ButtonSegment(value: SaleStage.sold, label: Text(l.stageSold, key: const Key('stage-sold'))),
            ],
            selected: {_stage},
            style: const ButtonStyle(minimumSize: WidgetStatePropertyAll(Size(0, 52))),
            onSelectionChanged: (s) => setState(() {
              _stage = s.first;
              if (_stage == SaleStage.sold && _final.text.isEmpty) _final.text = _offer.text;
            }),
          ),
          gap(),
          _TapField(key: const Key('sale-date'), icon: Icons.event, text: l.saleDateLabel(formatDay(_date)),
              onTap: () => _pickDate(due: false)),
          gap(),
          DropdownButtonFormField<String>(
            key: const Key('sale-crop'),
            initialValue: _crop,
            decoration: InputDecoration(labelText: l.saleCrop),
            style: appFont(const TextStyle(fontSize: 18, color: Colors.black)),
            items: [for (final c in kCrops) DropdownMenuItem(value: c, child: Text(cropLabel(l, c)))],
            onChanged: (c) => setState(() => _crop = c ?? _crop),
          ),
          gap(),
          Row(children: [
            Expanded(child: TextField(controller: _variety, style: const TextStyle(fontSize: 18),
                decoration: InputDecoration(labelText: l.saleVariety))),
            const SizedBox(width: 10),
            Expanded(child: TextField(controller: _grade, style: const TextStyle(fontSize: 18),
                decoration: InputDecoration(labelText: l.offerGrade))),
          ]),
          gap(),
          _TapField(
            key: const Key('sale-mandi'),
            icon: Icons.storefront,
            text: _mandiId == null ? l.pickMandi : l.offerMandi(_mandiName ?? ''),
            onTap: () async {
              final m = await pickMandi(context, withData: rows);
              if (m != null) {
                setState(() {
                  _mandiId = m.id;
                  _mandiName = m.name;
                });
              }
            },
            trailing: _mandiId == null
                ? null
                : IconButton(tooltip: l.clear, icon: const Icon(Icons.close),
                    onPressed: () => setState(() {
                      _mandiId = null;
                      _mandiName = null;
                    })),
          ),
          if (_mandiId == null) ...[
            gap(8),
            TextField(key: const Key('sale-mandi-text'), controller: _mandiText, style: const TextStyle(fontSize: 18),
                decoration: InputDecoration(labelText: l.saleMandiText)),
          ],
          gap(),
          TextField(
            key: const Key('sale-trader'),
            controller: _trader,
            style: const TextStyle(fontSize: 18),
            decoration: InputDecoration(labelText: l.saleTrader, helperText: l.saleTraderPrivate, helperMaxLines: 2),
          ),
          gap(),
          TextField(
            key: const Key('sale-qty'),
            controller: _qty,
            keyboardType: numKb,
            inputFormatters: numFmt,
            style: const TextStyle(fontSize: 18),
            decoration: dec(l.offerQuantity, err: _errQty(l)),
            onChanged: (_) => setState(() {}),
          ),
          gap(),
          TextField(
            key: const Key('sale-offer'),
            controller: _offer,
            keyboardType: numKb,
            inputFormatters: numFmt,
            style: const TextStyle(fontSize: 18),
            decoration: dec(l.offerPriceLabel, prefix: '₹ '),
            onChanged: (_) => setState(() {}),
          ),
          if (_d.referenceModal != null) ...[
            gap(6),
            Text(l.saleReference(formatRupees(_d.referenceModal!),
                _d.referenceDate == null ? '' : formatDay(_d.referenceDate!)),
                key: const Key('sale-reference'), style: TextStyle(fontSize: 15, color: Colors.grey.shade800)),
          ],
          if (sold) ...[
            gap(),
            TextField(
              key: const Key('sale-final'),
              controller: _final,
              keyboardType: numKb,
              inputFormatters: numFmt,
              style: const TextStyle(fontSize: 18),
              decoration: dec(l.saleFinalPrice, err: _errFinal(l), prefix: '₹ '),
              onChanged: (_) => setState(() {}),
            ),
            gap(16),
            Text(l.deductionsTitle, style: Theme.of(context).textTheme.titleMedium),
            for (final (i, d) in _deds.indexed)
              Padding(
                padding: const EdgeInsets.only(top: 8),
                child: Row(children: [
                  Expanded(
                    flex: 5,
                    child: DropdownButtonFormField<String>(
                      key: Key('ded-label-$i'),
                      initialValue: kDeductionLabels.contains(d.label) ? d.label : 'other',
                      isExpanded: true,
                      style: appFont(const TextStyle(fontSize: 16, color: Colors.black)),
                      items: [for (final x in kDeductionLabels) DropdownMenuItem(value: x, child: Text(deductionLabel(l, x)))],
                      onChanged: (v) => setState(() => d.label = v ?? d.label),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    flex: 4,
                    child: TextField(
                      key: Key('ded-amount-$i'),
                      controller: d.ctrl,
                      keyboardType: numKb,
                      inputFormatters: numFmt,
                      style: const TextStyle(fontSize: 16),
                      decoration: const InputDecoration(prefixText: '₹ '),
                      onChanged: (_) => setState(() {}),
                    ),
                  ),
                  IconButton(
                    key: Key('ded-remove-$i'),
                    tooltip: l.remove,
                    icon: const Icon(Icons.remove_circle_outline),
                    onPressed: () => setState(() => _deds.removeAt(i).ctrl.dispose()),
                  ),
                ]),
              ),
            Align(
              alignment: AlignmentDirectional.centerStart,
              child: TextButton.icon(
                key: const Key('ded-add'),
                icon: const Icon(Icons.add),
                label: Text(l.deductionAdd, style: const TextStyle(fontSize: 16)),
                onPressed: () => setState(() => _deds.add(_DedRow(
                    kDeductionLabels.firstWhere((x) => !_deds.any((d) => d.label == x), orElse: () => 'other'), null))),
              ),
            ),
            Container(
              key: const Key('sale-net'),
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(color: const Color(0xFFE8F5E9), borderRadius: BorderRadius.circular(8)),
              child: Text(
                net == null
                    ? l.saleNetUnknown
                    : l.saleNet(formatRupees(net), formatRupees(_finalV! * (_qtyV ?? 0)), formatRupees(sumDeductions(_dedList))),
                style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w600),
              ),
            ),
            gap(16),
            Text(l.paymentTitle, style: Theme.of(context).textTheme.titleMedium),
            gap(8),
            if (_netChangedSincePaid)
              Container(
                key: const Key('net-changed'),
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: const Color(0xFFFFF8E1),
                  border: Border.all(color: const Color(0xFF7A4F00), width: 1.5),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                  Text(l.netChangedAsk(formatRupees(net!)), style: const TextStyle(fontSize: 17)),
                  const SizedBox(height: 8),
                  Wrap(spacing: 8, runSpacing: 8, alignment: WrapAlignment.end, children: [
                    OutlinedButton(key: const Key('net-changed-no'),
                        onPressed: () => setState(() => _paidAtNet = null), child: Text(l.no)),
                    FilledButton(key: const Key('net-changed-yes'),
                        style: FilledButton.styleFrom(minimumSize: const Size(96, 48)),
                        onPressed: _setPaidToNet, child: Text(l.yes)),
                  ]),
                ]),
              )
            else if (_errPaid(l) == null)
              Wrap(spacing: 8, runSpacing: 8, crossAxisAlignment: WrapCrossAlignment.center, children: [
                StatusChip(paymentLabel(l, status), key: const Key('sale-pay-status'), color: kPayColors[status]!),
                if (net != null)
                  Text(l.saleBalance(formatRupees((net - paid).clamp(0, net))), key: const Key('sale-balance'),
                      style: const TextStyle(fontSize: 16)),
              ]),
            gap(8),
            TextField(
              key: const Key('sale-paid'),
              controller: _paid,
              keyboardType: numKb,
              inputFormatters: numFmt,
              style: const TextStyle(fontSize: 18),
              // shown at once (not only after Save): the status above is hidden while it is wrong
              decoration: InputDecoration(labelText: l.saleAmountPaid, errorText: _netChangedSincePaid ? null : _errPaid(l),
                  prefixText: '₹ ', errorMaxLines: 2),
              onChanged: (v) => setState(() {
                final n = _net;
                _paidAtNet = n != null && (_paidV - n).abs() < 0.005 ? n : null;
              }),
            ),
            gap(8),
            Wrap(spacing: 8, runSpacing: 8, children: [
              OutlinedButton.icon(
                key: const Key('mark-paid'),
                icon: const Icon(Icons.done_all),
                label: Text(l.markPaid),
                onPressed: net == null ? null : _setPaidToNet,
              ),
              OutlinedButton.icon(
                key: const Key('part-payment'),
                icon: const Icon(Icons.payments_outlined),
                label: Text(l.partPayment),
                onPressed: net == null ? null : _partPayment,
              ),
            ]),
            gap(),
            _TapField(
              key: const Key('sale-due'),
              icon: Icons.event_available,
              text: _due == null ? l.saleDueNone : l.saleDue(formatDay(_due!)),
              onTap: () => _pickDate(due: true),
              trailing: _due == null
                  ? null
                  : IconButton(tooltip: l.clear, icon: const Icon(Icons.close), onPressed: () => setState(() => _due = null)),
            ),
          ],
          gap(),
          TextField(controller: _notes, maxLines: 3, maxLength: 500, style: const TextStyle(fontSize: 17),
              decoration: InputDecoration(labelText: l.saleNotes)),
          gap(),
          FilledButton.icon(key: const Key('save-sale'), icon: const Icon(Icons.save), label: Text(l.save), onPressed: _save),
        ],
      ),
    );
  }
}

class _PartPaymentDialog extends StatefulWidget {
  const _PartPaymentDialog();
  @override
  State<_PartPaymentDialog> createState() => _PartPaymentDialogState();
}

class _PartPaymentDialogState extends State<_PartPaymentDialog> {
  final _c = TextEditingController();

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    return AlertDialog(
      title: Text(l.partPaymentTitle),
      content: TextField(
        key: const Key('part-amount'),
        controller: _c,
        autofocus: true,
        keyboardType: const TextInputType.numberWithOptions(decimal: true),
        inputFormatters: [FilteringTextInputFormatter.allow(RegExp(r'[0-9.,]'))],
        style: const TextStyle(fontSize: 20),
        decoration: InputDecoration(labelText: l.partPaymentAmount, prefixText: '₹ '),
      ),
      actions: [
        TextButton(onPressed: () => Navigator.pop(context), child: Text(l.cancel)),
        FilledButton(
            key: const Key('part-ok'),
            style: FilledButton.styleFrom(minimumSize: const Size(96, 48)),
            onPressed: () => Navigator.pop(context, parseAmount(_c.text)),
            child: Text(l.save)),
      ],
    );
  }
}

/// Big tappable row that looks like a field (date, mandi).
class _TapField extends StatelessWidget {
  const _TapField({super.key, required this.icon, required this.text, required this.onTap, this.trailing});
  final IconData icon;
  final String text;
  final VoidCallback onTap;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) => InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(4),
        child: Container(
          constraints: const BoxConstraints(minHeight: 58),
          padding: const EdgeInsets.symmetric(horizontal: 12),
          decoration: BoxDecoration(border: Border.all(color: Colors.grey.shade700), borderRadius: BorderRadius.circular(4)),
          child: Row(children: [
            Icon(icon, size: 24),
            const SizedBox(width: 10),
            Expanded(child: Text(text, style: const TextStyle(fontSize: 18))),
            ?trailing,
          ]),
        ),
      );
}

/// "Share summary": optional trader name, then the Android share sheet.
Future<void> showShareDialog(BuildContext context, WidgetRef ref, Sale s) async {
  final l = AppLocalizations.of(context);
  final hasTrader = s.traderName?.trim().isNotEmpty ?? false;
  var withTrader = false;
  final go = await showDialog<bool>(
    context: context,
    builder: (c) => StatefulBuilder(
      builder: (c, set) => AlertDialog(
        title: Text(l.shareSummary),
        content: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(l.shareIntro, style: const TextStyle(fontSize: 16)),
          if (hasTrader)
            CheckboxListTile(
              key: const Key('share-trader'),
              contentPadding: EdgeInsets.zero,
              value: withTrader,
              onChanged: (v) => set(() => withTrader = v ?? false),
              title: Text(l.shareIncludeTrader, style: const TextStyle(fontSize: 16)),
              controlAffinity: ListTileControlAffinity.leading,
            ),
        ]),
        actions: [
          TextButton(onPressed: () => Navigator.pop(c, false), child: Text(l.cancel)),
          FilledButton(
              key: const Key('share-go'),
              style: FilledButton.styleFrom(minimumSize: const Size(96, 48)),
              onPressed: () => Navigator.pop(c, true),
              child: Text(l.share)),
        ],
      ),
    ),
  );
  if (go != true) return;
  final text = buildShareText(l, s, includeTrader: withTrader);
  await ref.read(sharerProvider).share(text);
}

String buildShareText(AppLocalizations l, Sale s, {bool includeTrader = false}) => shareText(
      s,
      ShareLabels(
        title: l.shareTitle,
        crop: l.saleCrop,
        quantity: l.shareQuantity,
        price: s.finalPrice != null ? l.shareFinalPrice : l.shareOfferPrice,
        net: l.shareNet,
        payment: l.sharePayment,
        date: l.shareDate,
        mandi: l.shareMandi,
        trader: l.saleTrader,
        q: l.unitQ,
      ),
      cropName: cropLabel(l, s.crop),
      paymentText: s.stage == SaleStage.offer
          ? l.stageOffer
          : '${paymentLabel(l, s.paymentStatus)}'
              '${s.paymentStatus == PaymentStatus.partial ? ' (${formatRupees(s.amountPaid)} / ${formatRupees(s.netReceived ?? 0)})' : ''}',
      includeTrader: includeTrader,
    );

/// "30 q" for list rows.
String qText(AppLocalizations l, double q) => '${fmtQ(q)} ${l.unitQ}';
