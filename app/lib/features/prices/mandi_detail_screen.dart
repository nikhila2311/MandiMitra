import 'package:fl_chart/fl_chart.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../core/crops.dart';
import '../../core/errors.dart';
import '../../core/router.dart';
import '../alerts/rule_form_screen.dart' show RuleFormArgs;
import '../../l10n/app_localizations.dart';
import '../forecast/forecast_card.dart';
import '../mandi_status/status_providers.dart';
import '../mandi_status/status_widgets.dart';
import '../pooling/pooling_providers.dart' show clockProvider;
import '../sales/check_offer_screen.dart' show CheckOfferArgs;
import '../sales/sales_widgets.dart' show PickedMandi;
import 'mandis_page.dart' show MandiDetailArgs;
import 'price_logic.dart';
import 'price_models.dart';
import 'price_providers.dart';
import 'price_widgets.dart';
import '../../core/districts.dart';

class MandiDetailScreen extends ConsumerStatefulWidget {
  const MandiDetailScreen({
    super.key,
    required this.mandiId,
    this.args,
    this.initialCrop,
    this.initialVariety,
    this.focusForecast = false,
  });
  final int mandiId;
  final MandiDetailArgs? args;

  /// From a notification deep link (no [args]): open on this crop / variety.
  final String? initialCrop, initialVariety;

  /// Scroll to the "sell now or wait" card once it is shown (forecast alert).
  final bool focusForecast;

  @override
  ConsumerState<MandiDetailScreen> createState() => _MandiDetailScreenState();
}

class _MandiDetailScreenState extends ConsumerState<MandiDetailScreen> {
  /// Crop the farmer came with (from the list / home / their profile order).
  late final String preferredCrop = widget.args?.crop ??
      (kCrops.contains(widget.initialCrop) ? widget.initialCrop! : ref.read(currentCropProvider));

  /// Variety that came with [preferredCrop] (list row or deep link).
  String? get _preferredVariety => widget.args != null ? widget.args!.variety : widget.initialVariety;

  final _forecastKey = GlobalKey();
  bool _focused = false;

