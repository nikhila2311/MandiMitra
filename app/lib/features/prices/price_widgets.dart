import 'package:flutter/rendering.dart' show RenderAbstractViewport;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../l10n/app_localizations.dart';
import '../pooling/pooling_providers.dart' show clockProvider;
import 'price_logic.dart';
import 'price_models.dart';

String freshnessText(AppLocalizations l, Freshness f) => switch (f.kind) {
      FreshnessKind.today => l.freshToday,
      FreshnessKind.yesterday => l.freshYesterday,
      FreshnessKind.daysOld => l.freshDaysOld(f.days),
    };

String distanceText(AppLocalizations l, PriceRow r) => r.distanceKm == null
    ? l.locationNotVerified
    : l.distanceKm(r.distanceKm! < 10 ? r.distanceKm!.toStringAsFixed(1) : r.distanceKm!.round().toString());

/// "Price date: 04-12-2026 · 2 days old"; [compact]: "25-11-2026, 11 days old";
/// [showDate] false: "2 days old". Grey + warning icon when older than 7 days.
class FreshnessLabel extends ConsumerWidget {
  const FreshnessLabel(this.date, {super.key, this.showDate = true, this.compact = false});
  final DateTime date;
  final bool showDate, compact;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = AppLocalizations.of(context);
    final f = Freshness.of(date, ref.watch(clockProvider)());
    final color = f.stale ? Colors.grey.shade700 : Colors.black87;
    final text = compact
        ? '${formatDay(date)}, ${freshnessText(l, f)}'
        : showDate
            ? '${l.priceDate(formatDay(date))} · ${freshnessText(l, f)}'
            : freshnessText(l, f);
    return Row(mainAxisSize: MainAxisSize.min, children: [
      if (f.stale) ...[
        Icon(Icons.warning_amber_rounded, key: const Key('stale-warning'), size: 20, color: Colors.orange.shade800),
        const SizedBox(width: 4),
      ],
      Flexible(child: Text(text, style: TextStyle(fontSize: 15, color: color))),
    ]);
  }
}

/// Small outlined grade label.
class GradeTag extends StatelessWidget {
  const GradeTag(this.grade, {super.key});
  final String grade;

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1),
        decoration: BoxDecoration(
          border: Border.all(color: Colors.grey.shade600),
          borderRadius: BorderRadius.circular(4),
        ),
        child: Text(grade, style: TextStyle(fontSize: 13, color: Colors.grey.shade800)),
      );
}

/// Bold variety name + grade tag.
class VarietyGrade extends StatelessWidget {
  const VarietyGrade(this.variety, this.grade, {super.key, this.size = 17});
  final String variety, grade;
  final double size;

  @override
  Widget build(BuildContext context) => Wrap(
        spacing: 8,
        crossAxisAlignment: WrapCrossAlignment.center,
        children: [
          Text(variety, style: TextStyle(fontSize: size, fontWeight: FontWeight.w600)),
          GradeTag(grade),
        ],
      );
}

/// "Last updated: 18:05, 06-12-2026 (offline)" banner, shown when data came from the cache.
class CachedBanner extends StatelessWidget {
  const CachedBanner(this.cached, {super.key});
  final Cached<Object?> cached;

  @override
  Widget build(BuildContext context) {
    if (!cached.fromCache) return const SizedBox.shrink();
    final l = AppLocalizations.of(context);
    final t = formatStamp(cached.fetchedAt);
    return Container(
      key: const Key('offline-banner'),
      width: double.infinity,
      color: Colors.amber.shade100,
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
      child: Row(children: [
        Icon(cached.offline ? Icons.cloud_off : Icons.sync_problem, size: 22),
        const SizedBox(width: 8),
        Expanded(
          child: Text(cached.offline ? l.lastUpdatedOffline(t) : l.lastUpdatedFailed(t),
              style: const TextStyle(fontSize: 15)),
        ),
      ]),
    );
  }
}

