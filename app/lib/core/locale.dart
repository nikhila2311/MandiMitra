import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

const kSupportedLanguages = ['te', 'en'];
const _prefKey = 'language';

/// Overridden in main() / tests with a real instance.
final sharedPrefsProvider = Provider<SharedPreferences>(
  (ref) => throw UnimplementedError('sharedPrefsProvider must be overridden'),
);

class LocaleController extends Notifier<Locale> {
  @override
  Locale build() {
    final code = ref.read(sharedPrefsProvider).getString(_prefKey);
    return Locale(kSupportedLanguages.contains(code) ? code! : 'te');
  }

  Future<void> set(String code) async {
    if (!kSupportedLanguages.contains(code)) return;
    state = Locale(code);
    await ref.read(sharedPrefsProvider).setString(_prefKey, code);
  }
}

final localeProvider = NotifierProvider<LocaleController, Locale>(LocaleController.new);
