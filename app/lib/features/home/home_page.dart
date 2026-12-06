import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/crops.dart';
import '../../core/router.dart';
import '../../l10n/app_localizations.dart';
import '../auth/session.dart';
import '../prices/todays_prices_card.dart';

class HomePage extends ConsumerWidget {
  const HomePage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = AppLocalizations.of(context);
    final t = Theme.of(context).textTheme;
    final p = ref.watch(sessionProvider).profile;
    return Scaffold(
      appBar: AppBar(
        title: Text(l.appName),
        actions: [
          IconButton(
            key: const Key('open-settings'),
            tooltip: l.settingsTitle,
            iconSize: 30,
            icon: const Icon(Icons.settings),
            onPressed: () => context.push(Routes.settings),
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.all(20),
        children: [
          Text(l.homeGreeting(p?.fullName ?? ''), style: t.headlineSmall),
          const SizedBox(height: 12),
          if (p != null)
            Row(children: [
              const Icon(Icons.place, size: 26),
              const SizedBox(width: 8),
              Expanded(
                child: Text('${p.village}, ${p.district}, ${stateLabel(l, p.state)}',
                    style: t.titleMedium),
              ),
            ]),
          const SizedBox(height: 28),
          Text(l.yourCrops, style: t.titleLarge),
          const SizedBox(height: 10),
          Wrap(
            spacing: 10,
            runSpacing: 10,
            children: [
              for (final c in p?.crops ?? const <String>[])
                Chip(label: Text(cropLabel(l, c), style: const TextStyle(fontSize: 18))),
            ],
          ),
          const SizedBox(height: 24),
          const TodaysPricesCard(),
        ],
      ),
    );
  }
}
