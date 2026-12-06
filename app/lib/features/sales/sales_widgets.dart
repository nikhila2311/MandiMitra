import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:share_plus/share_plus.dart';

import '../../l10n/app_localizations.dart';
import '../pooling/pooling_models.dart' show Mandi;
import '../pooling/pooling_providers.dart' show mandisProvider;
import '../pooling/pooling_ui.dart' show fmtQ;
import '../prices/price_logic.dart';
import '../prices/price_models.dart';
import 'fair_price.dart';
import 'sale.dart';

// ------------------------------------------------------------------ share

abstract class Sharer {
  Future<void> share(String text);
}

class PlatformSharer implements Sharer {
  @override
  Future<void> share(String text) async {
    await SharePlus.instance.share(ShareParams(text: text));
  }
}

final sharerProvider = Provider<Sharer>((ref) => PlatformSharer());

// ------------------------------------------------------------------ labels

String verdictText(AppLocalizations l, Verdict v) => switch (v) {
      Verdict.fairOrBetter => l.verdictFair,
      Verdict.slightlyBelow => l.verdictSlightlyBelow,
      Verdict.belowTypical => l.verdictBelowTypical,
      Verdict.veryLow => l.verdictVeryLow,
    };

/// (background, border/foreground) per verdict. Foregrounds are >= 4.5:1 on the background.
(Color, Color) verdictColors(Verdict? v) => switch (v) {
      Verdict.fairOrBetter => (const Color(0xFFE8F5E9), const Color(0xFF1B5E20)),
      Verdict.slightlyBelow => (const Color(0xFFFFF8E1), const Color(0xFF7A4F00)),
      Verdict.belowTypical => (const Color(0xFFFFF3E0), const Color(0xFFB33C00)),
      Verdict.veryLow => (const Color(0xFFFFEBEE), const Color(0xFFB71C1C)),
      null => (const Color(0xFFF5F5F5), const Color(0xFF424242)),
    };

String paymentLabel(AppLocalizations l, PaymentStatus s) => switch (s) {
      PaymentStatus.pending => l.payPending,
      PaymentStatus.partial => l.payPartial,
      PaymentStatus.paid => l.payPaid,
    };

String stageLabel(AppLocalizations l, SaleStage s) => s == SaleStage.offer ? l.stageOffer : l.stageSold;

String deductionLabel(AppLocalizations l, String label) => switch (label) {
      'commission' => l.dedCommission,
      'hamali' => l.dedHamali,
      'weighing' => l.dedWeighing,
      'other' => l.dedOther,
      _ => label,
    };

String seasonLabel(AppLocalizations l, DateTime d) => switch (seasonOf(d)) {
      Season.kharif => l.seasonKharif(seasonYear(d)),
      Season.rabi => l.seasonRabi(seasonYear(d)),
      Season.summer => l.seasonSummer(seasonYear(d)),
    };

String filterLabel(AppLocalizations l, SalesFilter f) => switch (f) {
      SalesFilter.all => l.filterAll,
      SalesFilter.offer => l.stageOffer,
      SalesFilter.sold => l.stageSold,
      SalesFilter.pending => l.payPending,
      SalesFilter.partial => l.payPartial,
      SalesFilter.paid => l.payPaid,
      SalesFilter.overdue => l.overdue,
    };

/// "₹700 less per quintal = ₹21,000 less for 30 q" (or "more", or "same as").
String differenceText(AppLocalizations l, OfferAssessment a) {
  final d = a.diffPerQ!;
  if (d.round() == 0) return l.diffSame;
  final per = formatRupees(d.abs());
  final total = a.diffTotal == null ? null : formatRupees(a.diffTotal!.abs());
  final q = a.quantityQ == null ? '' : fmtQ(a.quantityQ!);
  if (d < 0) return total == null ? l.diffLessPerQ(per) : l.diffLessTotal(per, total, q);
  return total == null ? l.diffMorePerQ(per) : l.diffMoreTotal(per, total, q);
}

/// Small rounded status label.
class StatusChip extends StatelessWidget {
  const StatusChip(this.text, {super.key, required this.color, this.icon});
  final String text;
  final Color color;
  final IconData? icon;

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
        decoration: BoxDecoration(
          color: color.withValues(alpha: 0.1),
          border: Border.all(color: color, width: 1.5),
          borderRadius: BorderRadius.circular(12),
        ),
        child: Row(mainAxisSize: MainAxisSize.min, children: [
          if (icon != null) ...[Icon(icon, size: 16, color: color), const SizedBox(width: 4)],
          Flexible(child: Text(text, style: TextStyle(fontSize: 14, fontWeight: FontWeight.w600, color: color))),
        ]),
      );
}

