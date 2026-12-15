import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/crops.dart';
import '../../core/errors.dart';
import '../../core/router.dart';
import '../alerts/rule_form_screen.dart' show RuleFormArgs;
import '../mandi_status/status_providers.dart' show MandiIds;
import '../mandi_status/status_widgets.dart' show LiveStatusBadge;
import '../../l10n/app_localizations.dart';
import '../auth/session.dart';
import '../pooling/pooling_logic.dart' show sortMandisByDistance;
import '../pooling/pooling_models.dart' show Mandi;
import '../pooling/pooling_providers.dart' show mandiDirectoryProvider;
import '../pooling/pooling_ui.dart' show pickMandi;
import 'price_logic.dart';
import 'price_models.dart';
import 'price_providers.dart';
import 'price_widgets.dart';
import '../voice/voice_sheet.dart' show VoiceMicButton;
import '../../core/districts.dart';

/// Mandis tab: crop -> variety -> nearby mandis with latest prices.
class MandisPage extends ConsumerWidget {
  const MandisPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = AppLocalizations.of(context);
    final crop = ref.watch(currentCropProvider);
    final variety = ref.watch(rememberedVarietyProvider(crop));
    final sort = ref.watch(priceSortProvider);
    final radius = ref.watch(radiusProvider);
    final PriceQuery q = (crop: crop, variety: variety, radiusKm: radius);
    final prices = ref.watch(nearbyPricesProvider(q));
    final origin = ref.watch(originProvider);
    final noOrigin = origin.hasValue && origin.value == null;

    Future<void> refresh() async {
      ref.invalidate(varietiesProvider((crop: crop, radiusKm: radius)));
      ref.invalidate(nearbyPricesProvider(q));
      try {
        final r = await ref.read(nearbyPricesProvider(q).future);
        if (r.offline && context.mounted) showNotice(context, l.refreshNeedsInternet);
      } catch (_) {}
    }

