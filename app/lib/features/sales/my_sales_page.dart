import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/crops.dart';
import '../../core/router.dart';
import '../../l10n/app_localizations.dart';
import '../pooling/pooling_providers.dart' show clockProvider;
import '../prices/price_logic.dart';
import '../prices/price_providers.dart' show cropOrderProvider;
import '../prices/price_widgets.dart';
import 'sale.dart';
import 'sale_form_screen.dart';
import 'sales_store.dart';
import 'sales_widgets.dart';

class _Filter extends Notifier<SalesFilter> {
  @override
  SalesFilter build() => SalesFilter.all;
  void set(SalesFilter f) => state = f;
}

final salesFilterProvider = NotifierProvider<_Filter, SalesFilter>(_Filter.new);

class _CropFilter extends Notifier<String?> {
  @override
  String? build() => null;
  void set(String? c) => state = c;
}

final salesCropFilterProvider = NotifierProvider<_CropFilter, String?>(_CropFilter.new);

class MySalesPage extends ConsumerWidget {
  const MySalesPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = AppLocalizations.of(context);
    final st = ref.watch(salesProvider);
    final now = ref.watch(clockProvider)();
    final filter = ref.watch(salesFilterProvider);
    final cropF = ref.watch(salesCropFilterProvider);
    final crops = {for (final s in st.sales) s.crop};
    final shown = st.sales
        .where((s) => matchesFilter(s, filter, now) && (cropF == null || s.crop == cropF))
        .toList();

    return Scaffold(
      appBar: AppBar(
        title: Text(l.navMySales),
        actions: [
          if (st.syncing)
            const Padding(
              padding: EdgeInsets.all(16),
              child: SizedBox(width: 22, height: 22, child: CircularProgressIndicator(strokeWidth: 2.5, color: Colors.white)),
            )
          else
            IconButton(
              key: const Key('sales-sync'),
              tooltip: l.syncNow,
              iconSize: 28,
              icon: Icon(st.unsynced > 0 ? Icons.cloud_upload_outlined : Icons.cloud_done_outlined),
              onPressed: () async {
                await ref.read(salesProvider.notifier).sync();
                if (context.mounted && ref.read(salesProvider).unsynced > 0) {
                  showNotice(context, l.syncLater);
                }
              },
            ),
        ],
      ),
      body: RefreshIndicator(
        onRefresh: () => ref.read(salesProvider.notifier).sync(),
        child: ListView(
          key: const Key('sales-list'),
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.only(bottom: 32),
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(12, 12, 12, 4),
              child: Row(children: [
                Expanded(
                  child: FilledButton.icon(
                    key: const Key('sales-check-offer'),
                    icon: const Icon(Icons.price_check),
                    label: Text(l.checkOfferButton, maxLines: 1, overflow: TextOverflow.ellipsis),
                    onPressed: () => context.push(Routes.checkOffer),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: OutlinedButton.icon(
                    key: const Key('sales-add'),
                    style: OutlinedButton.styleFrom(minimumSize: const Size.fromHeight(56)),
                    icon: const Icon(Icons.add),
                    label: Text(l.addSale, maxLines: 1, overflow: TextOverflow.ellipsis),
                    onPressed: () => context.push(Routes.sale, extra: SaleFormArgs(draft: newSaleDraft(ref), isNew: true)),
                  ),
                ),
              ]),
            ),
            if (st.unsynced > 0)
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 4, 16, 0),
                child: Row(children: [
                  const Icon(Icons.cloud_off, size: 20),
                  const SizedBox(width: 6),
                  Expanded(child: Text(l.notSyncedCount(st.unsynced), key: const Key('unsynced-banner'),
                      style: const TextStyle(fontSize: 15))),
                ]),
              ),
            _SeasonCard(summary: seasonSummary(st.sales, now), now: now),
            ChipRow<String>(
              keyPrefix: 'sales-filter',
              items: [for (final f in SalesFilter.values) f.name],
              selected: filter.name,
              label: (f) => filterLabel(l, SalesFilter.values.byName(f)),
              onSelected: (f) => ref.read(salesFilterProvider.notifier).set(SalesFilter.values.byName(f)),
            ),
            if (crops.length > 1)
              ChipRow<String?>(
                keyPrefix: 'sales-crop',
                items: [null, ...kCrops.where(crops.contains)],
                selected: cropF,
                label: (c) => c == null ? l.allCrops : cropLabel(l, c),
                onSelected: (c) => ref.read(salesCropFilterProvider.notifier).set(c),
              ),
            if (st.sales.isEmpty)
              Padding(padding: const EdgeInsets.all(24), child: Text(l.salesEmpty, textAlign: TextAlign.center,
                  style: const TextStyle(fontSize: 18)))
            else if (shown.isEmpty)
              Padding(padding: const EdgeInsets.all(24), child: Text(l.salesNoneForFilter, textAlign: TextAlign.center,
                  style: const TextStyle(fontSize: 18))),
            for (final s in shown) SaleTile(sale: s, now: now),
          ],
        ),
      ),
    );
  }
}