  void _focusForecastOnce() {
    if (!widget.focusForecast || _focused) return;
    _focused = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final c = _forecastKey.currentContext;
      if (c != null && c.mounted) Scrollable.ensureVisible(c, duration: const Duration(milliseconds: 300));
    });
  }

  /// Set once the farmer taps a crop / variety / table row here.
  String? _crop;
  String? _variety;

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final latest = ref.watch(mandiLatestProvider(widget.mandiId));
    final rows = latest.value?.value ?? const <PriceRow>[];
    final a = widget.args;
    // the list/search that opened this page may be a saved copy: the location
    // flags of the fresh rows win (e.g. a mandi geocoded by hand since)
    final fresh = rows.isEmpty ? null : MandiInfo.fromRow(rows.first);
    final header = a == null
        ? fresh
        : fresh == null
        ? MandiInfo(a.mandiName, a.district, a.state, a.lat, a.lng, a.locationVerified, a.distanceKm)
        : MandiInfo(a.mandiName, a.district, a.state, fresh.lat, fresh.lng, fresh.verified,
            fresh.verified ? (a.distanceKm ?? fresh.distanceKm) : null);

    // chart crop: tapped one, else the farmer's crop if it has data here, else the
    // crop with the most recent price here (never open on an empty chart needlessly)
    final crop = _crop ?? (latest.hasValue ? pickChartCrop(rows, preferredCrop) : preferredCrop);
    final variety = _crop != null ? _variety : (crop == preferredCrop ? _preferredVariety : null);
    // chart series: chosen variety, else the most traded one at this mandi for the crop
    final cropRows = rows.where((r) => r.crop == crop).toList();
    final chartVariety = variety ?? (cropRows.isEmpty ? null : cropRows.first.variety);
    final emptyText = l.chartEmptyFor(cropLabel(l, crop).toLowerCase(), header?.name ?? '');

    // offline and nothing saved for this mandi: say so once, skip the chart
    final notSaved = latest.hasError && !latest.hasValue && isNetworkError(latest.error!);

    return Scaffold(
      appBar: AppBar(title: Text(header?.name ?? l.pricesTitle)),
      body: RefreshIndicator(
        onRefresh: () async {
          ref.invalidate(mandiLatestProvider(widget.mandiId));
          ref.invalidate(mandiStatusProvider(widget.mandiId));
          ref.invalidate(mandiReportsProvider(widget.mandiId));
          ref.invalidate(mandiPostsProvider(widget.mandiId));
          if (chartVariety != null) {
            ref.invalidate(historyProvider((mandiId: widget.mandiId, crop: crop, variety: chartVariety)));
          }
          try {
            final r = await ref.read(mandiLatestProvider(widget.mandiId).future);
            if (r.offline && context.mounted) showNotice(context, l.refreshNeedsInternet);
          } catch (e) {
            if (context.mounted && isNetworkError(e)) showNotice(context, l.refreshNeedsInternet);
          }
        },
        child: ListView(
          key: const Key('detail-list'),
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.only(bottom: 32),
          children: [
            if (latest.hasValue) CachedBanner(latest.value!),
            if (header != null) _Header(info: header),
            // ---------------- live status (crowd reports), always on top
            MandiStatusSection(mandiId: widget.mandiId, mandiName: header?.name ?? ''),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
              child: FilledButton.icon(
                key: const Key('detail-check-offer'),
                icon: const Icon(Icons.price_check),
                label: Text(l.checkOfferHere),
                onPressed: () => context.push(Routes.checkOffer,
                    extra: CheckOfferArgs(
                      crop: crop,
                      variety: variety,
                      mandi: PickedMandi(widget.mandiId, header?.name ?? '',
                          district: header?.district ?? '', lat: header?.lat, lng: header?.lng,
                          verified: header?.verified ?? false),
                    )),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
              child: OutlinedButton.icon(
                key: const Key('detail-alert-me'),
                icon: const Icon(Icons.add_alert),
                label: Text(l.alertMeButton, textAlign: TextAlign.center),
                onPressed: () {
                  final at = cropRows.where((r) => r.variety == chartVariety).firstOrNull ?? cropRows.firstOrNull;
                  context.push(Routes.alertRule,
                      extra: RuleFormArgs(
                        crop: crop,
                        variety: chartVariety,
                        mandiId: widget.mandiId,
                        mandiName: header?.name,
                        price: at?.modalPrice,
                      ));
                },
              ),
            ),
            const Divider(height: 1),
            if (notSaved)
              _NotSaved(text: l.mandiNotCached, onRetry: () => ref.invalidate(mandiLatestProvider(widget.mandiId))),
            // ---------------- 30-day chart
            if (!notSaved) ...[
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 16, 16, 4),
                child: Text(l.chartTitle, style: Theme.of(context).textTheme.titleLarge),
              ),
              ChipRow<String>(
                keyPrefix: 'detail-crop',
                items: ref.watch(cropOrderProvider),
                selected: crop,
                label: (c) => cropLabel(l, c),
                dimmed: (c) => latest.hasValue && !rows.any((r) => r.crop == c),
                dimmedSuffix: l.chipNoData,
                onSelected: (c) => setState(() {
                  _crop = c;
                  _variety = null;
                }),
              ),
              if (chartVariety != null)
                ChipRow<String>(
                  keyPrefix: 'detail-variety',
                  items: {...cropRows.map((r) => r.variety), chartVariety}.toList(),
                  selected: chartVariety,
                  label: (v) => v,
                  onSelected: (v) => setState(() {
                    _crop = crop;
                    _variety = v;
                  }),
                ),
              if (latest.isLoading && !latest.hasValue)
                const SizedBox(height: 120, child: Center(child: CircularProgressIndicator()))
              else if (chartVariety == null)
                _Empty(emptyText)
              else
                _ChartSection(q: (mandiId: widget.mandiId, crop: crop, variety: chartVariety), emptyText: emptyText),
              // ---------------- sell now or wait (same crop + variety as the chart)
              if (latest.hasValue || chartVariety != null)
                KeyedSubtree(
                  key: _forecastKey,
                  child: Builder(builder: (_) {
                    if (latest.hasValue) _focusForecastOnce();
                    return ForecastCard(mandiId: widget.mandiId, crop: crop, variety: chartVariety);
                  }),
                ),
              const Divider(height: 24),
              // ---------------- latest prices, all crops
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 4, 16, 8),
                child: Text(l.latestPricesTitle, style: Theme.of(context).textTheme.titleLarge),
              ),
            ],
            if (!notSaved)
              switch (latest) {
                AsyncValue(hasValue: true) when rows.isEmpty => _Empty(l.noPricesAtMandi),
                AsyncValue(hasValue: true) => _LatestTable(
                  rows: rows,
                  onPick: (r) => setState(() {
                    _crop = r.crop;
                    _variety = r.variety;
                  }),
                ),
                AsyncValue(:final error?) => ErrorRetry(
                  message: friendlyError(l, error),
                  onRetry: () => ref.invalidate(mandiLatestProvider(widget.mandiId)),
                ),
                _ => const Padding(
                  padding: EdgeInsets.all(24),
                  child: Center(child: CircularProgressIndicator()),
                ),
              },
            const Divider(height: 32),
            MandiPostsSection(mandiId: widget.mandiId),
          ],
        ),
      ),
    );
  }
}

