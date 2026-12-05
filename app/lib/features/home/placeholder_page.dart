import 'package:material_ui/material_ui.dart';

import '../../l10n/app_localizations.dart';

class PlaceholderPage extends StatelessWidget {
  const PlaceholderPage({super.key, required this.module});
  final int module;

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final title = switch (module) {
      4 => l.navCompare,
      3 => l.navMandis,
      8 => l.navPooling,
      _ => l.navMySales,
    };
    return Scaffold(
      appBar: AppBar(title: Text(title)),
      body: Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(Icons.construction, size: 72),
              const SizedBox(height: 16),
              Text(l.comingInModule(module),
                  textAlign: TextAlign.center, style: Theme.of(context).textTheme.titleLarge),
            ],
          ),
        ),
      ),
    );
  }
}