/// Empty sale for "Add sale" (today, farmer's first crop).
Sale newSaleDraft(WidgetRef ref, {String? crop}) {
  final now = ref.read(clockProvider)();
  return Sale(
    id: newUuid(),
    userId: '',
    createdAt: now,
    updatedAt: now,
    saleDate: DateTime(now.year, now.month, now.day),
    crop: crop ?? ref.read(cropOrderProvider).first,
    quantityQ: 0,
    stage: SaleStage.sold,
  );
}

class _SeasonCard extends StatelessWidget {
  const _SeasonCard({required this.summary, required this.now});
  final SeasonSummary summary;
  final DateTime now;

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    Widget line(String k, String v, {Key? key, Color? color}) => Padding(
          padding: const EdgeInsets.only(top: 4),
          child: Row(children: [
            Expanded(child: Text(k, style: const TextStyle(fontSize: 16))),
            Text(v, key: key, style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700, color: color)),
          ]),
        );
    return Card(
      key: const Key('season-card'),
      margin: const EdgeInsets.fromLTRB(12, 10, 12, 6),
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(seasonLabel(l, now), key: const Key('season-title'), style: Theme.of(context).textTheme.titleLarge),
          line(l.seasonQtySold, qText(l, summary.quantitySold), key: const Key('season-qty')),
          line(l.seasonReceived, formatRupees(summary.received), key: const Key('season-received')),
          line(l.seasonPending, formatRupees(summary.pendingDues), key: const Key('season-pending'),
              color: summary.pendingDues > 0 ? const Color(0xFFB33C00) : null),
          if (summary.overdue > 0)
            Padding(
              padding: const EdgeInsets.only(top: 6),
              child: Row(children: [
                const Icon(Icons.error, color: Color(0xFFB71C1C), size: 20),
                const SizedBox(width: 6),
                Expanded(child: Text(l.overdueCount(summary.overdue), key: const Key('season-overdue'),
                    style: const TextStyle(fontSize: 16, color: Color(0xFFB71C1C), fontWeight: FontWeight.w600))),
              ]),
            ),
        ]),
      ),
    );
  }
}

class SaleTile extends StatelessWidget {
  const SaleTile({super.key, required this.sale, required this.now});
  final Sale sale;
  final DateTime now;

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final s = sale;
    final overdue = isOverdue(s, now);
    const red = Color(0xFFB71C1C);
    final title = [cropLabel(l, s.crop), if (s.variety?.isNotEmpty ?? false) s.variety].join(' · ');
    final line2 = [
      formatDay(s.saleDate),
      qText(l, s.quantityQ),
      if (s.price != null) '${formatRupees(s.price!)}/${l.unitQ}',
    ].join(' · ');
    return Card(
      key: Key('sale-${s.id}'),
      margin: const EdgeInsets.fromLTRB(12, 6, 12, 6),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
        side: overdue ? const BorderSide(color: red, width: 2.5) : BorderSide(color: Colors.grey.shade400),
      ),
      color: overdue ? const Color(0xFFFFEBEE) : null,
      child: InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: () => context.push(Routes.sale, extra: SaleFormArgs(draft: s)),
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Row(children: [
              Expanded(child: Text(title, style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w700))),
              if (!s.synced)
                Tooltip(
                  message: l.notSynced,
                  child: Icon(Icons.cloud_off, key: Key('not-synced-${s.id}'), size: 22, color: Colors.grey.shade700),
                ),
            ]),
            const SizedBox(height: 2),
            Text(line2, style: const TextStyle(fontSize: 16)),
            if (s.mandiLabel.isNotEmpty) Text(s.mandiLabel, style: TextStyle(fontSize: 15, color: Colors.grey.shade800)),
            if (s.netReceived != null)
              Text(l.saleNetShort(formatRupees(s.netReceived!)), style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w600)),
            const SizedBox(height: 6),
            Wrap(spacing: 6, runSpacing: 6, children: [
              StatusChip(stageLabel(l, s.stage), color: s.stage == SaleStage.sold ? const Color(0xFF0D47A1) : const Color(0xFF424242)),
              if (s.stage == SaleStage.sold) StatusChip(paymentLabel(l, s.paymentStatus), color: kPayColors[s.paymentStatus]!),
              if (overdue)
                StatusChip(l.overdueSince(formatDay(s.dueDate!)), key: Key('overdue-${s.id}'), color: red, icon: Icons.error),
            ]),
          ]),
        ),
      ),
    );
  }
}