/// "Not saved on your phone - connect to load" (offline, nothing cached).
class _NotSaved extends StatelessWidget {
  const _NotSaved({required this.text, required this.onRetry});
  final String text;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) => Container(
    key: const Key('not-cached'),
    margin: const EdgeInsets.all(16),
    padding: const EdgeInsets.all(16),
    decoration: BoxDecoration(color: Colors.amber.shade100, borderRadius: BorderRadius.circular(8)),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            const Icon(Icons.cloud_off, size: 28),
            const SizedBox(width: 10),
            Expanded(child: Text(text, style: const TextStyle(fontSize: 17))),
          ],
        ),
        const SizedBox(height: 12),
        OutlinedButton(onPressed: onRetry, child: Text(AppLocalizations.of(context).retry)),
      ],
    ),
  );
}

class _Empty extends StatelessWidget {
  const _Empty(this.text);
  final String text;

  @override
  Widget build(BuildContext context) => Padding(
    key: const Key('empty-state'),
    padding: const EdgeInsets.all(24),
    child: Text(text, textAlign: TextAlign.center, style: const TextStyle(fontSize: 17)),
  );
}

/// Header data for the detail page (from the list, the search, or the first price row).
class MandiInfo {
  const MandiInfo(this.name, this.district, this.state, this.lat, this.lng, this.verified, this.distanceKm);
  MandiInfo.fromRow(PriceRow r)
    : this(r.mandiName, r.district, r.state, r.lat, r.lng, r.locationVerified, r.distanceKm);
  final String name, district, state;
  final double? lat, lng;
  final bool verified;
  final double? distanceKm;
}

class _Header extends ConsumerWidget {
  const _Header({required this.info});
  final MandiInfo info;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = AppLocalizations.of(context);
    final row = info;
    final o = ref.watch(originProvider).value;
    final dist =
        row.distanceKm ??
        (row.verified && o != null && row.lat != null ? haversineKm(o.$1, o.$2, row.lat!, row.lng!) : null);
    final shown = PriceRow(
      mandiId: 0,
      mandiName: row.name,
      crop: '',
      variety: '',
      grade: '',
      arrivalDate: DateTime(2000),
      modalPrice: 0,
      distanceKm: dist,
    );
    return Padding(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(row.name, style: Theme.of(context).textTheme.headlineSmall),
          const SizedBox(height: 4),
          Text([shownDistrict(context, row.district), row.state].where((s) => s.isNotEmpty).join(', '), style: const TextStyle(fontSize: 17)),
          const SizedBox(height: 4),
          // verified but nothing to measure from (no village location): no "not verified"
          if (dist != null || !row.verified)
            Row(
            children: [
              Icon(dist == null ? Icons.location_off : Icons.place, size: 20),
              const SizedBox(width: 4),
              Flexible(child: Text(distanceText(l, shown), style: const TextStyle(fontSize: 17))),
            ],
          ),
          const SizedBox(height: 12),
          OutlinedButton.icon(
            key: const Key('open-maps'),
            icon: const Icon(Icons.map),
            label: Text(l.openInMaps),
            onPressed: () => launchUrl(mapsUri(row), mode: LaunchMode.externalApplication),
          ),
        ],
      ),
    );
  }
}

