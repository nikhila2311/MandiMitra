import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/errors.dart';
import '../../core/language_toggle.dart';
import '../../core/router.dart';
import '../../l10n/app_localizations.dart';
import '../auth/session.dart';

class SettingsScreen extends ConsumerWidget {
  const SettingsScreen({super.key});

  Future<void> _changeLanguage(WidgetRef ref, BuildContext context, String code) async {
    final s = ref.read(sessionProvider);
    final p = s.profile;
    if (p == null || p.language == code) return;
    try {
      await ref.read(sessionProvider.notifier).saveProfile(p.copyWith(language: code));
    } catch (e) {
      if (!context.mounted) return;
      final l = AppLocalizations.of(context);
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(friendlyError(l, e))));
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = AppLocalizations.of(context);
    return Scaffold(
      appBar: AppBar(title: Text(l.settingsTitle)),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          ListTile(
            minTileHeight: 64,
            leading: const Icon(Icons.person, size: 30),
            title: Text(l.editProfileTitle, style: const TextStyle(fontSize: 20)),
            trailing: const Icon(Icons.chevron_right),
            onTap: () => context.push(Routes.editProfile),
          ),
          const Divider(),
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 12),
            child: Text(l.languageLabel, style: Theme.of(context).textTheme.titleMedium),
          ),
          LanguageToggle(onChanged: (code) => _changeLanguage(ref, context, code)),
          const SizedBox(height: 40),
          OutlinedButton.icon(
            key: const Key('sign-out'),
            onPressed: () => ref.read(sessionProvider.notifier).signOut(),
            icon: const Icon(Icons.logout, size: 26),
            label: Text(l.signOut),
          ),
        ],
      ),
    );
  }
}
