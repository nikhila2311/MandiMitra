import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/crops.dart';
import '../../core/router.dart';
import '../../l10n/app_localizations.dart';
import '../auth/session.dart';
import 'price_logic.dart';
import 'price_models.dart';
import 'price_providers.dart';
import 'price_widgets.dart';

const kHomeRadiusKm = 100;

/// Home: for each of the farmer's crops (+ remembered variety), the nearest mandi's
/// latest price and the best price within 100 km. Tap -> Mandis tab on that crop.
class TodaysPricesCard extends ConsumerWidget {
  const TodaysPricesCard({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = AppLocalizations.of(context);
    final crops = ref.watch(sessionProvider.select((s) => s.profile?.crops ?? const <String>[]));
    if (crops.isEmpty) return const SizedBox.shrink();
    return Card(
      key: const Key('todays-prices'),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 12),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: Text(l.todaysPricesTitle, style: Theme.of(context).textTheme.titleLarge),
          ),
          for (final c in crops) _CropLine(crop: c),
        ]),
      ),
    );
  }
}

class _CropLine extends ConsumerWidget {
  const _CropLine({required this.crop});
  final String crop;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = AppLocalizations.of(context);
    final variety = ref.watch(rememberedVarietyProvider(crop));
    final prices = ref.watch(nearbyPricesProvider((crop: crop, variety: variety, radiusKm: kHomeRadiusKm)));

    Widget line(String label, PriceRow r) => Padding(
          padding: const EdgeInsets.only(top: 4),
          child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(label, style: const TextStyle(fontSize: 16)),
                Wrap(spacing: 8, crossAxisAlignment: WrapCrossAlignment.center, children: [
                  VarietyGrade(r.variety, r.grade, size: 14),
                  Text(distanceText(l, r), style: TextStyle(fontSize: 14, color: Colors.grey.shade800)),
                ]),
                FreshnessLabel(r.arrivalDate, showDate: false),
              ]),
            ),
            const SizedBox(width: 8),
            Text(formatRupees(r.modalPrice), style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w800)),
          ]),
        );

    final Widget body = switch (prices) {
      AsyncValue(:final value?) => () {
          final s = summarize(value.value, radiusKm: kHomeRadiusKm.toDouble());
          if (s.nearest == null) return Text(l.noPricesWithin(kHomeRadiusKm), style: const TextStyle(fontSize: 15));
          return Column(children: [
            line(l.nearestMandi(s.nearest!.mandiName), s.nearest!),
            if (!identical(s.best, s.nearest))
              line(l.bestWithin(kHomeRadiusKm, s.best!.mandiName), s.best!),
            if (value.fromCache) ...[
              const SizedBox(height: 4),
              CachedBanner(value),
            ],
          ]);
        }(),
      AsyncValue(hasError: true) => Text(l.errNoInternet, style: const TextStyle(fontSize: 15)),
      _ => const LinearProgressIndicator(),
    };

    return InkWell(
      key: Key('today-$crop'),
      onTap: () {
        ref.read(selectedCropProvider.notifier).set(crop);
        context.go(Routes.mandis);
      },
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            Expanded(
              child: Text('${cropLabel(l, crop)} · ${variety ?? l.allVarieties}',
                  style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w700)),
            ),
            const Icon(Icons.chevron_right, size: 28),
          ]),
          body,
        ]),
      ),
    );
  }
}