/// Google Maps link: exact point when the location is verified, else a name search.
Uri mapsUri(MandiInfo r) => Uri.https('www.google.com', '/maps/search/', {
  'api': '1',
  'query': r.verified && r.lat != null && r.lng != null
      ? '${r.lat},${r.lng}'
      : '${r.name} market yard, ${r.district}, ${r.state}',
});

class _LatestTable extends StatelessWidget {
  const _LatestTable({required this.rows, required this.onPick});
  final List<PriceRow> rows;
  final ValueChanged<PriceRow> onPick;

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        for (final c in kCrops)
          if (rows.any((r) => r.crop == c)) ...[
            Container(
              width: double.infinity,
              color: Colors.green.shade50,
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
              child: Text(cropLabel(l, c), style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w700)),
            ),
            for (final r in rows.where((r) => r.crop == c))
              InkWell(
                key: Key('latest-${r.crop}-${r.variety}-${r.grade}'),
                onTap: () => onPick(r),
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Expanded(child: VarietyGrade(r.variety, r.grade, size: 16)),
                          const SizedBox(width: 8),
                          Text(
                            formatRupees(r.modalPrice),
                            style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w800),
                          ),
                        ],
                      ),
                      if (r.minPrice != null && r.maxPrice != null)
                        Text(
                          l.minMaxRange(formatRange(r.minPrice!, r.maxPrice!)),
                          style: TextStyle(fontSize: 14, color: Colors.grey.shade800),
                        ),
                      FreshnessLabel(r.arrivalDate),
                    ],
                  ),
                ),
              ),
          ],
      ],
    );
  }
}

class _ChartSection extends ConsumerStatefulWidget {
  const _ChartSection({required this.q, required this.emptyText});
  final HistoryQuery q;
  final String emptyText;

  @override
  ConsumerState<_ChartSection> createState() => _ChartSectionState();
}

class _ChartSectionState extends ConsumerState<_ChartSection> {
  int? picked; // index into points

  @override
  void didUpdateWidget(covariant _ChartSection old) {
    super.didUpdateWidget(old);
    if (old.q != widget.q) picked = null;
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final h = ref.watch(historyProvider(widget.q));
    return switch (h) {
      AsyncValue(:final value?) when value.value.isEmpty => _Empty(widget.emptyText),
      AsyncValue(:final value?) => _chart(context, value.value),
      AsyncValue(:final error?) when isNetworkError(error) => _NotSaved(
        text: l.chartNotCached,
        onRetry: () => ref.invalidate(historyProvider(widget.q)),
      ),
      AsyncValue(:final error?) => ErrorRetry(
        message: friendlyError(l, error),
        onRetry: () => ref.invalidate(historyProvider(widget.q)),
      ),
      _ => const SizedBox(height: 220, child: Center(child: CircularProgressIndicator())),
    };
  }