const kPayColors = {
  PaymentStatus.pending: Color(0xFFB33C00),
  PaymentStatus.partial: Color(0xFF7A4F00),
  PaymentStatus.paid: Color(0xFF1B5E20),
};

// ------------------------------------------------------------------ verdict card

class VerdictCard extends StatelessWidget {
  const VerdictCard({super.key, required this.a, this.offline = false});
  final OfferAssessment a;
  final bool offline;

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final (bg, fg) = verdictColors(a.verdict);
    final r = a.reference;
    final body = const TextStyle(fontSize: 17, color: Colors.black);
    return Container(
      key: Key('verdict-${a.verdict?.name ?? 'none'}'),
      margin: const EdgeInsets.fromLTRB(12, 8, 12, 8),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(color: bg, border: Border.all(color: fg, width: 2), borderRadius: BorderRadius.circular(12)),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          Icon(switch (a.verdict) {
            Verdict.fairOrBetter => Icons.check_circle,
            Verdict.slightlyBelow => Icons.remove_circle,
            Verdict.belowTypical || Verdict.veryLow => Icons.warning_rounded,
            null => Icons.help_outline,
          }, color: fg, size: 30),
          const SizedBox(width: 8),
          Expanded(
            child: Text(a.verdict == null ? l.noRecentPriceHere : verdictText(l, a.verdict!),
                key: const Key('verdict-title'),
                style: TextStyle(fontSize: 21, fontWeight: FontWeight.w700, color: fg)),
          ),
        ]),
        if (offline) ...[
          const SizedBox(height: 6),
          Row(children: [
            const Icon(Icons.cloud_off, size: 18),
            const SizedBox(width: 6),
            Expanded(child: Text(l.offerOfflinePrices, key: const Key('verdict-offline'), style: const TextStyle(fontSize: 15))),
          ]),
        ],
        if (r != null) ...[
          const SizedBox(height: 10),
          Text(differenceText(l, a), key: const Key('verdict-diff'),
              style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w600, color: Colors.black)),
          const SizedBox(height: 8),
          Text(l.refModal(formatRupees(r.modal)), key: const Key('verdict-ref'), style: body),
          Text(l.refAt(r.mandiName, r.variety, r.grade), style: body),
          Text(l.priceDate(formatDay(r.date)), key: const Key('verdict-date'), style: body),
          if (r.min != null && r.max != null)
            Text(l.refRange(formatRange(r.min!, r.max!)), key: const Key('verdict-range'), style: body),
          if (a.stale)
            _Warn(l.refStale(formatDay(r.date)), key: const Key('verdict-stale')),
          if (a.gradeMismatch) _Warn(l.gradeDiffers(r.grade), key: const Key('verdict-grade')),
          if (a.trend != null) _TrendLine(a.trend!, a.trendChange!),
        ],
        const SizedBox(height: 6),
        Text(
          a.nearbyMedian == null ? l.nearbyNone : l.nearbyMedian(formatRupees(a.nearbyMedian!), a.nearbyCount),
          key: const Key('verdict-nearby'),
          style: body,
        ),
        const Divider(height: 20),
        Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          const Icon(Icons.fact_check_outlined, size: 22),
          const SizedBox(width: 6),
          Expanded(child: Text(l.offerChecklist, key: const Key('verdict-checklist'),
              style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w600))),
        ]),
        const SizedBox(height: 4),
        Text(l.offerInfoOnly, style: TextStyle(fontSize: 14, color: Colors.grey.shade800)),
      ]),
    );
  }
}

class _Warn extends StatelessWidget {
  const _Warn(this.text, {super.key});
  final String text;
  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(top: 6),
        child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Icon(Icons.warning_amber_rounded, size: 20, color: Colors.orange.shade900),
          const SizedBox(width: 6),
          Expanded(child: Text(text, style: const TextStyle(fontSize: 16, color: Colors.black))),
        ]),
      );
}

