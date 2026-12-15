import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/errors.dart';
import '../../core/language_toggle.dart';
import '../../core/router.dart';
import '../../l10n/app_localizations.dart';
import '../auth/session.dart';
import '../sales/sales_store.dart';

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

  /// Unsynced sales would be lost: try to upload them first, then warn.
  Future<void> _signOut(BuildContext context, WidgetRef ref) async {
    final session = ref.read(sessionProvider.notifier);
    if (session.pendingSales() > 0) {
      try {
        await ref.read(salesProvider.notifier).sync().timeout(const Duration(seconds: 10));
      } catch (_) {/* still offline: warn below */}
    }
    final n = session.pendingSales();
    if (n > 0) {
      if (!context.mounted) return;
      final l = AppLocalizations.of(context);
      final go = await showDialog<bool>(
        context: context,
        builder: (c) => AlertDialog(
          key: const Key('signout-unsynced'),
          title: Text(l.signOut),
          content: Text(l.signOutUnsynced(n), style: const TextStyle(fontSize: 17)),
          actions: [
            TextButton(key: const Key('signout-cancel'), onPressed: () => Navigator.pop(c, false), child: Text(l.cancel)),
            FilledButton(
              key: const Key('signout-anyway'),
              style: FilledButton.styleFrom(backgroundColor: const Color(0xFFB71C1C), minimumSize: const Size(96, 48)),
              onPressed: () => Navigator.pop(c, true),
              child: Text(l.signOutAnyway),
            ),
          ],
        ),
      );
      if (go != true) return;
    }
    await session.signOut();
  }

  /// Settings -> Delete my account: confirm, then delete on the server.
  Future<void> _deleteAccount(BuildContext context, WidgetRef ref) async {
    final l = AppLocalizations.of(context);
    final go = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        key: const Key('delete-account-dialog'),
        title: Text(l.deleteAccountTitle),
        content: SingleChildScrollView(
          child: Text(l.deleteAccountBody, style: const TextStyle(fontSize: 17)),
        ),
        actions: [
          TextButton(
              key: const Key('delete-account-cancel'),
              onPressed: () => Navigator.pop(c, false),
              child: Text(l.cancel)),
          FilledButton(
            key: const Key('delete-account-confirm'),
            style: FilledButton.styleFrom(
                backgroundColor: const Color(0xFFB71C1C), minimumSize: const Size(96, 48)),
            onPressed: () => Navigator.pop(c, true),
            child: Text(l.deleteAccountConfirm),
          ),
        ],
      ),
    );
    if (go != true || !context.mounted) return;
    final messenger = ScaffoldMessenger.of(context);
    try {
      await ref.read(sessionProvider.notifier).deleteAccount();
      messenger.showSnackBar(SnackBar(content: Text(l.deleteAccountDone)));
    } on AccountDeleteOffline {
      messenger.showSnackBar(SnackBar(content: Text(l.deleteAccountOffline)));
    } catch (e) {
      messenger.showSnackBar(SnackBar(content: Text(friendlyError(l, e))));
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
          ListTile(
            key: const Key('settings-alerts'),
            minTileHeight: 64,
            leading: const Icon(Icons.add_alert, size: 30),
            title: Text(l.settingsAlerts, style: const TextStyle(fontSize: 20)),
            trailing: const Icon(Icons.chevron_right),
            onTap: () => context.push('${Routes.alerts}?tab=rules'),
          ),
          ListTile(
            key: const Key('settings-notif-prefs'),
            minTileHeight: 64,
            leading: const Icon(Icons.notifications, size: 30),
            title: Text(l.notifSettingsTitle, style: const TextStyle(fontSize: 20)),
            trailing: const Icon(Icons.chevron_right),
            onTap: () => context.push(Routes.alertPrefs),
          ),
          ListTile(
            key: const Key('settings-about'),
            minTileHeight: 64,
            leading: const Icon(Icons.privacy_tip, size: 30),
            title: Text(l.aboutTitle, style: const TextStyle(fontSize: 20)),
            trailing: const Icon(Icons.chevron_right),
            onTap: () => context.push(Routes.about),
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
            onPressed: () => _signOut(context, ref),
            icon: const Icon(Icons.logout, size: 26),
            label: Text(l.signOut),
          ),
          const SizedBox(height: 32),
          TextButton.icon(
            key: const Key('delete-account'),
            style: TextButton.styleFrom(foregroundColor: const Color(0xFFB71C1C)),
            onPressed: () => _deleteAccount(context, ref),
            icon: const Icon(Icons.delete_forever, size: 26),
            label: Text(l.deleteAccount),
          ),
        ],
      ),
    );
  }
}
