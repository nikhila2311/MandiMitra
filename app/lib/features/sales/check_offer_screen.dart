import 'package:flutter/services.dart' show FilteringTextInputFormatter;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/crops.dart';
import '../../core/router.dart';
import '../../core/locale.dart';
import '../../l10n/app_localizations.dart';
import '../forecast/forecast_card.dart';
import '../auth/session.dart';
import '../pooling/pooling_providers.dart' show clockProvider;
import '../prices/price_logic.dart';
import '../prices/price_models.dart';
import '../prices/price_providers.dart';
import '../prices/price_widgets.dart';
import 'fair_price.dart';
import 'sale.dart';
import 'sale_form_screen.dart';
import 'sales_widgets.dart';

/// Where "Check an offer" was opened from (mandi detail passes its mandi + crop;
/// the voice assistant also fills the quantity and the trader's offer).
class CheckOfferArgs {
  const CheckOfferArgs({this.mandi, this.crop, this.variety, this.quantityQ, this.offer});
  final PickedMandi? mandi;
  final String? crop, variety;
  final double? quantityQ, offer;
}

String _plain(double v) => v == v.roundToDouble() ? v.toInt().toString() : v.toString();

/// Mandis offered for the check: within this distance of the farmer.
const kOfferMandiRadiusKm = 150;

/// Accepts "26500", "26,500", "26500.50". Null when empty/invalid/<= 0.
double? parseAmount(String s) {
  final v = double.tryParse(s.replaceAll(',', '').trim());
  return v == null || v <= 0 || v.isNaN || v.isInfinite ? null : v;
}

class CheckOfferScreen extends ConsumerStatefulWidget {
  const CheckOfferScreen({super.key, this.args});
  final CheckOfferArgs? args;

  @override
  ConsumerState<CheckOfferScreen> createState() => _CheckOfferScreenState();
}

class _CheckOfferScreenState extends ConsumerState<CheckOfferScreen> {
  String get _cropKey => 'offer_crop:${ref.read(sessionProvider).userId ?? '-'}';
  String get _qtyKey => 'offer_qty:${ref.read(sessionProvider).userId ?? '-'}';

  late String _crop;
  String? _variety;
  PickedMandi? _mandi;
  final _grade = TextEditingController();
  late final TextEditingController _qty;
  final _offer = TextEditingController();

  @override
  void initState() {
    super.initState();
    final sp = ref.read(sharedPrefsProvider);
    final saved = sp.getString(_cropKey);
    _crop = widget.args?.crop ??
        (saved != null && kCrops.contains(saved) ? saved : ref.read(currentCropProvider));
    _variety = widget.args?.variety;
    _mandi = widget.args?.mandi;
    final q = widget.args?.quantityQ, o = widget.args?.offer;
    _qty = TextEditingController(text: q != null ? _plain(q) : (sp.getString(_qtyKey) ?? ''));
    if (o != null) _offer.text = _plain(o);
  }

  @override
  void dispose() {
    _grade.dispose();
    _qty.dispose();
    _offer.dispose();
    super.dispose();
  }

