import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../l10n/app_localizations.dart';
import 'locale.dart';

/// తెలుగు / English switch. Applies app-wide immediately and persists.
/// If [onChanged] is given, it is called instead (e.g. inside a form).
class LanguageToggle extends ConsumerWidget {
  const LanguageToggle({super.key, this.value, this.onChanged});
  final String? value;
  final ValueChanged<String>? onChanged;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = AppLocalizations.of(context);
    final current = value ?? ref.watch(localeProvider).languageCode;
    return SegmentedButton<String>(
      showSelectedIcon: false,
      style: SegmentedButton.styleFrom(
        minimumSize: const Size(0, 52),
        textStyle: const TextStyle(fontSize: 18, fontWeight: FontWeight.w600),
      ),
      segments: [
        ButtonSegment(value: 'te', label: Text(l.langTelugu, key: const Key('lang-te'))),
        ButtonSegment(value: 'en', label: Text(l.langEnglish, key: const Key('lang-en'))),
      ],
      selected: {current},
      onSelectionChanged: (s) {
        final code = s.first;
        ref.read(localeProvider.notifier).set(code);
        onChanged?.call(code);
      },
    );
  }
}
