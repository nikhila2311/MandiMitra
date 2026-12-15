import 'package:flutter/services.dart' show FilteringTextInputFormatter;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../core/crops.dart';
import '../../core/errors.dart';
import '../../core/router.dart';
import '../mandi_status/status_providers.dart' show MandiIds;
import '../mandi_status/status_widgets.dart' show LiveStatusBadge;
import '../../l10n/app_localizations.dart';
import '../auth/session.dart';
import '../forecast/forecast_card.dart';
import '../pooling/find_trips_screen.dart' show FindTripsArgs;
import '../pooling/pooling_models.dart' show Mandi;
import '../pooling/pooling_ui.dart' show fmtQ;
import '../prices/mandis_page.dart' show MenuField, radiusLabel;
import '../prices/price_logic.dart';
import '../prices/price_models.dart';
import '../prices/price_providers.dart';
import '../prices/price_widgets.dart';
import '../profile/location_service.dart';
import 'compare_logic.dart';
import 'compare_providers.dart';
import '../voice/voice_sheet.dart' show VoiceMicButton;
import '../../core/districts.dart';

/// "₹4,83,000" / "−₹34,000".
String rupeesSigned(int v) => v < 0 ? '−${formatRupees(-v)}' : formatRupees(v);

String durationText(AppLocalizations l, double minutes) {
  final d = splitDuration(minutes);
  if (d.hours == 0) return l.durationMinutes(d.minutes);
  return d.minutes == 0 ? l.durationHours(d.hours) : l.durationHoursMinutes(d.hours, d.minutes);
}

String _num(double v) => v == v.roundToDouble() ? v.toInt().toString() : v.toStringAsFixed(2).replaceFirst(RegExp(r'0$'), '');

/// Compare tab: where do I get the most money after costs?
class ComparePage extends ConsumerWidget {
  const ComparePage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = AppLocalizations.of(context);
    final crop = ref.watch(currentCropProvider);
    final origin = ref.watch(compareOriginProvider);
    final variety = ref.watch(compareVarietyProvider(crop));
    final radius = ref.watch(compareRadiusProvider);

    Future<void> refresh() async {
      ref.invalidate(varietiesProvider((crop: crop, radiusKm: compareVarietyRadius(radius))));
      ref.invalidate(vehicleTypesProvider);
      ref.invalidate(costDefaultsProvider(crop));
      final o = origin.value, v = variety.value;
      if (o != null && v != null) {
        final q = (crop: crop, variety: v, lat: o.$1, lng: o.$2, radiusKm: radius);
        ref.invalidate(compareDataProvider(q));
        try {
          final r = await ref.read(compareDataProvider(q).future);
          if (r.offline && context.mounted) showNotice(context, l.refreshNeedsInternet);
        } catch (_) {}
      }
    }

    return Scaffold(
      appBar: AppBar(title: Text(l.compareTitle)),
      floatingActionButton: const VoiceMicButton(),
      body: Column(
        children: [
          Expanded(
            child: RefreshIndicator(
              onRefresh: refresh,
              child: ListView(
                key: const Key('compare-list'),
                padding: const EdgeInsets.only(bottom: 96), // room for the mic button
                children: [
                  ChipRow<String>(
                    keyPrefix: 'crop',
                    items: ref.watch(cropOrderProvider),
                    selected: crop,
                    label: (c) => cropLabel(l, c),
                    onSelected: (c) => ref.read(selectedCropProvider.notifier).set(c),
                  ),
                  _VarietyChips(crop: crop, selected: variety.value),
                  ChipRow<int?>(
                    keyPrefix: 'cmp-radius',
                    items: kCompareRadii,
                    selected: radius,
                    label: (km) => radiusLabel(l, km),
                    onSelected: (km) => ref.read(compareRadiusProvider.notifier).set(km),
                  ),
                  const _InputCard(),
                  _Results(crop: crop, onRetry: refresh),
                ],
              ),
            ),
          ),
          const _EstimateNote(),
        ],
      ),
    );
  }
}

class _VarietyChips extends ConsumerWidget {
  const _VarietyChips({required this.crop, required this.selected});
  final String crop;
  final String? selected;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final radius = compareVarietyRadius(ref.watch(compareRadiusProvider));
    final seen = ref.watch(varietiesProvider((crop: crop, radiusKm: radius))).value?.value ??
        const <VarietyCount>[];
    final items = <String>[
      ...seen.map((v) => v.variety),
      if (selected != null && !seen.any((v) => v.variety == selected)) selected!,
    ];
    if (items.isEmpty) return const SizedBox.shrink();
    return ChipRow<String>(
      keyPrefix: 'variety',
      items: items,
      selected: selected ?? items.first,
      label: (v) => v,
      onSelected: (v) => ref.read(sessionProvider.notifier).setCropVariety(crop, v),
    );
  }
}