  void _setCrop(String c) {
    setState(() {
      _crop = c;
      _variety = null;
      if (widget.args?.mandi == null) _mandi = null;
    });
    ref.read(sharedPrefsProvider).setString(_cropKey, c);
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final now = ref.watch(clockProvider)();
    final crop = _crop;

    // variety: picked here, else remembered for the crop, else most common nearby
    final varieties = ref.watch(varietiesProvider((crop: crop, radiusKm: kOfferMandiRadiusKm))).value?.value ??
        const <VarietyCount>[];
    final variety = _variety ?? ref.watch(rememberedVarietyProvider(crop)) ??
        (varieties.isEmpty ? null : varieties.first.variety);
    final varietyItems = <String>[
      ...varieties.map((v) => v.variety),
      if (variety != null && !varieties.any((v) => v.variety == variety)) variety,
    ];

    // mandis with a recent price for crop + variety, nearest first
    final nearbyAsync = ref.watch(nearbyPricesProvider((crop: crop, variety: variety, radiusKm: kOfferMandiRadiusKm)));
    final nearbyRows = sortRows(
        (nearbyAsync.value?.value ?? const <PriceRow>[])
            .where((r) => daysOld(r.arrivalDate, now) <= kReferenceMaxDays)
            .toList(),
        PriceSort.nearest);
    final mandi = _mandi ?? (nearbyRows.isEmpty ? null : PickedMandi.fromRow(nearbyRows.first));

    final latestAsync = mandi == null ? null : ref.watch(mandiLatestProvider(mandi.id));
    final refRow = latestAsync?.value == null
        ? null
        : pickReferenceRow(latestAsync!.value!.value, crop: crop, variety: variety, grade: _grade.text);
    final history = mandi == null || variety == null
        ? const <HistoryPoint>[]
        : ref.watch(historyProvider((mandiId: mandi.id, crop: crop, variety: variety))).value?.value ??
            const <HistoryPoint>[];
    final nearbyModals = _nearbyModals(nearbyRows, mandi);

    final qty = parseAmount(_qty.text);
    final offer = parseAmount(_offer.text);
    final assessment = offer == null || mandi == null || (latestAsync?.isLoading ?? false) && refRow == null
        ? null
        : assessOffer(offer, refRow == null ? null : OfferReference.fromRow(refRow),
            now: now, quantityQ: qty, grade: _grade.text, nearbyModals: nearbyModals, history: history);
    final offline = (latestAsync?.value?.fromCache ?? false) || (nearbyAsync.value?.fromCache ?? false);

    return Scaffold(
      appBar: AppBar(title: Text(l.checkOfferTitle)),
      body: ListView(
        key: const Key('offer-list'),
        padding: const EdgeInsets.only(bottom: 32),
        children: [
          ChipRow<String>(
            keyPrefix: 'offer-crop',
            items: ref.watch(cropOrderProvider),
            selected: crop,
            label: (c) => cropLabel(l, c),
            onSelected: _setCrop,
          ),
          if (varietyItems.isNotEmpty)
            ChipRow<String>(
              keyPrefix: 'offer-variety',
              items: varietyItems,
              selected: variety ?? varietyItems.first,
              label: (v) => v,
              onSelected: (v) {
                setState(() => _variety = v);
                ref.read(sessionProvider.notifier).setCropVariety(crop, v);
              },
            ),
          Padding(
            padding: const EdgeInsets.fromLTRB(12, 8, 12, 0),
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              OutlinedButton.icon(
                key: const Key('offer-mandi'),
                style: OutlinedButton.styleFrom(
                    minimumSize: const Size.fromHeight(56), alignment: AlignmentDirectional.centerStart),
                icon: const Icon(Icons.storefront),
                label: Text(mandi == null ? l.pickMandi : l.offerMandi(mandi.name),
                    maxLines: 2, overflow: TextOverflow.ellipsis),
                onPressed: () async {
                  final m = await pickMandi(context, withData: nearbyRows);
                  if (m != null) setState(() => _mandi = m);
                },
              ),
              const SizedBox(height: 12),
              Row(children: [
                Expanded(
                  child: TextField(
                    key: const Key('offer-qty'),
                    controller: _qty,
                    keyboardType: const TextInputType.numberWithOptions(decimal: true),
                    inputFormatters: [FilteringTextInputFormatter.allow(RegExp(r'[0-9.,]'))],
                    style: const TextStyle(fontSize: 20),
                    decoration: InputDecoration(labelText: l.offerQuantity),
                    onChanged: (v) {
                      setState(() {});
                      ref.read(sharedPrefsProvider).setString(_qtyKey, v);
                    },
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: TextField(
                    key: const Key('offer-grade'),
                    controller: _grade,
                    style: const TextStyle(fontSize: 20),
                    decoration: InputDecoration(labelText: l.offerGrade),
                    onChanged: (_) => setState(() {}),
                  ),
                ),
              ]),
              const SizedBox(height: 12),
              TextField(
                key: const Key('offer-price'),
                controller: _offer,
                keyboardType: const TextInputType.numberWithOptions(decimal: true),
                inputFormatters: [FilteringTextInputFormatter.allow(RegExp(r'[0-9.,]'))],
                style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w600),
                decoration: InputDecoration(labelText: l.offerPriceLabel, prefixText: '₹ '),
                onChanged: (_) => setState(() {}),
              ),
            ]),
          ),
          if (mandi == null && nearbyAsync.hasValue)
            Padding(
              padding: const EdgeInsets.all(16),
              child: Text(l.noRecentPriceNearby, key: const Key('offer-no-mandi'), style: const TextStyle(fontSize: 17)),
            ),
          if (assessment != null) VerdictCard(a: assessment, offline: offline)
          else if (offer == null)
            Padding(
              padding: const EdgeInsets.all(16),
              child: Text(l.offerEnterPrice, style: TextStyle(fontSize: 16, color: Colors.grey.shade800)),
            )
          else if (latestAsync?.isLoading ?? false)
            const Padding(padding: EdgeInsets.all(24), child: Center(child: CircularProgressIndicator())),
          if (offer != null)
            Padding(
              padding: const EdgeInsets.fromLTRB(12, 4, 12, 0),
              child: FilledButton.icon(
                key: const Key('record-offer'),
                icon: const Icon(Icons.edit_note),
                label: Text(l.recordOffer),
                onPressed: () => context.push(Routes.sale,
                    extra: SaleFormArgs(
                      draft: _draft(crop: crop, variety: variety, mandi: mandi, qty: qty, offer: offer, ref: refRow, now: now),
                      isNew: true,
                    )),
              ),
            ),
          // sell now or wait, for the mandi + variety being checked
          if (mandi != null) ForecastCard(mandiId: mandi.id, crop: crop, variety: variety, quantityQ: qty),
        ],
      ),
    );
  }

  /// One modal per other mandi within [kNearbyRadiusKm] of [mandi] (or of the
  /// farmer, when the mandi's location isn't verified).
  List<double> _nearbyModals(List<PriceRow> rows, PickedMandi? mandi) {
    final byMandi = <int, List<double>>{};
    for (final r in rows) {
      if (r.mandiId == mandi?.id) continue;
      final double? km;
      if (mandi != null && mandi.verified && mandi.lat != null && r.locationVerified && r.lat != null) {
        km = haversineKm(mandi.lat!, mandi.lng!, r.lat!, r.lng!);
      } else {
        km = r.distanceKm;
      }
      if (km == null || km > kNearbyRadiusKm) continue;
      byMandi.putIfAbsent(r.mandiId, () => []).add(r.modalPrice);
    }
    return [for (final v in byMandi.values) v.reduce((a, b) => a + b) / v.length];
  }

  Sale _draft({required String crop, String? variety, PickedMandi? mandi, double? qty, required double offer,
      PriceRow? ref, required DateTime now}) {
    final uid = this.ref.read(sessionProvider).userId ?? '';
    final g = _grade.text.trim();
    return Sale(
      id: newUuid(),
      userId: uid,
      createdAt: now,
      updatedAt: now,
      saleDate: DateTime(now.year, now.month, now.day),
      crop: crop,
      variety: variety,
      grade: g.isEmpty ? null : g,
      mandiId: mandi?.id,
      mandiName: mandi?.name,
      quantityQ: qty ?? 0,
      offerPrice: offer,
      referenceModal: ref?.modalPrice,
      referenceDate: ref?.arrivalDate,
    );
  }
}
