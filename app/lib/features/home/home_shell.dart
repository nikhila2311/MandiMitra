import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../l10n/app_localizations.dart';

class HomeShell extends StatelessWidget {
  const HomeShell({super.key, required this.shell});
  final StatefulNavigationShell shell;

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    return Scaffold(
      body: shell,
      // Labels are short; clamp the phone's text size here so they never wrap or overlap.
      bottomNavigationBar: MediaQuery.withClampedTextScaling(
        maxScaleFactor: 1.1,
        child: NavigationBar(
        selectedIndex: shell.currentIndex,
        onDestinationSelected: (i) => shell.goBranch(i, initialLocation: i == shell.currentIndex),
        destinations: [
          NavigationDestination(icon: const Icon(Icons.home_outlined, size: 28),
              selectedIcon: const Icon(Icons.home, size: 28), label: l.navHome),
          NavigationDestination(icon: const Icon(Icons.compare_arrows, size: 28), label: l.navCompare),
          NavigationDestination(icon: const Icon(Icons.storefront_outlined, size: 28),
              selectedIcon: const Icon(Icons.storefront, size: 28), label: l.navMandis),
          NavigationDestination(icon: const Icon(Icons.local_shipping_outlined, size: 28),
              selectedIcon: const Icon(Icons.local_shipping, size: 28), label: l.navPooling),
          NavigationDestination(icon: const Icon(Icons.receipt_long_outlined, size: 28),
              selectedIcon: const Icon(Icons.receipt_long, size: 28), label: l.navMySales),
        ],
        ),
      ),
    );
  }
}
