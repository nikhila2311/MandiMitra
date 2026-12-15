import 'package:flutter/services.dart' show FilteringTextInputFormatter;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/crops.dart';
import '../../core/errors.dart';
import '../../l10n/app_localizations.dart';
import '../pooling/pooling_ui.dart' show fmtQ;
import '../prices/price_logic.dart';
import '../prices/price_models.dart' show Cached;
import 'forecast_logic.dart';
import 'forecast_repository.dart';

/// "Sell now or wait?" for one mandi + crop + variety. Never shows a number
/// without its range; the disclaimer is always visible, whatever the state.
class ForecastCard extends ConsumerStatefulWidget {
  const ForecastCard({
    super.key,
    required this.mandiId,
    required this.crop,
    required this.variety,
    this.quantityQ,
    this.compact = false,
  });
  final int mandiId;
  final String crop;

  /// Null (no variety known) -> "No reliable forecast" (reason: no variety).
  final String? variety;

  /// Null -> amounts per quintal.
  final double? quantityQ;

  /// Compare list: headline only until "details" is tapped (disclaimer always shown).
  final bool compact;

  @override
  ConsumerState<ForecastCard> createState() => _ForecastCardState();
}

class _ForecastCardState extends ConsumerState<ForecastCard> {
  bool _open = false;

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final mandiId = widget.mandiId, crop = widget.crop, quantityQ = widget.quantityQ;
    final details = !widget.compact || _open;
    final v = widget.variety;
    final costs = ref.watch(holdingCostsProvider(crop));
    final async = v == null ? null : ref.watch(forecastProvider((mandiId: mandiId, crop: crop, variety: v)));

    final Widget body;
    if (async == null) {
      body = _NoForecast(noForecastText(l, NoForecastReason.noVariety, crop));
    } else {
      body = switch (async) {
        AsyncValue(:final value?) => _Body(
          cached: value,
          crop: crop,
          costs: costs,
          quantityQ: quantityQ,
          details: details,
        ),
        AsyncValue(:final error?) when isNetworkError(error) => _NoForecast(l.fcNotSaved, icon: Icons.cloud_off),
        AsyncValue(hasError: true) => _NoForecast(l.fcLoadFailed),
        _ => const Padding(
          padding: EdgeInsets.all(16),
          child: Center(child: CircularProgressIndicator()),
        ),
      };
    }