/// Horizontal row of large single-choice chips; the selected chip is scrolled into view.
class ChipRow<T> extends StatefulWidget {
  const ChipRow({super.key, required this.items, required this.selected, required this.label,
      required this.onSelected, this.keyPrefix = 'chip', this.dimmed, this.dimmedSuffix});
  final List<T> items;
  final T selected;
  final String Function(T) label;
  final ValueChanged<T> onSelected;
  final String keyPrefix;

  /// Items shown greyed with [dimmedSuffix] (e.g. "no data"); still tappable.
  final bool Function(T)? dimmed;
  final String? dimmedSuffix;

  @override
  State<ChipRow<T>> createState() => _ChipRowState<T>();
}

class _ChipRowState<T> extends State<ChipRow<T>> {
  bool _isDim(T item) => widget.dimmed?.call(item) ?? false;

  Widget _label(T item) {
    final text = widget.label(item);
    if (!_isDim(item)) return Text(text);
    final suffix = widget.dimmedSuffix == null ? '' : ' · ${widget.dimmedSuffix}';
    // grey 0xFF616161 on white = 6.2:1, still readable
    return Text('$text$suffix',
        style: item == widget.selected ? null : const TextStyle(color: Color(0xFF616161), fontStyle: FontStyle.italic));
  }

  final _selectedKey = GlobalKey();
  final _scroll = ScrollController();
  Object? _shown;

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  void _reveal() {
    final key = (widget.selected, widget.items.length);
    if (key == _shown) return;
    _shown = key;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final c = _selectedKey.currentContext;
      // only when the chip is laid out (an offstage tab's chip row has no size)
      final box = c != null && c.mounted ? c.findRenderObject() : null;
      if (c == null || box is! RenderBox || !box.attached || !box.hasSize || !_scroll.hasClients) return;
      // scroll only this row sideways (Scrollable.ensureVisible would also scroll the page
      // and push the top of the screen out of view)
      final viewport = RenderAbstractViewport.maybeOf(box);
      if (viewport == null) return;
      final p = _scroll.position;
      final to = viewport.getOffsetToReveal(box, 0.5).offset.clamp(p.minScrollExtent, p.maxScrollExtent);
      if ((to - p.pixels).abs() > 0.5) {
        _scroll.animateTo(to, duration: const Duration(milliseconds: 200), curve: Curves.easeOut);
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    _reveal();
    final items = widget.items;
    return SizedBox(
      height: 60,
      child: SingleChildScrollView(
        controller: _scroll,
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
        child: Row(children: [
          for (final (i, item) in items.indexed) ...[
            if (i > 0) const SizedBox(width: 8),
            KeyedSubtree(
              key: item == widget.selected ? _selectedKey : null,
              child: ChoiceChip(
                key: Key('${widget.keyPrefix}-${item ?? 'all'}'),
                label: _label(item),
                side: _isDim(item) && item != widget.selected
                    ? BorderSide(color: Colors.grey.shade400, width: 1.5)
                    : null,
                selected: item == widget.selected,
                onSelected: (_) => widget.onSelected(item),
              ),
            ),
          ],
        ]),
      ),
    );
  }
}

/// Short message at the bottom of the screen (e.g. "this needs internet").
void showNotice(BuildContext context, String text) {
  ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(
      key: const Key('notice'),
      content: Text(text, style: const TextStyle(fontSize: 16)),
      duration: const Duration(seconds: 4),
    ));
}

class ErrorRetry extends StatelessWidget {
  const ErrorRetry({super.key, required this.message, required this.onRetry});
  final String message;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.all(24),
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          Text(message, textAlign: TextAlign.center, style: const TextStyle(fontSize: 18)),
          const SizedBox(height: 16),
          OutlinedButton(onPressed: onRetry, child: Text(AppLocalizations.of(context).retry)),
        ]),
      );
}