/// Always visible under the results.
class _EstimateNote extends StatelessWidget {
  const _EstimateNote();

  @override
  Widget build(BuildContext context) => Container(
        key: const Key('estimate-note'),
        width: double.infinity,
        color: Colors.grey.shade200,
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
        child: Row(children: [
          const Icon(Icons.info_outline, size: 20),
          const SizedBox(width: 8),
          Expanded(child: Text(AppLocalizations.of(context).estimateNote, style: const TextStyle(fontSize: 14))),
        ]),
      );
}

// ------------------------------------------------------------------ inputs

class _InputCard extends ConsumerStatefulWidget {
  const _InputCard();
  @override
  ConsumerState<_InputCard> createState() => _InputCardState();
}

class _InputCardState extends ConsumerState<_InputCard> {
  late final TextEditingController _qty;
  late final TextEditingController _fixed;
  late final TextEditingController _load;
  bool _gpsBusy = false;

  @override
  void initState() {
    super.initState();
    _qty = TextEditingController(text: ref.read(compareQuantityProvider));
    final f = ref.read(compareSettingsProvider).fixedRs;
    _fixed = TextEditingController(text: f == null ? '' : '$f');
    final load = ref.read(compareSettingsProvider).sharedTotalQ;
    _load = TextEditingController(text: load == null ? '' : fmtQ(load));
  }

  @override
  void dispose() {
    _qty.dispose();
    _fixed.dispose();
    _load.dispose();
    super.dispose();
  }

  Future<void> _toggleGps() async {
    final l = AppLocalizations.of(context);
    if (ref.read(compareLocationProvider) != null) {
      ref.read(compareLocationProvider.notifier).set(null);
      return;
    }
    setState(() => _gpsBusy = true);
    final r = await ref.read(locationServiceProvider).current();
    if (!mounted) return;
    setState(() => _gpsBusy = false);
    if (r.outcome == LocationOutcome.ok && r.lat != null && r.lng != null) {
      ref.read(compareLocationProvider.notifier).set((r.lat!, r.lng!));
    } else {
      showNotice(context, l.compareGpsFailed);
    }
  }

  void _setSettings(Map<String, Object?> changes) =>
      ref.read(sessionProvider.notifier).setCostOverrides(ref.read(compareSettingsProvider).copyWith(changes).overrides);

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final lang = Localizations.localeOf(context).languageCode;
    final settings = ref.watch(compareSettingsProvider);
    final vehicles = ref.watch(vehicleTypesProvider).value?.value ?? const <VehicleType>[];
    final gps = ref.watch(compareLocationProvider);
    final village = ref.watch(sessionProvider.select((s) => s.profile?.village ?? ''));
    final qtyText = ref.watch(compareQuantityProvider);
    final qtyBad = qtyText.trim().isNotEmpty && parseCompareQuantity(qtyText) == null;
    final qty = parseCompareQuantity(qtyText);
    final vehicle = settings.vehicle(vehicles);

    final modeLabel = switch (settings.mode) {
      TransportMode.own => vehicle?.name(lang) ?? l.compareTransport,
      TransportMode.fixed => l.transportFixed,
      TransportMode.shared => l.transportShared,
    };