    return Padding(
      key: Key('forecast-card-$mandiId'),
      padding: const EdgeInsets.fromLTRB(12, 8, 12, 8),
      // Material (not a decorated box) so taps inside show their ink
      child: Material(
        color: const Color(0xFFF3F6FB),
        shape: RoundedRectangleBorder(
          side: const BorderSide(color: Color(0xFF0D47A1), width: 1.5),
          borderRadius: BorderRadius.circular(12),
        ),
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  const Icon(Icons.trending_up, color: Color(0xFF0D47A1)),
                  const SizedBox(width: 6),
                  Expanded(
                    child: Text(
                      l.fcTitle,
                      style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w700, color: Color(0xFF0D47A1)),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 6),
              body,
              if (kPerishableCrops.contains(crop))
                Padding(
                  padding: const EdgeInsets.only(top: 8),
                  child: Row(
                    key: const Key('fc-spoilage-warning'),
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Icon(Icons.warning_amber_rounded, color: Colors.orange.shade900),
                      const SizedBox(width: 6),
                      Expanded(
                        child: Text(
                          l.fcSpoilageWarning(cropLabel(l, crop)),
                          style: TextStyle(fontSize: 15, color: Colors.orange.shade900, fontWeight: FontWeight.w600),
                        ),
                      ),
                    ],
                  ),
                ),
              if (details) _CostsRow(crop: crop),
              if (widget.compact)
                Align(
                  alignment: AlignmentDirectional.centerStart,
                  child: TextButton.icon(
                    key: Key('fc-details-$mandiId'),
                    onPressed: () => setState(() => _open = !_open),
                    icon: Icon(_open ? Icons.expand_less : Icons.expand_more),
                    label: Text(_open ? l.fcHideDetails : l.fcShowDetails, style: const TextStyle(fontSize: 15)),
                  ),
                ),
              const Divider(height: 16),
              Text(
                l.fcDisclaimer,
                key: const Key('fc-disclaimer'),
                style: const TextStyle(fontSize: 14, fontStyle: FontStyle.italic, color: Colors.black87),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _NoForecast extends StatelessWidget {
  const _NoForecast(this.text, {this.icon = Icons.info_outline});
  final String text;
  final IconData icon;

  @override
  Widget build(BuildContext context) => Padding(
    key: const Key('fc-none'),
    padding: const EdgeInsets.symmetric(vertical: 6),
    child: Row(
      children: [
        Icon(icon, color: Colors.grey.shade800),
        const SizedBox(width: 8),
        Expanded(
          child: Text(text, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w600)),
        ),
      ],
    ),
  );
}

/// Text for a gain: total for the quantity, or per quintal.
String gainText(AppLocalizations l, double amount, double? quantityQ) {
  final s = formatRupees(amount.abs().round());
  return quantityQ != null && quantityQ > 0 ? s : l.fcPerQuintal(s);
}

/// The real reason there is no forecast, in words.
String noForecastText(AppLocalizations l, NoForecastReason r, String crop, {DateTime? lastMadeOn}) => switch (r) {
  NoForecastReason.noVariety => l.fcReasonNoVariety(cropLabel(l, crop)),
  NoForecastReason.notReliable => l.fcReasonNotReliable(cropLabel(l, crop)),
  NoForecastReason.notEnoughHistory => l.fcReasonHistory(cropLabel(l, crop)),
  NoForecastReason.outOfDate => l.fcReasonStale(lastMadeOn == null ? '—' : formatDay(lastMadeOn)),
};

/// The card's headline: like the row label, except "sell now reasonable" says that
/// no horizon shows a benefit in waiting.
String headlineLabel(AppLocalizations l, HorizonVerdict v, double? quantityQ) =>
    v.verdict == SellVerdict.sellNowReasonable ? l.fcHeadSellReasonable : verdictLabel(l, v, quantityQ);

String verdictLabel(AppLocalizations l, HorizonVerdict v, double? quantityQ) => switch (v.verdict) {
  SellVerdict.waitMayHelp => l.fcWaitMayHelp(gainText(l, v.gain!, quantityQ), v.forecast.horizonDays),
  SellVerdict.sellNowReasonable => l.fcSellReasonable,
  SellVerdict.uncertain => l.fcUncertain,
  SellVerdict.sellNow => l.fcSellNowMoney,
  SellVerdict.rangeOnly => l.fcRangeOnly,
  SellVerdict.noForecast => l.fcNoForecastShort,
};

/// (background, foreground) per verdict; foregrounds >= 4.5:1 on their background.
(Color, Color) verdictColorsFor(SellVerdict v) => switch (v) {
  SellVerdict.waitMayHelp => (const Color(0xFFE8F5E9), const Color(0xFF1B5E20)),
  SellVerdict.sellNowReasonable || SellVerdict.sellNow => (const Color(0xFFE3F2FD), const Color(0xFF0D47A1)),
  SellVerdict.uncertain => (const Color(0xFFFFF8E1), const Color(0xFF7A4F00)),
  SellVerdict.rangeOnly || SellVerdict.noForecast => (const Color(0xFFF5F5F5), const Color(0xFF424242)),
};

class _Body extends StatelessWidget {
  const _Body({
    required this.cached,
    required this.crop,
    required this.costs,
    required this.quantityQ,
    required this.details,
  });
  final Cached<ForecastBundle> cached;
  final String crop;
  final HoldingCosts costs;
  final double? quantityQ;
  final bool details;

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final b = cached.value;
    final fs = [for (final f in b.rows) f.withMinWidth()]..sort((a, b) => a.horizonDays.compareTo(b.horizonDays));
    final vs = [for (final f in fs) verdictFor(f, costs, quantityQ: quantityQ)];
    final usable = fs.where((f) => f.usable).toList();
    if (usable.isEmpty) {
      final r = noForecastReason(rows: fs, lastMadeOn: b.lastMadeOn);
      return _NoForecast(noForecastText(l, r, crop, lastMadeOn: b.lastMadeOn));
    }
    final head = summaryVerdict(vs)!;
    final (bg, fg) = verdictColorsFor(head.verdict);
    final latest = usable.first;
    final scale = barScale(fs)!;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (cached.fromCache)
          Container(
            key: const Key('fc-saved'),
            margin: const EdgeInsets.only(bottom: 6),
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(color: Colors.amber.shade100, borderRadius: BorderRadius.circular(8)),
            child: Row(
              children: [
                const Icon(Icons.cloud_off, size: 20),
                const SizedBox(width: 6),
                Expanded(
                  child: Text(
                    l.fcSavedForecast(formatStamp(cached.fetchedAt)),
                    style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600),
                  ),
                ),
              ],
            ),
          ),
        Container(
          key: Key('fc-verdict-${head.verdict.name}'),
          padding: const EdgeInsets.all(10),
          decoration: BoxDecoration(
            color: bg,
            border: Border.all(color: fg, width: 2),
            borderRadius: BorderRadius.circular(10),
          ),
          child: Text(
            headlineLabel(l, head, quantityQ),
            style: TextStyle(fontSize: 17, fontWeight: FontWeight.w700, color: fg),
          ),
        ),
        if (b.steadyPrice != null)
          Padding(
            padding: const EdgeInsets.only(top: 6),
            child: Text(
              l.fcSteady(formatRupees(b.steadyPrice!.round())),
              key: const Key('fc-steady'),
              style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w600),
            ),
          ),
        if (details) ...[
          const SizedBox(height: 8),
          Text(
            l.fcLatestPrice(formatRupees(latest.lastPrice!.round()), formatDay(latest.lastPriceDate ?? latest.madeOn!)),
            key: const Key('fc-today'),
            style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w600),
          ),
          if (latest.madeOn != null)
            Text(l.fcMadeOn(formatDay(latest.madeOn!)), style: TextStyle(fontSize: 13, color: Colors.grey.shade800)),
          const SizedBox(height: 4),
          for (final v in vs) _HorizonRow(v: v, scale: scale, quantityQ: quantityQ),
          Padding(
            padding: const EdgeInsets.only(top: 4),
            child: Text(l.fcLegend, style: TextStyle(fontSize: 13, color: Colors.grey.shade800)),
          ),
        ],
      ],
    );
  }
}