class _TrendLine extends StatelessWidget {
  const _TrendLine(this.trend, this.change);
  final Trend trend;
  final double change;
  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final (icon, text) = switch (trend) {
      Trend.up => (Icons.trending_up, l.trendUp(formatRupees(change.abs()))),
      Trend.down => (Icons.trending_down, l.trendDown(formatRupees(change.abs()))),
      Trend.flat => (Icons.trending_flat, l.trendFlat),
    };
    return Padding(
      padding: const EdgeInsets.only(top: 6),
      child: Row(children: [
        Icon(icon, key: Key('trend-${trend.name}'), size: 24),
        const SizedBox(width: 6),
        Expanded(child: Text(text, style: const TextStyle(fontSize: 16, color: Colors.black))),
      ]),
    );
  }
}

// ------------------------------------------------------------------ mandi picker

/// Mandi chosen in the picker. [hasData]: recent price for the crop/variety.
class PickedMandi {
  const PickedMandi(this.id, this.name, {this.district = '', this.lat, this.lng, this.verified = false});
  final int id;
  final String name, district;
  final double? lat, lng;
  final bool verified;

  factory PickedMandi.fromRow(PriceRow r) =>
      PickedMandi(r.mandiId, r.mandiName, district: r.district, lat: r.lat, lng: r.lng, verified: r.locationVerified);
  factory PickedMandi.fromMandi(Mandi m) =>
      PickedMandi(m.id, m.name, district: m.district, lat: m.lat, lng: m.lng, verified: m.locationVerified);
}

/// Bottom sheet: mandis with a recent price first (nearest), search over all mandis.
Future<PickedMandi?> pickMandi(BuildContext context, {required List<PriceRow> withData}) =>
    showModalBottomSheet<PickedMandi>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (_) => _MandiPicker(withData: withData),
    );

class _MandiPicker extends ConsumerStatefulWidget {
  const _MandiPicker({required this.withData});
  final List<PriceRow> withData;
  @override
  ConsumerState<_MandiPicker> createState() => _MandiPickerState();
}

class _MandiPickerState extends ConsumerState<_MandiPicker> {
  String _q = '';

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final q = _q.trim().toLowerCase();
    final dataIds = {for (final r in widget.withData) r.mandiId};
    final seen = <int>{};
    final withData = [
      for (final r in widget.withData)
        if (seen.add(r.mandiId) && (q.isEmpty || '${r.mandiName} ${r.district}'.toLowerCase().contains(q))) r,
    ];
    final all = q.isEmpty
        ? const <Mandi>[]
        : (ref.watch(mandisProvider).value ?? const <Mandi>[])
            .where((m) => !dataIds.contains(m.id) && '${m.name} ${m.district}'.toLowerCase().contains(q))
            .take(50)
            .toList();
    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
      child: SizedBox(
        height: MediaQuery.sizeOf(context).height * 0.8,
        child: Column(children: [
          Padding(
            padding: const EdgeInsets.all(12),
            child: TextField(
              key: const Key('mandi-search'),
              autofocus: false,
              style: const TextStyle(fontSize: 18),
              decoration: InputDecoration(prefixIcon: const Icon(Icons.search), labelText: l.searchMandi),
              onChanged: (v) => setState(() => _q = v),
            ),
          ),
          Expanded(
            child: ListView(children: [
              for (final r in withData)
                ListTile(
                  key: Key('pick-mandi-${r.mandiId}'),
                  minTileHeight: 60,
                  leading: const Icon(Icons.storefront, color: Color(0xFF1B5E20)),
                  title: Text(r.mandiName, style: const TextStyle(fontSize: 18)),
                  subtitle: Text([
                    r.district,
                    if (r.distanceKm != null) l.distanceKm(r.distanceKm!.round().toString()),
                    formatRupees(r.modalPrice),
                  ].where((s) => s.isNotEmpty).join(' · ')),
                  onTap: () => Navigator.pop(context, PickedMandi.fromRow(r)),
                ),
              for (final m in all)
                ListTile(
                  key: Key('pick-mandi-${m.id}'),
                  minTileHeight: 60,
                  leading: const Icon(Icons.storefront_outlined),
                  title: Text(m.name, style: const TextStyle(fontSize: 18)),
                  subtitle: Text('${m.district} · ${l.chipNoData}'),
                  onTap: () => Navigator.pop(context, PickedMandi.fromMandi(m)),
                ),
              if (withData.isEmpty && all.isEmpty)
                Padding(padding: const EdgeInsets.all(24), child: Text(l.noMandiMatch, textAlign: TextAlign.center)),
            ]),
          ),
        ]),
      ),
    );
  }
}
