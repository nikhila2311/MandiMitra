import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/errors.dart';
import '../../core/language_toggle.dart';
import '../../l10n/app_localizations.dart';
import 'auth_repository.dart';

class LoginScreen extends ConsumerStatefulWidget {
  const LoginScreen({super.key});

  @override
  ConsumerState<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends ConsumerState<LoginScreen> {
  bool _busy = false;
  Object? _error;

  Future<void> _signIn() async {
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await ref.read(authRepositoryProvider).signInWithGoogle();
      // Session listener + router redirect take it from here.
    } catch (e) {
      if (mounted) setState(() => _error = e);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final t = Theme.of(context).textTheme;
    return Scaffold(
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(24),
          children: [
            Align(alignment: Alignment.centerRight, child: const LanguageToggle()),
            const SizedBox(height: 48),
            Icon(Icons.storefront, size: 96, color: Theme.of(context).colorScheme.primary),
            const SizedBox(height: 16),
            Text(l.appName, textAlign: TextAlign.center, style: t.headlineLarge),
            const SizedBox(height: 12),
            Text(l.tagline, textAlign: TextAlign.center, style: t.titleMedium),
            const SizedBox(height: 48),
            FilledButton.icon(
              key: const Key('google-signin'),
              onPressed: _busy ? null : _signIn,
              icon: _busy
                  ? const SizedBox(
                      width: 24, height: 24, child: CircularProgressIndicator(strokeWidth: 3))
                  : const Icon(Icons.login, size: 28),
              label: Text(l.continueWithGoogle),
            ),
            if (_error != null) ...[
              const SizedBox(height: 16),
              Text(
                friendlyError(l, _error!),
                textAlign: TextAlign.center,
                style: TextStyle(fontSize: 18, color: Theme.of(context).colorScheme.error),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