class _HorizonRow extends StatelessWidget {
  const _HorizonRow({required this.v, required this.scale, required this.quantityQ});
  final HorizonVerdict v;
  final (double, double) scale;
  final double? quantityQ;

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final f = v.forecast;
    final when = l.fcInDays(f.horizonDays);
    final small = TextStyle(fontSize: 13, color: Colors.grey.shade800);
    if (!f.usable) {
      return Padding(
        key: Key('fc-row-${f.horizonDays}'),
        padding: const EdgeInsets.symmetric(vertical: 6),
        child: Text(
          '$when: ${f.metricsTier == ForecastTier.none ? l.fcRowNotReliable : l.fcNoForecastShort}',
          style: const TextStyle(fontSize: 15, color: Colors.black87),
        ),
      );
    }
    final (_, fg) = verdictColorsFor(v.verdict);
    return Padding(
      key: Key('fc-row-${f.horizonDays}'),
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Wrap(
            spacing: 8,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              Text(when, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700)),
              Text(
                l.fcRange(formatRupees(f.low!.round()), formatRupees(f.high!.round())),
                key: Key('fc-range-${f.horizonDays}'),
                style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w600),
              ),
              Text('(${l.fcMiddle(formatRupees(f.mid!.round()))})', style: const TextStyle(fontSize: 15)),
            ],
          ),
          const SizedBox(height: 4),
          SizedBox(
            height: 22,
            width: double.infinity,
            child: CustomPaint(painter: RangeBarPainter(f, scale, color: fg)),
          ),
          Text(
            verdictLabel(l, v, quantityQ),
            key: Key('fc-row-verdict-${f.horizonDays}-${v.verdict.name}'),
            style: TextStyle(fontSize: 14, fontWeight: FontWeight.w600, color: fg),
          ),
          if (v.gain != null && v.verdict != SellVerdict.rangeOnly)
            Text(
              l.fcGainLine(
                gainText(l, v.holding!, quantityQ),
                '${v.gain! < 0 ? '−' : '+'}${gainText(l, v.gain!, quantityQ)}',
              ),
              key: Key('fc-gain-${f.horizonDays}'),
              style: small,
            ),
          if (f.maeModel != null && f.coverage != null)
            Text(
              l.fcTested(formatRupees(f.maeModel!.round()), (f.coverage! * 100).round().toString()),
              key: Key('fc-tested-${f.horizonDays}'),
              style: small,
            ),
        ],
      ),
    );
  }
}