    return Scaffold(
      appBar: AppBar(title: Text(l.pricesTitle)),
      floatingActionButton: const VoiceMicButton(),
      body: Column(
        children: [
          ChipRow<String>(
            keyPrefix: 'crop',
            items: ref.watch(cropOrderProvider),
            selected: crop,
            label: (c) => cropLabel(l, c),
            onSelected: (c) => ref.read(selectedCropProvider.notifier).set(c),
          ),
          _VarietyChips(crop: crop, radiusKm: radius, selected: variety),
          Padding(
            padding: const EdgeInsets.fromLTRB(12, 4, 12, 4),
            child: Row(children: [
              Expanded(
                child: MenuField<PriceSort>(
                  key: const Key('sort-menu'),
                  icon: Icons.swap_vert,
                  tooltip: l.sortLabel,
                  label: sort == PriceSort.nearest ? l.sortNearest : l.sortHighest,
                  items: [
                    (PriceSort.nearest, l.sortNearest, const Key('sort-nearest')),
                    (PriceSort.highestPrice, l.sortHighest, const Key('sort-highest')),
                  ],
                  onSelected: (s) => ref.read(priceSortProvider.notifier).set(s),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: MenuField<int>(
                  key: const Key('radius-menu'),
                  icon: Icons.radar,
                  tooltip: l.distanceLabel,
                  label: radiusLabel(l, radius),
                  items: [
                    for (final km in kRadiusChoices)
                      (km ?? 0, radiusLabel(l, km), Key('radius-${km ?? 'all'}')),
                  ],
                  onSelected: (km) => ref.read(radiusProvider.notifier).set(km == 0 ? null : km),
                ),
              ),
            ]),
          ),
          if (noOrigin) _InfoBar(key: const Key('no-location'), text: l.pricesNeedLocation),
          if (prices.hasValue) CachedBanner(prices.value!),
          Expanded(
            child: RefreshIndicator(
              onRefresh: refresh,
              child: _PriceList(
                prices: prices,
                sort: sort,
                allVarieties: variety == null,
                crop: crop,
                radiusKm: radius,
                // with "All AP+TS" (or no location to measure from) unverified mandis are listed normally
                splitUnverified: radius != null && !noOrigin,
                onRetry: refresh,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

String radiusLabel(AppLocalizations l, int? km) => km == null ? l.radiusAll : l.radiusWithin(km);

class _VarietyChips extends ConsumerWidget {
  const _VarietyChips({required this.crop, required this.radiusKm, required this.selected});
  final String crop;
  final int? radiusKm;
  final String? selected;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = AppLocalizations.of(context);
    final seen = ref.watch(varietiesProvider((crop: crop, radiusKm: radiusKm))).value?.value ??
        const <VarietyCount>[];
    final items = <String?>[
      null,
      ...seen.map((v) => v.variety),
      // a remembered variety with no recent data still shows, so the farmer sees why
      if (selected != null && !seen.any((v) => v.variety == selected)) selected,
    ];
    return ChipRow<String?>(
      keyPrefix: 'variety',
      items: items,
      selected: selected,
      label: (v) => v ?? l.allVarieties,
      onSelected: (v) => ref.read(sessionProvider.notifier).setCropVariety(crop, v),
    );
  }
}

/// Outlined button that opens a menu of choices (big touch target, one line).
class MenuField<T> extends StatelessWidget {
  const MenuField({super.key, required this.icon, required this.tooltip, required this.label,
      required this.items, required this.onSelected});
  final IconData icon;
  final String tooltip, label;
  final List<(T, String, Key)> items;
  final ValueChanged<T> onSelected;

  @override
  Widget build(BuildContext context) => PopupMenuButton<T>(
        tooltip: tooltip,
        onSelected: onSelected,
        itemBuilder: (_) => [
          for (final (v, text, k) in items)
            PopupMenuItem<T>(key: k, value: v, height: 56, child: Text(text, style: const TextStyle(fontSize: 18))),
        ],
        child: Container(
          height: 52,
          padding: const EdgeInsets.symmetric(horizontal: 10),
          decoration: BoxDecoration(
            border: Border.all(color: const Color(0xFF1B5E20), width: 2),
            borderRadius: BorderRadius.circular(26),
          ),
          child: Row(children: [
            Icon(icon, size: 22),
            const SizedBox(width: 6),
            Expanded(
              child: Text(label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w600)),
            ),
            const Icon(Icons.arrow_drop_down, size: 26),
          ]),
        ),
      );
}

class _InfoBar extends StatelessWidget {
  const _InfoBar({super.key, required this.text});
  final String text;

  @override
  Widget build(BuildContext context) => Container(
        width: double.infinity,
        color: Colors.blue.shade50,
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
        child: Text(text, style: const TextStyle(fontSize: 15)),
      );
}

/// Tappable search box: find any mandi by name or district and open its page.
class MandiSearchBox extends ConsumerWidget {
  const MandiSearchBox({super.key, required this.crop});
  final String crop;

  Future<void> _open(BuildContext context, WidgetRef ref) async {
    final l = AppLocalizations.of(context);
    try {
      // saved list on the phone (refetched at most daily) -> works offline
      final all = (await ref.read(mandiDirectoryProvider.future)).mandis;
      final o = ref.read(originProvider).value;
      if (!context.mounted) return;
      final m = await pickMandi(context, sortMandisByDistance(all, o?.$1, o?.$2), lat: o?.$1, lng: o?.$2);
      if (m == null || !context.mounted) return;
      final km = m.locationVerified && o != null ? haversineKm(o.$1, o.$2, m.lat!, m.lng!) : null;
      context.push('${Routes.mandis}/mandi/${m.id}', extra: MandiDetailArgs.fromMandi(m, crop: crop, distanceKm: km));
    } catch (e) {
      ref.invalidate(mandiDirectoryProvider);
      if (context.mounted) {
        showNotice(context, isNetworkError(e) ? l.searchNeedsInternet : friendlyError(l, e));
      }
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = AppLocalizations.of(context);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: InkWell(
        key: const Key('open-mandi-search'),
        borderRadius: BorderRadius.circular(8),
        onTap: () => _open(context, ref),
        child: InputDecorator(
          decoration: const InputDecoration(prefixIcon: Icon(Icons.search)),
          child: Text(l.searchMandi, style: TextStyle(fontSize: 18, color: Colors.grey.shade800)),
        ),
      ),
    );
  }
}

class _PriceList extends StatelessWidget {
  const _PriceList({
    required this.prices,
    required this.sort,
    required this.allVarieties,
    required this.crop,
    required this.radiusKm,
    required this.splitUnverified,
    required this.onRetry,
  });
  final AsyncValue<Cached<List<PriceRow>>> prices;
  final PriceSort sort;
  final bool allVarieties, splitUnverified;
  final String crop;
  final int? radiusKm;
  final Future<void> Function() onRetry;

  List<Widget> _cards(List<PriceRow> rows, MandiIds among) => allVarieties
      ? [for (final g in groupByMandi(rows, sort)) _GroupCard(group: g, crop: crop, among: among)]
      : [for (final r in sortRows(rows, sort)) _RowCard(row: r, crop: crop, among: among)];

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final children = <Widget>[MandiSearchBox(crop: crop)];
    switch (prices) {
      case AsyncValue(:final value?):
        final rows = value.value;
        // one live-status call for every mandi on the list
        final among = MandiIds(rows.map((r) => r.mandiId));
        final main = splitUnverified ? rows.where((r) => r.distanceKm != null).toList() : rows;
        final hidden = splitUnverified ? rows.where((r) => r.distanceKm == null).toList() : const <PriceRow>[];
        if (main.isEmpty) {
          children.add(Padding(
            padding: const EdgeInsets.all(24),
            child: Text(radiusKm == null ? l.noPricesNearby : l.noPricesInRadius(radiusKm!),
                key: const Key('no-prices'), textAlign: TextAlign.center, style: const TextStyle(fontSize: 18)),
          ));
        }
        children.addAll(_cards(main, among));
        if (hidden.isNotEmpty) {
          final n = hidden.map((r) => r.mandiId).toSet().length;
          children.add(Card(
            margin: const EdgeInsets.only(top: 12),
            child: ExpansionTile(
              key: const Key('unverified-section'),
              initiallyExpanded: false,
              leading: const Icon(Icons.location_off),
              title: Text(l.unverifiedSection(n), style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w600)),
              childrenPadding: const EdgeInsets.symmetric(horizontal: 8),
              children: _cards(hidden, among),
            ),
          ));
        }
      case AsyncValue(:final error?):
        children.add(ErrorRetry(message: friendlyError(l, error), onRetry: onRetry));
      default:
        children.add(const Padding(padding: EdgeInsets.all(32), child: Center(child: CircularProgressIndicator())));
    }
    return ListView(
      key: const Key('price-list'),
      physics: const AlwaysScrollableScrollPhysics(),
      padding: const EdgeInsets.fromLTRB(12, 4, 12, 96), // room for the mic button
      children: children,
    );
  }
}

void _openMandi(BuildContext context, PriceRow r, String crop, String? variety) => context.push(
      '${Routes.mandis}/mandi/${r.mandiId}',
      extra: MandiDetailArgs.fromRow(r, crop: crop, variety: variety ?? r.variety),
    );

/// What the detail screen needs up front: header info + preselected chart series.
class MandiDetailArgs {
  const MandiDetailArgs({
    required this.crop,
    this.variety,
    required this.mandiName,
    this.district = '',
    this.state = '',
    this.lat,
    this.lng,
    this.locationVerified = false,
    this.distanceKm,
  });

  factory MandiDetailArgs.fromRow(PriceRow r, {required String crop, String? variety}) => MandiDetailArgs(
        crop: crop, variety: variety, mandiName: r.mandiName, district: r.district, state: r.state,
        lat: r.lat, lng: r.lng, locationVerified: r.locationVerified, distanceKm: r.distanceKm);

  factory MandiDetailArgs.fromMandi(Mandi m, {required String crop, double? distanceKm}) => MandiDetailArgs(
        crop: crop, mandiName: m.name, district: m.district, state: m.state, lat: m.lat, lng: m.lng,
        locationVerified: m.locationVerified, distanceKm: distanceKm);

  final String crop;
  final String? variety;
  final String mandiName, district, state;
  final double? lat, lng;
  final bool locationVerified;
  final double? distanceKm;
}

class _MandiTitle extends StatelessWidget {
  const _MandiTitle(this.r);
  final PriceRow r;

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Text(r.mandiName, style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w700)),
      const SizedBox(height: 2),
      Row(children: [
        Icon(r.distanceKm == null ? Icons.location_off : Icons.place, size: 18, color: Colors.grey.shade700),
        const SizedBox(width: 4),
        Flexible(
          child: Text('${shownDistrict(context, r.district)} · ${distanceText(l, r)}',
              style: TextStyle(fontSize: 15, color: Colors.grey.shade800)),
        ),
      ]),
    ]);
  }
}

