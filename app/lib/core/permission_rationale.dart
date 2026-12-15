import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../l10n/app_localizations.dart';

/// Permissions explained in plain words before Android's own dialog. Asked only
/// when the farmer uses the feature, never at launch. (The mic has its own note in
/// the voice sheet.)
enum AppPermission { location, notifications }

/// The app's root navigator (given to GoRouter) so services can show the dialog.
final rootNavigatorKeyProvider = Provider<GlobalKey<NavigatorState>>((ref) => GlobalKey<NavigatorState>());

/// true = go on to the system dialog; false = "Not now".
typedef PermissionExplainer = Future<bool> Function(AppPermission p);

final permissionExplainerProvider = Provider<PermissionExplainer>((ref) {
  final key = ref.watch(rootNavigatorKeyProvider);
  return (p) async {
    final ctx = key.currentContext;
    if (ctx == null || !ctx.mounted) return true;
    return await showPermissionExplainer(ctx, p) ?? false;
  };
});

Future<bool?> showPermissionExplainer(BuildContext context, AppPermission p) {
  final l = AppLocalizations.of(context);
  final (icon, title, body) = switch (p) {
    AppPermission.location => (Icons.location_on, l.permLocationTitle, l.permLocationBody),
    AppPermission.notifications => (Icons.notifications_active, l.permNotifTitle, l.permNotifBody),
  };
  return showDialog<bool>(
    context: context,
    builder: (c) => AlertDialog(
      key: Key('perm-why-${p.name}'),
      icon: Icon(icon, size: 36),
      title: Text(title),
      content: Text(body, style: const TextStyle(fontSize: 17)),
      actions: [
        TextButton(key: const Key('perm-not-now'), onPressed: () => Navigator.pop(c, false), child: Text(l.permNotNow)),
        FilledButton(key: const Key('perm-continue'), onPressed: () => Navigator.pop(c, true), child: Text(l.permContinue)),
      ],
    ),
  );
}