/// Horizontal bar: likely range (low–high), dot = middle, vertical line = latest price.
class RangeBarPainter extends CustomPainter {
  RangeBarPainter(this.f, this.scale, {required this.color});
  final HorizonForecast f;
  final (double, double) scale;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final (lo, hi) = scale;
    double x(double v) => ((v - lo) / (hi - lo)).clamp(0.0, 1.0) * size.width;
    final cy = size.height / 2;
    canvas.drawLine(
      Offset(0, cy),
      Offset(size.width, cy),
      Paint()
        ..color = Colors.grey.shade300
        ..strokeWidth = 2,
    );
    final band = RRect.fromLTRBR(x(f.low!), cy - 6, x(f.high!) + 1, cy + 6, const Radius.circular(6));
    canvas.drawRRect(band, Paint()..color = color.withValues(alpha: 0.30));
    canvas.drawRRect(
      band,
      Paint()
        ..color = color
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.5,
    );
    canvas.drawCircle(Offset(x(f.mid!), cy), 6, Paint()..color = color);
    final t = x(f.lastPrice!);
    canvas.drawLine(
      Offset(t, 0),
      Offset(t, size.height),
      Paint()
        ..color = Colors.black
        ..strokeWidth = 2,
    );
  }

  @override
  bool shouldRepaint(RangeBarPainter old) => old.f != f || old.scale != scale || old.color != color;
}

/// Holding cost summary + "I need the money now" switch + edit sheet.
class _CostsRow extends ConsumerWidget {
  const _CostsRow({required this.crop});
  final String crop;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = AppLocalizations.of(context);
    final c = ref.watch(holdingCostsProvider(crop));
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const SizedBox(height: 6),
        InkWell(
          onTap: () => ref.read(holdingCostsProvider(crop).notifier).set(c.copyWith(needMoneyNow: !c.needMoneyNow)),
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 48),
            child: Row(
              children: [
                Expanded(
                  child: Text(l.fcNeedMoney, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w600)),
                ),
                Switch(
                  key: const Key('fc-money-now'),
                  value: c.needMoneyNow,
                  onChanged: (v) => ref.read(holdingCostsProvider(crop).notifier).set(c.copyWith(needMoneyNow: v)),
                ),
              ],
            ),
          ),
        ),
        Text(
          '${l.fcHoldingCosts}: ${l.fcHoldingSummary(formatRupees(c.storagePerQDay), _pct(c.spoilagePctPerDay))}',
          key: const Key('fc-costs-summary'),
          style: const TextStyle(fontSize: 14),
        ),
        Align(
          alignment: AlignmentDirectional.centerStart,
          child: TextButton.icon(
            key: const Key('fc-edit-costs'),
            icon: const Icon(Icons.tune),
            label: Text(l.fcEditCosts, style: const TextStyle(fontSize: 15)),
            onPressed: () => showModalBottomSheet<void>(
              context: context,
              isScrollControlled: true,
              builder: (_) => HoldingCostsSheet(crop: crop),
            ),
          ),
        ),
      ],
    );
  }
}