/// One price (one variety + grade) at one mandi.
class _RowCard extends StatelessWidget {
  const _RowCard({required this.row, required this.crop, required this.among});
  final PriceRow row;
  final String crop;
  final MandiIds among;

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final r = row;
    return Card(
      key: Key('price-row-${r.mandiId}-${r.variety}-${r.grade}'),
      margin: const EdgeInsets.symmetric(vertical: 6),
      child: InkWell(
        onTap: () => _openMandi(context, r, crop, r.variety),
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Expanded(child: _MandiTitle(r)),
              const SizedBox(width: 8),
              Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
                Text(formatRupees(r.modalPrice),
                    style: const TextStyle(fontSize: 26, fontWeight: FontWeight.w800)),
                Text(l.perQuintal, style: TextStyle(fontSize: 13, color: Colors.grey.shade700)),
              ]),
            ]),
            LiveStatusBadge(mandiId: r.mandiId, among: among),
            const SizedBox(height: 8),
            VarietyGrade(r.variety, r.grade),
            if (r.minPrice != null && r.maxPrice != null)
              Text(l.minMaxRange(formatRange(r.minPrice!, r.maxPrice!)),
                  style: TextStyle(fontSize: 15, color: Colors.grey.shade800)),
            const SizedBox(height: 4),
            Row(children: [
              Expanded(child: FreshnessLabel(r.arrivalDate)),
              _AlertMe(key: Key('alert-me-${r.mandiId}-${r.variety}-${r.grade}'), row: r, crop: crop, variety: r.variety),
            ]),
          ]),
        ),
      ),
    );
  }
}

