import 'dart:ui';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../backend/backend_providers.dart';
import 'app_language.dart';

/// Overridden in `main` once storage has loaded.
final sharedPreferencesProvider = Provider<SharedPreferences>(
  (ref) => throw UnimplementedError('Overridden at startup'),
);

final systemLocaleProvider = Provider<Locale>(
  (ref) => PlatformDispatcher.instance.locale,
);

/// Interface language. Changing it rebuilds the UI in place: routes, scroll
/// positions and drafts are kept.
class LanguageController extends Notifier<AppLanguage> {
  static const _key = 'interface_language';

  SharedPreferences get _prefs => ref.read(sharedPreferencesProvider);

  @override
  AppLanguage build() {
    // The account's language wins on sign-in, so it follows the user to other
    // devices.
    ref.listen(sessionProvider, (previous, next) {
      final before = previous?.value;
      final user = next.value;
      if (user == null || user.id == before?.id) return;
      final saved = user.preferredLanguage;
      if (saved == null) {
        _saveToAccount(state);
      } else if (saved != state) {
        state = saved;
        _prefs.setString(_key, saved.tag);
      }
    });
    return AppLanguage.tryParse(_prefs.getString(_key)) ??
        AppLanguage.fromLocale(ref.read(systemLocaleProvider));
  }

  /// Whether the user has picked a language on this device.
  bool get hasChosen => _prefs.containsKey(_key);

  Future<void> select(AppLanguage language) async {
    state = language;
    await _prefs.setString(_key, language.tag);
    await _saveToAccount(language);
  }

  Future<void> _saveToAccount(AppLanguage language) async {
    if (ref.read(sessionProvider).value == null) return;
    try {
      await ref.read(authRepositoryProvider).savePreferredLanguage(language);
    } catch (error) {
      // The device copy is saved, so the choice still holds here.
      debugPrint('Language not saved to account: $error');
    }
  }
}

final languageProvider = NotifierProvider<LanguageController, AppLanguage>(
  LanguageController.new,
);

class DarkModeController extends Notifier<bool> {
  static const _key = 'dark_mode';

  @override
  bool build() => ref.read(sharedPreferencesProvider).getBool(_key) ?? true;

  void set(bool dark) {
    state = dark;
    ref.read(sharedPreferencesProvider).setBool(_key, dark);
  }
}

final darkModeProvider = NotifierProvider<DarkModeController, bool>(
  DarkModeController.new,
);