String _pct(double v) => fmtQ(double.parse(v.toStringAsFixed(2)));

class HoldingCostsSheet extends ConsumerStatefulWidget {
  const HoldingCostsSheet({super.key, required this.crop});
  final String crop;

  @override
  ConsumerState<HoldingCostsSheet> createState() => _HoldingCostsSheetState();
}

class _HoldingCostsSheetState extends ConsumerState<HoldingCostsSheet> {
  late final HoldingCosts _start = ref.read(holdingCostsProvider(widget.crop));
  late final _storage = TextEditingController(text: fmtQ(_start.storagePerQDay));
  late final _spoil = TextEditingController(text: _pct(_start.spoilagePctPerDay));

  @override
  void dispose() {
    _storage.dispose();
    _spoil.dispose();
    super.dispose();
  }

  double? _parse(String s) {
    final v = double.tryParse(s.replaceAll(',', '').trim());
    return v == null || v < 0 || v.isNaN || v.isInfinite ? null : v;
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final st = _parse(_storage.text), sp = _parse(_spoil.text);
    final ok = st != null && sp != null && sp <= 100;
    final fmt = [FilteringTextInputFormatter.allow(RegExp(r'[0-9.,]'))];
    return Padding(
      padding: EdgeInsets.fromLTRB(16, 16, 16, 16 + MediaQuery.viewInsetsOf(context).bottom),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text('${l.fcHoldingCosts} · ${cropLabel(l, widget.crop)}', style: Theme.of(context).textTheme.titleLarge),
          const SizedBox(height: 4),
          Text(l.fcDefaultsNote, style: TextStyle(fontSize: 14, color: Colors.grey.shade800)),
          const SizedBox(height: 12),
          TextField(
            key: const Key('fc-storage'),
            controller: _storage,
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            inputFormatters: fmt,
            style: const TextStyle(fontSize: 20),
            decoration: InputDecoration(labelText: l.fcStorageLabel, prefixText: '₹ '),
            onChanged: (_) => setState(() {}),
          ),
          const SizedBox(height: 12),
          TextField(
            key: const Key('fc-spoilage'),
            controller: _spoil,
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            inputFormatters: fmt,
            style: const TextStyle(fontSize: 20),
            decoration: InputDecoration(labelText: l.fcSpoilageLabel, suffixText: '%'),
            onChanged: (_) => setState(() {}),
          ),
          const SizedBox(height: 16),
          Wrap(
            alignment: WrapAlignment.end,
            spacing: 8,
            runSpacing: 8,
            children: [
              TextButton(
                key: const Key('fc-use-defaults'),
                onPressed: () async {
                  await ref.read(holdingCostsProvider(widget.crop).notifier).reset();
                  if (context.mounted) Navigator.pop(context);
                },
                child: Text(l.fcUseDefaults),
              ),
              TextButton(onPressed: () => Navigator.pop(context), child: Text(l.cancel)),
              FilledButton(
                key: const Key('fc-save-costs'),
                onPressed: !ok
                    ? null
                    : () async {
                        final cur = ref.read(holdingCostsProvider(widget.crop));
                        await ref
                            .read(holdingCostsProvider(widget.crop).notifier)
                            .set(cur.copyWith(storagePerQDay: st, spoilagePctPerDay: sp));
                        if (context.mounted) Navigator.pop(context);
                      },
                child: Text(l.save),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
