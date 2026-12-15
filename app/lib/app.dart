import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import 'core/locale.dart';
import 'core/router.dart';
import 'core/theme.dart';
import 'features/alerts/push_controller.dart';
import 'l10n/app_localizations.dart';

class MandiMitraApp extends ConsumerWidget {
  const MandiMitraApp({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    // pushes: token sync + opening the right screen from a tap (lives as long as the app)
    ref.listen(pushControllerProvider, (_, _) {});
    return MaterialApp.router(
      onGenerateTitle: (c) => AppLocalizations.of(c).appName,
      debugShowCheckedModeBanner: false,
      theme: buildTheme(),
      locale: ref.watch(localeProvider),
      supportedLocales: AppLocalizations.supportedLocales,
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      routerConfig: ref.watch(routerProvider),
    );
  }
}
