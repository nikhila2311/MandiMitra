import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/errors.dart';
import '../../l10n/app_localizations.dart';
import 'session.dart';

class SplashScreen extends ConsumerWidget {
  const SplashScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = AppLocalizations.of(context);
    final s = ref.watch(sessionProvider);
    final String? message = switch (s.status) {
      SessionStatus.notConfigured => l.errNotConfigured,
      SessionStatus.error => friendlyError(l, s.error!),
      SessionStatus.noInternet => l.errFirstLoginOffline,
      _ => null,
    };
    return Scaffold(
      body: SafeArea(
        child: Center(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(Icons.storefront, size: 88, color: Theme.of(context).colorScheme.primary),
                const SizedBox(height: 16),
                Text(l.appName, style: Theme.of(context).textTheme.headlineMedium),
                const SizedBox(height: 32),
                if (message == null) ...[
                  const CircularProgressIndicator(),
                  const SizedBox(height: 16),
                  Text(l.loading),
                ] else ...[
                  Text(message, textAlign: TextAlign.center, style: const TextStyle(fontSize: 18)),
                  if (s.status == SessionStatus.noInternet) ...[
                    const SizedBox(height: 24),
                    FilledButton(
                      key: const Key('retry-connection'),
                      onPressed: () => ref.read(sessionProvider.notifier).retry(),
                      child: Text(l.retry),
                    ),
                  ],
                  if (s.status == SessionStatus.error) ...[
                    const SizedBox(height: 24),
                    FilledButton(
                      onPressed: () => ref.read(sessionProvider.notifier).retry(),
                      child: Text(l.retry),
                    ),
                    TextButton(
                      onPressed: () => ref.read(sessionProvider.notifier).signOut(),
                      child: Text(l.signOut),
                    ),
                  ],
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}