/// "All varieties": one card per mandi with the range and every variety + grade.
/// The card's price date is the newest one; an older row shows its own date + age.
class _GroupCard extends StatelessWidget {
  const _GroupCard({required this.group, required this.crop, required this.among});
  final MandiGroup group;
  final String crop;
  final MandiIds among;

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final g = group;
    return Card(
      key: Key('mandi-group-${g.mandiId}'),
      margin: const EdgeInsets.symmetric(vertical: 6),
      child: InkWell(
        onTap: () => _openMandi(context, g.first, crop, null),
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            _MandiTitle(g.first),
            LiveStatusBadge(mandiId: g.mandiId, among: among),
            const SizedBox(height: 6),
            Text(g.rangeText, style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w800)),
            Text('${l.varietyCount(g.varietyCount)} · ${l.perQuintal}',
                style: TextStyle(fontSize: 15, color: Colors.grey.shade800)),
            const SizedBox(height: 4),
            Row(children: [
              Expanded(child: FreshnessLabel(g.latestDate)),
              _AlertMe(key: Key('alert-me-${g.mandiId}'), row: g.first, crop: crop, variety: null),
            ]),
            const Divider(height: 16),
            for (final r in g.rows)
              Padding(
                key: Key('price-row-${r.mandiId}-${r.variety}-${r.grade}'),
                padding: const EdgeInsets.symmetric(vertical: 3),
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Row(children: [
                    Expanded(child: VarietyGrade(r.variety, r.grade, size: 16)),
                    const SizedBox(width: 8),
                    Text(formatRupees(r.modalPrice),
                        style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w700)),
                  ]),
                  if (r.arrivalDate != g.latestDate)
                    FreshnessLabel(r.arrivalDate,
                        compact: true, key: Key('row-date-${r.mandiId}-${r.variety}-${r.grade}')),
                ]),
              ),
          ]),
        ),
      ),
    );
  }
}

/// Bell on a price card: "Alert me when price goes above/below…" prefilled with this
/// mandi, crop, variety and price.
class _AlertMe extends StatelessWidget {
  const _AlertMe({super.key, required this.row, required this.crop, required this.variety});
  final PriceRow row;
  final String crop;
  final String? variety;

  @override
  Widget build(BuildContext context) => IconButton(
        tooltip: AppLocalizations.of(context).alertMeTooltip,
        icon: const Icon(Icons.add_alert_outlined, color: Color(0xFF1B5E20)),
        onPressed: () => context.push(Routes.alertRule,
            extra: RuleFormArgs(
              crop: crop,
              variety: variety,
              mandiId: row.mandiId,
              mandiName: row.mandiName,
              price: row.modalPrice,
            )),
      );
}
