import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/crops.dart';
import '../../core/router.dart';
import '../../l10n/app_localizations.dart';
import '../alerts/alerts_screen.dart' show InboxBell;
import '../auth/session.dart';
import '../prices/todays_prices_card.dart';
import '../voice/voice_sheet.dart' show VoiceMicButton;

class HomePage extends ConsumerWidget {
  const HomePage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = AppLocalizations.of(context);
    final t = Theme.of(context).textTheme;
    final p = ref.watch(sessionProvider).profile;
    return Scaffold(
      floatingActionButton: const VoiceMicButton(),
      appBar: AppBar(
        title: Text(l.appName),
        actions: [
          const InboxBell(),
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
        padding: const EdgeInsets.fromLTRB(20, 20, 20, 100), // room for the mic button
        children: [
          if (ref.watch(sessionProvider.select((s) => s.offline)))
            Container(
              key: const Key('app-offline'),
              margin: const EdgeInsets.only(bottom: 16),
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(color: Colors.amber.shade100, borderRadius: BorderRadius.circular(8)),
              child: Row(children: [
                const Icon(Icons.cloud_off, size: 24),
                const SizedBox(width: 10),
                Expanded(child: Text(l.offlineMode, style: const TextStyle(fontSize: 16))),
              ]),
            ),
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
          const SizedBox(height: 16),
          Card(
            key: const Key('home-check-offer'),
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                Text(l.homeOfferQuestion, style: t.titleLarge),
                const SizedBox(height: 6),
                Text(l.homeOfferHint, style: const TextStyle(fontSize: 16)),
                const SizedBox(height: 12),
                FilledButton.icon(
                  key: const Key('home-check-offer-button'),
                  icon: const Icon(Icons.price_check),
                  label: Text(l.checkOfferButton),
                  onPressed: () => context.push(Routes.checkOffer),
                ),
              ]),
            ),
          ),
        ],
      ),
    );
  }
}