    return Card(
      margin: const EdgeInsets.fromLTRB(12, 6, 12, 6),
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          TextField(
            key: const Key('qty-field'),
            controller: _qty,
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            inputFormatters: [FilteringTextInputFormatter.allow(RegExp(r'[0-9.,]'))],
            style: const TextStyle(fontSize: 20),
            decoration: InputDecoration(
              labelText: l.compareQuantityLabel,
              errorText: qtyBad ? l.compareQuantityInvalid : null,
              border: const OutlineInputBorder(),
            ),
            onChanged: (v) => ref.read(compareQuantityProvider.notifier).set(v),
          ),
          const SizedBox(height: 8),
          Row(children: [
            const Icon(Icons.place_outlined, size: 22),
            const SizedBox(width: 6),
            Expanded(
              child: Text(
                l.compareFrom(gps != null ? l.compareCurrentLocation : (village.isEmpty ? '—' : village)),
                key: const Key('compare-from'),
                style: const TextStyle(fontSize: 16),
              ),
            ),
          ]),
          Align(
            alignment: AlignmentDirectional.centerStart,
            child: TextButton.icon(
              key: const Key('compare-gps'),
              onPressed: _gpsBusy ? null : _toggleGps,
              icon: _gpsBusy
                  ? const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2))
                  : Icon(gps != null ? Icons.home_outlined : Icons.my_location),
              label: Text(gps != null ? l.compareUseProfileLocation : l.useMyLocation,
                  style: const TextStyle(fontSize: 16)),
            ),
          ),
          const SizedBox(height: 4),
          MenuField<String>(
            key: const Key('transport-menu'),
            icon: Icons.local_shipping_outlined,
            tooltip: l.compareTransport,
            label: modeLabel,
            items: [
              for (final v in vehicles) ('own:${v.code}', v.name(lang), Key('transport-own-${v.code}')),
              ('fixed', l.transportFixed, const Key('transport-fixed')),
              ('shared', l.transportShared, const Key('transport-shared')),
            ],
            onSelected: (s) {
              if (s.startsWith('own:')) {
                _setSettings({'transport_mode': TransportMode.own.name, 'vehicle': s.substring(4)});
              } else {
                _setSettings({'transport_mode': s});
              }
            },
          ),
          if (settings.mode == TransportMode.shared) ...[
            const SizedBox(height: 8),
            MenuField<String>(
              key: const Key('shared-vehicle-menu'),
              icon: Icons.groups_outlined,
              tooltip: l.transportSharedVehicle,
              label: '${l.transportSharedVehicle}: ${vehicle?.name(lang) ?? ''}',
              items: [for (final v in vehicles) (v.code, v.name(lang), Key('shared-${v.code}'))],
              onSelected: (c) => _setSettings({'vehicle': c}),
            ),
            if (vehicle != null) ...[
              const SizedBox(height: 8),
              TextField(
                key: const Key('shared-load-field'),
                controller: _load,
                keyboardType: const TextInputType.numberWithOptions(decimal: true),
                inputFormatters: [FilteringTextInputFormatter.allow(RegExp(r'[0-9.]'))],
                style: const TextStyle(fontSize: 18),
                decoration: InputDecoration(
                  labelText: l.sharedTotalLoad,
                  helperText: l.sharedTotalLoadDefault(fmtQ(defaultSharedLoad(qty ?? 1, vehicle))),
                  helperMaxLines: 2,
                  errorText: qty != null && settings.sharedTotalQ != null && settings.sharedTotalQ! + 1e-9 < qty
                      ? l.loadBelowQuantity(fmtQ(qty))
                      : null,
                  border: const OutlineInputBorder(),
                ),
                onChanged: (v) => _setSettings({'shared_total_q': double.tryParse(v.trim())}),
              ),
              if (qty != null)
                Padding(
                  padding: const EdgeInsets.only(top: 6),
                  child: Text(
                    l.sharedShareNote(fmtQ(settings.sharedTotalQ ?? defaultSharedLoad(qty, vehicle))),
                    key: const Key('shared-note'),
                    style: TextStyle(fontSize: 14, color: Colors.orange.shade900),
                  ),
                ),
            ],
          ],
          if (settings.mode == TransportMode.fixed) ...[
            const SizedBox(height: 8),
            TextField(
              key: const Key('fixed-field'),
              controller: _fixed,
              keyboardType: TextInputType.number,
              inputFormatters: [FilteringTextInputFormatter.digitsOnly],
              style: const TextStyle(fontSize: 18),
              decoration: InputDecoration(
                labelText: l.fixedTransportLabel,
                errorText: settings.fixedRs == null ? l.fixedTransportInvalid : null,
                border: const OutlineInputBorder(),
              ),
              onChanged: (v) => _setSettings({'fixed_transport_rs': int.tryParse(v)}),
            ),
          ],
          const SizedBox(height: 8),
          OutlinedButton.icon(
            key: const Key('edit-costs'),
            style: OutlinedButton.styleFrom(minimumSize: const Size.fromHeight(48)),
            onPressed: () => showEditCosts(context, ref),
            icon: const Icon(Icons.tune),
            label: Text(l.editCosts, style: const TextStyle(fontSize: 16)),
          ),
        ]),
      ),
    );
  }
}

// ------------------------------------------------------------------ results

class _Results extends ConsumerWidget {
  const _Results({required this.crop, required this.onRetry});
  final String crop;
  final Future<void> Function() onRetry;

  Widget _info(String text, {Key? key}) => Padding(
        key: key,
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
        child: Text(text, style: const TextStyle(fontSize: 16)),
      );

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = AppLocalizations.of(context);
    final origin = ref.watch(compareOriginProvider);
    final variety = ref.watch(compareVarietyProvider(crop));
    if (origin.isLoading || variety.isLoading) {
      return const Padding(padding: EdgeInsets.all(24), child: Center(child: CircularProgressIndicator()));
    }
    final o = origin.value;
    if (o == null) return _info(l.compareNeedLocation, key: const Key('compare-need-location'));
    final radius = ref.watch(compareRadiusProvider);
    final v = variety.value;
    if (v == null) return _NoneWithin(crop: crop, radiusKm: radius, key: const Key('compare-no-variety'));

    final q = parseCompareQuantity(ref.watch(compareQuantityProvider));
    final settings = ref.watch(compareSettingsProvider);
    final vehicles = ref.watch(vehicleTypesProvider);
    final defaults = ref.watch(costDefaultsProvider(crop));
    final data = ref.watch(compareDataProvider((crop: crop, variety: v, lat: o.$1, lng: o.$2, radiusKm: radius)));

