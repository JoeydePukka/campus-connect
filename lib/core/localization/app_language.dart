import 'dart:ui';

import '../../l10n/generated/app_localizations.dart';

/// The supported languages, shared by interface localization and by content
/// translation. To add one, see docs/LOCALIZATION.md.
enum AppLanguage {
  en('en', 'English', Locale('en')),
  fr('fr', 'Français', Locale('fr')),
  ar('ar', 'العربية', Locale('ar')),
  zh(
    'zh-Hans',
    '简体中文',
    Locale.fromSubtags(languageCode: 'zh', scriptCode: 'Hans'),
  ),
  es('es', 'Español', Locale('es')),
  pt('pt', 'Português', Locale('pt'));

  const AppLanguage(this.tag, this.nativeName, this.locale);

  /// Stored on the account and sent to the server.
  final String tag;

  /// Always shown in the language itself, so people can find their own.
  final String nativeName;
  final Locale locale;

  static AppLanguage? tryParse(String? tag) {
    if (tag == null) return null;
    final base = tag.toLowerCase().split(RegExp('[-_]')).first;
    for (final language in values) {
      if (language.locale.languageCode == base) return language;
    }
    return null;
  }

  static AppLanguage fromLocale(Locale locale) =>
      tryParse(locale.languageCode) ?? en;

  /// Name inside a sentence, in the reader's interface language.
  String nameIn(AppLocalizations l) => switch (this) {
    en => l.langEn,
    fr => l.langFr,
    ar => l.langAr,
    zh => l.langZh,
    es => l.langEs,
    pt => l.langPt,
  };
}
