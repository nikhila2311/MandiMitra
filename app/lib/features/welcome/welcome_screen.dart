import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/errors.dart';
import '../../core/language_toggle.dart';
import '../../core/locale.dart';
import '../../l10n/app_localizations.dart';
import '../auth/auth_repository.dart';

/// SharedPreferences key: the first-run welcome was seen (or skipped).
const kWelcomeDoneKey = 'welcome_done';

class WelcomeDone extends Notifier<bool> {
  @override
  bool build() => ref.read(sharedPrefsProvider).getBool(kWelcomeDoneKey) ?? false;

  Future<void> markDone() async {
    await ref.read(sharedPrefsProvider).setBool(kWelcomeDoneKey, true);
    state = true;
  }
}

final welcomeDoneProvider = NotifierProvider<WelcomeDone, bool>(WelcomeDone.new);

/// First run: 3 short, skippable pages (what it does; prices, forecasts, alerts;
/// language + permissions explained + "Continue with Google"). Shown once.
class WelcomeScreen extends ConsumerStatefulWidget {
  const WelcomeScreen({super.key});

  @override
  ConsumerState<WelcomeScreen> createState() => _WelcomeScreenState();
}

class _WelcomeScreenState extends ConsumerState<WelcomeScreen> {
  final _pages = PageController();
  int _page = 0;
  bool _busy = false;
  Object? _error;

  static const _count = 3;

  @override
  void dispose() {
    _pages.dispose();
    super.dispose();
  }

  void _next() => _pages.nextPage(duration: const Duration(milliseconds: 250), curve: Curves.easeOut);

  Future<void> _signIn() async {
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await ref.read(authRepositoryProvider).signInWithGoogle();
      await ref.read(welcomeDoneProvider.notifier).markDone();
    } on SignInCancelled {
      // stay here; the farmer can try again or skip
    } catch (e) {
      if (mounted) setState(() => _error = e);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final primary = Theme.of(context).colorScheme.primary;
    return Scaffold(
      key: const Key('welcome'),
      body: SafeArea(
        child: Column(children: [
          Align(
            alignment: AlignmentDirectional.centerEnd,
            child: Padding(
              padding: const EdgeInsets.all(8),
              child: TextButton(
                key: const Key('welcome-skip'),
                onPressed: () => ref.read(welcomeDoneProvider.notifier).markDone(),
                child: Text(l.welcomeSkip, style: const TextStyle(fontSize: 18)),
              ),
            ),
          ),
          Expanded(
            child: PageView(
              controller: _pages,
              onPageChanged: (i) => setState(() => _page = i),
              children: [
                _Page(
                  key: const Key('welcome-1'),
                  icon: Icons.currency_rupee,
                  title: l.welcome1Title,
                  body: l.welcome1Body,
                ),
                _Page(
                  key: const Key('welcome-2'),
                  icon: Icons.insights,
                  title: l.welcome2Title,
                  body: l.welcome2Body,
                ),
                ListView(
                  key: const Key('welcome-3'),
                  padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 8),
                  children: [
                    Text(l.welcome3Title, style: Theme.of(context).textTheme.headlineSmall),
                    const SizedBox(height: 12),
                    const LanguageToggle(),
                    const SizedBox(height: 24),
                    Text(l.welcomePermsTitle, style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w600)),
                    const SizedBox(height: 8),
                    for (final (icon, text) in [
                      (Icons.location_on, l.welcomePermLocation),
                      (Icons.notifications, l.welcomePermNotif),
                      (Icons.mic, l.welcomePermMic),
                    ])
                      Padding(
                        padding: const EdgeInsets.symmetric(vertical: 6),
                        child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                          Icon(icon, color: primary, size: 28),
                          const SizedBox(width: 12),
                          Expanded(child: Text(text, style: const TextStyle(fontSize: 17))),
                        ]),
                      ),
                    const SizedBox(height: 24),
                    FilledButton.icon(
                      key: const Key('welcome-google'),
                      onPressed: _busy ? null : _signIn,
                      icon: _busy
                          ? const SizedBox(width: 24, height: 24, child: CircularProgressIndicator(strokeWidth: 3))
                          : const Icon(Icons.login, size: 28),
                      label: Text(l.continueWithGoogle),
                    ),
                    if (_error != null) ...[
                      const SizedBox(height: 12),
                      Text(friendlyError(l, _error!),
                          key: const Key('welcome-error'),
                          textAlign: TextAlign.center,
                          style: TextStyle(fontSize: 17, color: Theme.of(context).colorScheme.error)),
                    ],
                  ],
                ),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(24, 8, 24, 16),
            child: Row(children: [
              Semantics(
                label: l.welcomePage(_page + 1, _count),
                child: ExcludeSemantics(
                  child: Row(children: [
                    for (var i = 0; i < _count; i++)
                      Container(
                        width: i == _page ? 22 : 10,
                        height: 10,
                        margin: const EdgeInsets.only(right: 6),
                        decoration: BoxDecoration(
                          color: i == _page ? primary : Colors.grey.shade400,
                          borderRadius: BorderRadius.circular(5),
                        ),
                      ),
                  ]),
                ),
              ),
              const Spacer(),
              if (_page < _count - 1)
                FilledButton(
                  key: const Key('welcome-next'),
                  // theme buttons are full-width; inside this Row give it a real width
                  style: FilledButton.styleFrom(minimumSize: const Size(120, 56)),
                  onPressed: _next,
                  child: Text(l.welcomeNext),
                ),
            ]),
          ),
        ]),
      ),
    );
  }
}

class _Page extends StatelessWidget {
  const _Page({super.key, required this.icon, required this.title, required this.body});
  final IconData icon;
  final String title, body;

  @override
  Widget build(BuildContext context) => ListView(
        padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 16),
        children: [
          Icon(icon, size: 96, color: Theme.of(context).colorScheme.primary),
          const SizedBox(height: 24),
          Text(title, textAlign: TextAlign.center, style: Theme.of(context).textTheme.headlineSmall),
          const SizedBox(height: 16),
          Text(body, textAlign: TextAlign.center, style: const TextStyle(fontSize: 19, height: 1.4)),
        ],
      );
}