    final err = data.error ?? vehicles.error ?? defaults.error;
    if (err != null && !(data.hasValue && vehicles.hasValue && defaults.hasValue)) {
      return Padding(
        padding: const EdgeInsets.all(16),
        child: ErrorRetry(message: friendlyError(l, err), onRetry: onRetry),
      );
    }
    if (!data.hasValue || !vehicles.hasValue || !defaults.hasValue) {
      return const Padding(padding: EdgeInsets.all(24), child: Center(child: CircularProgressIndicator()));
    }
    if (q == null) return _info(l.compareEnterQuantity, key: const Key('compare-enter-qty'));
    final transport = settings.transport(vehicles.value!.value);
    if (transport == null) return _info(l.fixedTransportInvalid);
    if (transport is SharedTruck && transport.totalLoadQ != null && transport.totalLoadQ! + 1e-9 < q) {
      return _info(l.loadBelowQuantity(fmtQ(q)), key: const Key('compare-load-too-small'));
    }
    // a quote whose total load is now below my quantity no longer applies
    final quotes = {
      for (final e in ref.watch(compareQuotesProvider).entries)
        if (e.value.totalLoadQ == null || e.value.totalLoadQ! + 1e-9 >= q) e.key: e.value,
    };

    final cmp = compareMandis(
      data.value!.value.candidates,
      quantityQ: q,
      costs: settings.costs(defaults.value!.value),
      transport: transport,
      noRecent: data.value!.value.noRecent,
      quotes: quotes,
    );
    final best = cmp.best, nearest = cmp.nearest;
    final among = MandiIds(cmp.ranked.map((r) => r.candidate.mandiId));

    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      CachedBanner(data.value!),
      if (best == null)
        _NoneWithin(crop: crop, radiusKm: radius, key: const Key('compare-empty'))
      else
        Container(
          key: const Key('best-banner'),
          margin: const EdgeInsets.fromLTRB(12, 8, 12, 4),
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(color: const Color(0xFFE8F5E9), borderRadius: BorderRadius.circular(12),
              border: Border.all(color: const Color(0xFF1B5E20))),
          child: Row(children: [
            const Icon(Icons.emoji_events_outlined, color: Color(0xFF1B5E20), size: 28),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                best.isNearest || nearest == null || best.moreThanNearest <= 0
                    ? l.bestIsNearest(best.candidate.mandiName)
                    : l.bestReturn(best.candidate.mandiName, rupeesSigned(best.moreThanNearest),
                        nearest.candidate.mandiName),
                style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w600),
              ),
            ),
          ]),
        ),
      for (final (i, r) in cmp.ranked.indexed)
        ResultCard(key: Key('result-${r.candidate.mandiId}'), rank: i + 1, result: r, quantityQ: q,
            crop: crop, origin: o, transport: transport, among: among),
      if (cmp.noPrice.isNotEmpty) _NoRecentList(cmp.noPrice),
      if (best != null)
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
          child: Text(l.compareDistanceNote, style: TextStyle(fontSize: 13, color: Colors.grey.shade800)),
        ),
    ]);
  }
}

/// "No (crop) prices within X km — Compare farther mandis?" + one tap to the next
/// distance option.
class _NoneWithin extends ConsumerWidget {
  const _NoneWithin({super.key, required this.crop, required this.radiusKm});
  final String crop;
  final int? radiusKm;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = AppLocalizations.of(context);
    final c = cropLabel(l, crop);
    final wider = widerRadius(radiusKm);
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            radiusKm == null ? l.compareNoneAll(c) : l.compareNoneWithin(c, radiusKm!),
            style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w600),
          ),
          if (wider != null) ...[
            const SizedBox(height: 4),
            Text(l.compareFartherQ, style: const TextStyle(fontSize: 16)),
            const SizedBox(height: 8),
            FilledButton.icon(
              key: const Key('compare-widen'),
              icon: const Icon(Icons.zoom_out_map),
              label: Text(l.compareWiden(radiusLabel(l, wider.$1))),
              onPressed: () => ref.read(compareRadiusProvider.notifier).set(wider.$1),
            ),
          ],
        ],
      ),
    );
  }
}

class _NoRecentList extends StatelessWidget {
  const _NoRecentList(this.items);
  final List<NoRecentPrice> items;

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    return Padding(
      key: const Key('no-recent'),
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(l.noRecentTitle, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w600)),
        for (final n in items)
          Padding(
            padding: const EdgeInsets.only(top: 4),
            child: Text(
              '${n.mandiName}, ${shownDistrict(context, n.district)}${n.lastDate == null ? '' : ' — ${l.noRecentLast(formatDay(n.lastDate!))}'}',
              style: TextStyle(fontSize: 15, color: Colors.grey.shade800),
            ),
          ),
      ]),
    );
  }
}

