import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:package_info_plus/package_info_plus.dart';

import '../../l10n/app_localizations.dart';

/// App version; overridable in tests.
final appVersionProvider = FutureProvider<String>((ref) async {
  final p = await PackageInfo.fromPlatform();
  return '${p.version}+${p.buildNumber}';
});

/// About & privacy (Settings): what is stored and why, what is shared, data sources
/// with attribution, "estimates only", version and open-source licences.
/// Same text as PRIVACY.md in the repo.
class AboutScreen extends ConsumerWidget {
  const AboutScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = AppLocalizations.of(context);
    final version = ref.watch(appVersionProvider).value ?? '';
    final h = Theme.of(context).textTheme.titleLarge;
    Widget section(String key, String title, String body) => Padding(
          key: Key(key),
          padding: const EdgeInsets.only(top: 20),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Semantics(header: true, child: Text(title, style: h)),
            const SizedBox(height: 8),
            Text(body, style: const TextStyle(fontSize: 17, height: 1.45)),
          ]),
        );
    return Scaffold(
      appBar: AppBar(title: Text(l.aboutTitle)),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
        children: [
          Row(children: [
            Image.asset('assets/branding/icon.png', width: 56, height: 56, semanticLabel: l.appName),
            const SizedBox(width: 12),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(l.appName, style: Theme.of(context).textTheme.headlineSmall),
                if (version.isNotEmpty) Text(l.aboutVersion(version), key: const Key('about-version')),
              ]),
            ),
          ]),
          const SizedBox(height: 12),
          Text(l.aboutIntro, style: const TextStyle(fontSize: 17, height: 1.45)),
          section('about-stored', l.aboutStoredTitle, l.aboutStoredBody),
          section('about-shared', l.aboutSharedTitle, l.aboutSharedBody),
          section('about-sources', l.aboutSourcesTitle, l.aboutSourcesBody),
          const SizedBox(height: 20),
          Container(
            key: const Key('about-estimates'),
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(color: const Color(0xFFFFF8E1), borderRadius: BorderRadius.circular(8)),
            child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
              const Icon(Icons.info_outline, color: Color(0xFF7A4F00)),
              const SizedBox(width: 8),
              Expanded(child: Text(l.aboutEstimates, style: const TextStyle(fontSize: 16, color: Color(0xFF4E3200)))),
            ]),
          ),
          const SizedBox(height: 20),
          OutlinedButton.icon(
            key: const Key('about-licences'),
            icon: const Icon(Icons.description),
            label: Text(l.aboutLicences),
            onPressed: () => showLicensePage(
              context: context,
              applicationName: l.appName,
              applicationVersion: version,
              applicationIcon: Image.asset('assets/branding/icon.png', width: 48, height: 48),
            ),
          ),
        ],
      ),
    );
  }
}