  Widget _chart(BuildContext context, List<HistoryPoint> pts) {
    final l = AppLocalizations.of(context);
    final now = ref.watch(clockProvider)();
    final start = DateTime(now.year, now.month, now.day).subtract(const Duration(days: 29));
    double x(DateTime d) => daysOld(start, d).toDouble();
    final lo = pts.map((p) => p.min).reduce((a, b) => a < b ? a : b);
    final hi = pts.map((p) => p.max).reduce((a, b) => a > b ? a : b);
    final pad = ((hi - lo) * 0.1).clamp(100, double.infinity);
    final sel = pts[(picked ?? pts.length - 1).clamp(0, pts.length - 1)];
    const green = Color(0xFF1B5E20);

    LineChartBarData band(double Function(HistoryPoint) f) => LineChartBarData(
      spots: [for (final p in pts) FlSpot(x(p.date), f(p))],
      color: Colors.transparent,
      barWidth: 0,
      dotData: const FlDotData(show: false),
    );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(8, 8, 16, 0),
          child: SizedBox(
            key: const Key('history-chart'),
            height: 240,
            child: LineChart(
              LineChartData(
                minX: 0,
                maxX: 29,
                minY: (lo - pad).clamp(0, double.infinity).toDouble(),
                maxY: hi + pad,
                lineBarsData: [
                  band((p) => p.min),
                  band((p) => p.max),
                  LineChartBarData(
                    spots: [for (final p in pts) FlSpot(x(p.date), p.modal)],
                    color: green,
                    barWidth: 3,
                    dotData: const FlDotData(show: true),
                  ),
                ],
                betweenBarsData: [BetweenBarsData(fromIndex: 0, toIndex: 1, color: green.withValues(alpha: 0.18))],
                gridData: const FlGridData(drawVerticalLine: false),
                borderData: FlBorderData(show: false),
                titlesData: FlTitlesData(
                  topTitles: const AxisTitles(),
                  rightTitles: const AxisTitles(),
                  leftTitles: AxisTitles(
                    sideTitles: SideTitles(
                      showTitles: true,
                      reservedSize: 56,
                      getTitlesWidget: (v, meta) => (v == meta.min || v == meta.max)
                          ? const SizedBox.shrink()
                          : Text(formatIndian(v), style: const TextStyle(fontSize: 11)),
                    ),
                  ),
                  bottomTitles: AxisTitles(
                    sideTitles: SideTitles(
                      showTitles: true,
                      interval: 1,
                      reservedSize: 28,
                      getTitlesWidget: (v, meta) {
                        if (!showDayLabel(v)) return const SizedBox.shrink();
                        final d = start.add(Duration(days: v.round()));
                        return Text('${d.day}/${d.month}', style: const TextStyle(fontSize: 12));
                      },
                    ),
                  ),
                ),
                lineTouchData: LineTouchData(
                  touchSpotThreshold: 24,
                  touchCallback: (event, resp) {
                    final spots = resp?.lineBarSpots;
                    if (!event.isInterestedForInteractions || spots == null || spots.isEmpty) return;
                    final s = spots.firstWhere((s) => s.barIndex == 2, orElse: () => spots.first);
                    final i = pts.indexWhere((p) => x(p.date) == s.x);
                    if (i >= 0 && i != picked) setState(() => picked = i);
                  },
                  touchTooltipData: LineTouchTooltipData(
                    getTooltipItems: (spots) => [
                      for (final s in spots)
                        s.barIndex == 2
                            ? LineTooltipItem(
                                formatRupees(s.y),
                                const TextStyle(color: Colors.white, fontWeight: FontWeight.w700),
                              )
                            : null,
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 4, 16, 0),
          child: Text(l.chartLegend, style: TextStyle(fontSize: 14, color: Colors.grey.shade800)),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 2, 16, 0),
          child: Text(
            switch (chartSeriesGrade(pts)) { final g? => l.chartGrade(g), null => l.chartGradeMixed },
            key: const Key('chart-grade'),
            style: TextStyle(fontSize: 14, color: Colors.grey.shade800),
          ),
        ),
        Container(
          key: const Key('picked-day'),
          margin: const EdgeInsets.fromLTRB(16, 8, 16, 0),
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(color: Colors.green.shade50, borderRadius: BorderRadius.circular(8)),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                l.dayPrices(formatDay(sel.date), formatRupees(sel.modal), formatRange(sel.min, sel.max)),
                style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w600),
              ),
              const SizedBox(height: 2),
              Text(l.chartTapHint, style: TextStyle(fontSize: 13, color: Colors.grey.shade700)),
            ],
          ),
        ),
      ],
    );
  }
}