/// One ranked mandi: net big, difference vs nearest, tap for the full breakdown.
class ResultCard extends ConsumerStatefulWidget {
  const ResultCard({super.key, required this.rank, required this.result, required this.quantityQ,
      required this.crop, required this.origin, required this.transport, this.among});
  final int rank;

  /// every mandi on the result list (one live-status call); null = no status chip
  final MandiIds? among;
  final CompareResult result;
  final double quantityQ;
  final String crop;
  final (double, double) origin;
  final Transport transport;

  @override
  ConsumerState<ResultCard> createState() => _ResultCardState();
}

class _ResultCardState extends ConsumerState<ResultCard> {
  bool _open = false;

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final lang = Localizations.localeOf(context).languageCode;
    final r = widget.result;
    final c = r.candidate;
    final b = r.breakdown;
    final id = c.mandiId;
    const green = Color(0xFF1B5E20);

    final km = c.distance.km.toStringAsFixed(c.distance.km >= 100 ? 0 : 1);
    final dist = r.kind == DistanceKind.road ? l.roadDistance(km) : l.approxDistance(km);

    final (diffText, diffColor) = r.isNearest
        ? (l.nearestChip, Colors.blueGrey.shade700)
        : r.moreThanNearest > 0
            ? (l.moreThanNearest(formatRupees(r.moreThanNearest)), green)
            : r.moreThanNearest < 0
                ? (l.lessThanNearest(formatRupees(-r.moreThanNearest)), Colors.red.shade800)
                : (l.sameAsNearest, Colors.blueGrey.shade700);

    return Card(
      margin: const EdgeInsets.fromLTRB(12, 6, 12, 6),
      child: InkWell(
        onTap: () => setState(() => _open = !_open),
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
              CircleAvatar(radius: 15, backgroundColor: widget.rank == 1 ? green : Colors.grey.shade400,
                  child: Text('${widget.rank}', style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold))),
              const SizedBox(width: 10),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(c.mandiName, style: const TextStyle(fontSize: 19, fontWeight: FontWeight.bold)),
                  Text('${shownDistrict(context, c.district)} · $dist', key: Key('dist-$id'),
                      style: TextStyle(fontSize: 15, color: Colors.grey.shade800)),
                  Text(
                    switch (vehicleOf(widget.transport)) {
                      final v? => l.travelByVehicle(durationText(l, r.minutes), v.shortName(lang)),
                      null => l.travelByRoad(durationText(l, r.minutes)),
                    },
                    key: Key('time-$id'),
                    style: TextStyle(fontSize: 15, color: Colors.grey.shade800),
                  ),
                ]),
              ),
            ]),
            if (widget.among != null) LiveStatusBadge(mandiId: id, among: widget.among!),
            const SizedBox(height: 6),
            VarietyGrade(c.variety, c.grade, size: 16),
            Wrap(spacing: 8, crossAxisAlignment: WrapCrossAlignment.center, children: [
              Text(l.priceOn(formatRupees(c.modalPrice!), formatDay(c.arrivalDate)), style: const TextStyle(fontSize: 15)),
              if (c.stale)
                Row(key: Key('stale-$id'), mainAxisSize: MainAxisSize.min, children: [
                  Icon(Icons.warning_amber_rounded, size: 18, color: Colors.orange.shade900),
                  const SizedBox(width: 2),
                  Text(l.priceAgeWarning(c.daysOld),
                      style: TextStyle(fontSize: 15, color: Colors.orange.shade900, fontWeight: FontWeight.w600)),
                ]),
            ]),
            const SizedBox(height: 6),
            Text(l.netEstimated, style: TextStyle(fontSize: 14, color: Colors.grey.shade800)),
            Text(rupeesSigned(b.net), key: Key('net-$id'),
                style: const TextStyle(fontSize: 28, fontWeight: FontWeight.bold, color: green)),
            Text(l.netPerQuintal(rupeesSigned(b.netPerQ)), style: const TextStyle(fontSize: 14)),
            const SizedBox(height: 6),
            Wrap(spacing: 8, runSpacing: 4, crossAxisAlignment: WrapCrossAlignment.center, children: [
              Container(
                key: Key('diff-$id'),
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                decoration: BoxDecoration(border: Border.all(color: diffColor), borderRadius: BorderRadius.circular(16)),
                child: Text(diffText, style: TextStyle(fontSize: 15, color: diffColor, fontWeight: FontWeight.w600)),
              ),
              if (!r.isNearest && r.extraMinutes > 0)
                Text(l.extraTravel(durationText(l, r.extraMinutes.toDouble())), style: const TextStyle(fontSize: 14)),
            ]),
            if (b.low != b.high)
              Padding(
                padding: const EdgeInsets.only(top: 6),
                child: Text(l.netRange(rupeesSigned(b.low), rupeesSigned(b.high)),
                    key: Key('range-$id'), style: TextStyle(fontSize: 14, color: Colors.grey.shade800)),
              ),
            ForecastCard(mandiId: id, crop: widget.crop, variety: c.variety, quantityQ: widget.quantityQ, compact: true),
            if (r.transport case QuotedTransport(:final rupees, :final shared))
              Padding(
                padding: const EdgeInsets.only(top: 4),
                child: Text(
                  shared ? l.quoteUsedShare(formatRupees(rupees), formatRupees(b.transport)) : l.quoteUsed(formatRupees(rupees)),
                  key: Key('quote-tag-$id'),
                  style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w600, color: Color(0xFF0D47A1)),
                ),
              ),
            if (b.ownVehicleNet != null)
              Padding(
                padding: const EdgeInsets.only(top: 4),
                child: Text(l.withOwnVehicle(rupeesSigned(b.ownVehicleNet!)), key: Key('own-$id'),
                    style: const TextStyle(fontSize: 14)),
              ),
            TextButton.icon(
              key: Key('quote-btn-$id'),
              onPressed: () => showQuoteDialog(context, ref, mandiId: id, mandiName: c.mandiName,
                  quantityQ: widget.quantityQ, transport: widget.transport),
              icon: const Icon(Icons.request_quote_outlined),
              label: Text(r.quoted ? l.quoteEdit : l.quoteAdd, style: const TextStyle(fontSize: 15)),
            ),
            TextButton.icon(
              key: Key('bd-toggle-$id'),
              onPressed: () => setState(() => _open = !_open),
              icon: Icon(_open ? Icons.expand_less : Icons.expand_more),
              label: Text(_open ? l.hideBreakdown : l.showBreakdown, style: const TextStyle(fontSize: 15)),
            ),
            if (_open) Breakdown(key: Key('bd-$id'), b: b, transport: r.transport),
            Wrap(spacing: 8, runSpacing: 6, children: [
              if (c.lat != null && c.lng != null)
                OutlinedButton.icon(
                  key: Key('maps-$id'),
                  onPressed: () => launchUrl(directionsUrl(widget.origin.$1, widget.origin.$2, c.lat!, c.lng!),
                      mode: LaunchMode.externalApplication),
                  icon: const Icon(Icons.map_outlined),
                  label: Text(l.openInMaps),
                ),
              OutlinedButton.icon(
                key: Key('truck-$id'),
                onPressed: () => context.go('${Routes.pooling}/find',
                    extra: FindTripsArgs(
                      crop: widget.crop,
                      quantityQ: widget.quantityQ,
                      mandi: Mandi(id: id, name: c.mandiName, district: c.district, state: c.state,
                          lat: c.lat, lng: c.lng, geocodeStatus: 'ok'),
                    )),
                icon: const Icon(Icons.local_shipping_outlined),
                label: Text(l.findSharedTruck),
              ),
            ]),
          ]),
        ),
      ),
    );
  }
}

/// Gross -> every cost -> net, each line in whole rupees (they add up exactly).
class Breakdown extends StatelessWidget {
  const Breakdown({super.key, required this.b, required this.transport});
  final NetBreakdown b;
  final Transport transport;

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final tLabel = switch (transport) {
      FixedTransport() => l.bdTransportFixed,
      QuotedTransport(:final shared) => shared ? l.bdTransportQuoteShare : l.bdTransportQuote,
      SharedTruck() => l.bdTransportShared,
      OwnVehicle() => b.trips == 1 ? l.bdTransportOneTrip : l.bdTransportTrips(b.trips),
    };
    final rows = <(String, int, bool)>[
      (l.bdGross(fmtQ(b.quantityQ), formatRupees(b.price)), b.gross, false),
      (tLabel, -b.transport, false),
      if (b.hamali != 0) (l.bdHamali, -b.hamali, false),
      if (b.weighing != 0) (l.bdWeighing, -b.weighing, false),
      if (b.misc != 0) (l.bdMisc, -b.misc, false),
      if (b.commission != 0) (l.bdCommission(_pct(b, b.commission)), -b.commission, false),
      if (b.marketFee != 0) (l.bdMarketFee(_pct(b, b.marketFee)), -b.marketFee, false),
      (l.bdNet, b.net, true),
    ];
    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(color: Colors.grey.shade100, borderRadius: BorderRadius.circular(8)),
      child: Column(children: [
        for (final (i, (label, v, bold)) in rows.indexed) ...[
          if (bold) const Divider(height: 12),
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 3),
            child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Expanded(child: Text(label, style: TextStyle(fontSize: 15, fontWeight: bold ? FontWeight.bold : null))),
              const SizedBox(width: 8),
              Text(i == 0 || bold ? rupeesSigned(v) : '− ${formatRupees(-v)}',
                  key: bold ? const Key('bd-net') : null,
                  style: TextStyle(fontSize: 15, fontWeight: bold ? FontWeight.bold : null)),
            ]),
          ),
        ],
      ]),
    );
  }

  /// Percentage shown on the line, recovered from the rounded amount's setting.
  static String _pct(NetBreakdown b, int amount) {
    final p = amount / (b.quantityQ * b.price) * 100;
    return _num((p * 100).round() / 100);
  }
}

// ------------------------------------------------------------------ driver quote

/// "I have a quote for this mandi": total price, and the total load when the
/// vehicle is shared. Kept for this session (compareQuotesProvider).
Future<void> showQuoteDialog(BuildContext context, WidgetRef ref,
    {required int mandiId, required String mandiName, required double quantityQ, required Transport transport}) async {
  final l = AppLocalizations.of(context);
  final existing = ref.read(compareQuotesProvider)[mandiId];
  final shared = transport is SharedTruck;
  final defLoad = transport is SharedTruck
      ? (transport.totalLoadQ ?? defaultSharedLoad(quantityQ, transport.vehicle))
      : null;
  final price = TextEditingController(text: existing == null ? '' : '${existing.rupees}');
  final load = TextEditingController(
      text: fmtQ(existing?.totalLoadQ ?? defLoad ?? quantityQ));
  String? priceErr, loadErr;
  await showDialog<void>(
    context: context,
    builder: (ctx) => StatefulBuilder(
      builder: (ctx, setState) {
        void save() {
          final p = int.tryParse(price.text.trim());
          final ld = double.tryParse(load.text.trim());
          setState(() {
            priceErr = p == null || p < 0 ? l.quotePriceInvalid : null;
            loadErr = shared && (ld == null || ld + 1e-9 < quantityQ) ? l.loadBelowQuantity(fmtQ(quantityQ)) : null;
          });
          if (priceErr != null || loadErr != null) return;
          ref.read(compareQuotesProvider.notifier).set(mandiId, QuotedTransport(p!, totalLoadQ: shared ? ld : null));
          Navigator.of(ctx).pop();
        }

        return AlertDialog(
          title: Text(l.quoteTitle(mandiName)),
          scrollable: true,
          content: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            TextField(
              key: const Key('quote-price'),
              controller: price,
              autofocus: true,
              keyboardType: TextInputType.number,
              inputFormatters: [FilteringTextInputFormatter.digitsOnly],
              style: const TextStyle(fontSize: 18),
              decoration: InputDecoration(labelText: l.quotePrice, errorText: priceErr, border: const OutlineInputBorder()),
            ),
            if (shared) ...[
              const SizedBox(height: 10),
              TextField(
                key: const Key('quote-load'),
                controller: load,
                keyboardType: const TextInputType.numberWithOptions(decimal: true),
                inputFormatters: [FilteringTextInputFormatter.allow(RegExp(r'[0-9.]'))],
                style: const TextStyle(fontSize: 18),
                decoration: InputDecoration(labelText: l.sharedTotalLoad, errorText: loadErr,
                    errorMaxLines: 2, border: const OutlineInputBorder()),
              ),
              const SizedBox(height: 6),
              Text(l.quoteSharedHint, style: const TextStyle(fontSize: 14)),
            ],
          ]),
          actions: [
            if (existing != null)
              TextButton(
                key: const Key('quote-remove'),
                onPressed: () {
                  ref.read(compareQuotesProvider.notifier).set(mandiId, null);
                  Navigator.of(ctx).pop();
                },
                child: Text(l.quoteRemove),
              ),
            TextButton(onPressed: () => Navigator.of(ctx).pop(), child: Text(l.cancel)),
            FilledButton(key: const Key('quote-save'), onPressed: save, child: Text(l.save)),
          ],
        );
      },
    ),
  );
  // not disposed here: the dialog's fields still use them while it animates out
}

// ------------------------------------------------------------------ edit costs

Future<void> showEditCosts(BuildContext context, WidgetRef ref) async {
  final crop = ref.read(currentCropProvider);
  final defaults = ref.read(costDefaultsProvider(crop)).value?.value ?? const CostSettings();
  final vehicles = ref.read(vehicleTypesProvider).value?.value ?? const <VehicleType>[];
  await showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    builder: (_) => EditCostsSheet(defaults: defaults, vehicles: vehicles),
  );
}

class EditCostsSheet extends ConsumerStatefulWidget {
  const EditCostsSheet({super.key, required this.defaults, required this.vehicles});
  final CostSettings defaults;
  final List<VehicleType> vehicles;
  @override
  ConsumerState<EditCostsSheet> createState() => _EditCostsSheetState();
}

class _EditCostsSheetState extends ConsumerState<EditCostsSheet> {
  final _c = <String, TextEditingController>{};
  final _err = <String, String?>{};
  VehicleType? _vehicle; // default rate (before the farmer's override)

  @override
  void initState() {
    super.initState();
    final s = ref.read(compareSettingsProvider);
    final eff = s.costs(widget.defaults);
    for (final k in CostSettings.keys) {
      _c[k] = TextEditingController(text: _num(eff[k]));
    }
    final code = s.vehicle(widget.vehicles)?.code;
    _vehicle = widget.vehicles.where((v) => v.code == code).firstOrNull;
    if (_vehicle != null && s.mode != TransportMode.fixed) {
      _c['rate'] = TextEditingController(text: _num(s.vehicle(widget.vehicles)!.ratePerKm));
    }
  }

  @override
  void dispose() {
    for (final c in _c.values) {
      c.dispose();
    }
    super.dispose();
  }

  String? _validate(AppLocalizations l, String key, String text) {
    final v = double.tryParse(text.trim());
    if (v == null || v < 0 || !v.isFinite) return l.costInvalid;
    if (key.endsWith('_pct') && v > 20) return l.costPctTooHigh;
    return null;
  }

  Future<void> _save() async {
    final l = AppLocalizations.of(context);
    setState(() {
      for (final e in _c.entries) {
        _err[e.key] = _validate(l, e.key, e.value.text);
      }
    });
    if (_err.values.any((e) => e != null)) return;
    final changes = <String, Object?>{};
    for (final k in CostSettings.keys) {
      final v = double.parse(_c[k]!.text.trim());
      changes[k] = v == widget.defaults[k] ? null : v; // only real edits are stored
    }
    if (_vehicle != null && _c['rate'] != null) {
      final v = double.parse(_c['rate']!.text.trim());
      changes[CompareSettings.rateKey(_vehicle!.code)] = v == _vehicle!.ratePerKm ? null : v;
    }
    await ref.read(sessionProvider.notifier).setCostOverrides(ref.read(compareSettingsProvider).copyWith(changes).overrides);
    if (mounted) Navigator.of(context).pop();
  }

  Future<void> _reset() async {
    await ref.read(sessionProvider.notifier).setCostOverrides(ref.read(compareSettingsProvider).resetCosts().overrides);
    if (mounted) Navigator.of(context).pop();
  }

  Widget _field(AppLocalizations l, String key, String label, double def) => Padding(
        padding: const EdgeInsets.only(bottom: 10),
        child: TextField(
          key: Key('cost-$key'),
          controller: _c[key],
          keyboardType: const TextInputType.numberWithOptions(decimal: true),
          inputFormatters: [FilteringTextInputFormatter.allow(RegExp(r'[0-9.]'))],
          style: const TextStyle(fontSize: 18),
          decoration: InputDecoration(
            labelText: label,
            helperText: l.costDefault(_num(def)),
            errorText: _err[key],
            border: const OutlineInputBorder(),
          ),
        ),
      );

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final lang = Localizations.localeOf(context).languageCode;
    final d = widget.defaults;
    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Text(l.editCostsTitle, style: const TextStyle(fontSize: 20, fontWeight: FontWeight.bold)),
          const SizedBox(height: 6),
          Container(
            key: const Key('placeholder-note'),
            padding: const EdgeInsets.all(10),
            color: Colors.amber.shade100,
            child: Text(l.costsPlaceholderNote, style: const TextStyle(fontSize: 15)),
          ),
          const SizedBox(height: 12),
          _field(l, 'commission_pct', l.costCommission, d.commissionPct),
          _field(l, 'market_fee_pct', l.costMarketFee, d.marketFeePct),
          _field(l, 'hamali_per_q', l.costHamali, d.hamaliPerQ),
          _field(l, 'weighing_per_q', l.costWeighing, d.weighingPerQ),
          _field(l, 'misc_per_q', l.costMisc, d.miscPerQ),
          if (_c['rate'] != null && _vehicle != null)
            _field(l, 'rate', l.costRatePerKm(_vehicle!.name(lang)), _vehicle!.ratePerKm),
          if (_c['rate'] != null && _vehicle != null)
            Padding(
              key: const Key('rate-note'),
              padding: const EdgeInsets.only(bottom: 10),
              child: Text(l.costRateNote, style: TextStyle(fontSize: 14, color: Colors.grey.shade800)),
            ),
          const SizedBox(height: 4),
          FilledButton(
            key: const Key('costs-save'),
            style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(52)),
            onPressed: _save,
            child: Text(l.save, style: const TextStyle(fontSize: 18)),
          ),
          const SizedBox(height: 8),
          TextButton(
            key: const Key('costs-reset'),
            onPressed: _reset,
            child: Text(l.costsReset, style: const TextStyle(fontSize: 16)),
          ),
        ]),
      ),
    );
  }
}
