import 'dart:convert';
import 'dart:io';

import 'package:campus_connect/core/localization/app_language.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support.dart';

Map<String, dynamic> arb(String code) =>
    jsonDecode(File('lib/l10n/app_$code.arb').readAsStringSync())
        as Map<String, dynamic>;

void main() {
  test('every language has exactly the same strings, none empty', () {
    final english = arb('en').keys.where((k) => !k.startsWith('@')).toSet();
    for (final code in ['fr', 'ar', 'zh', 'es', 'pt']) {
      final other = arb(code)..removeWhere((k, _) => k.startsWith('@'));
      expect(other.keys.toSet(), english, reason: code);
      expect(other.values.where((v) => '$v'.trim().isEmpty), isEmpty);
    }
  });

  test('no interface text is hardcoded in widgets', () {
    // String literals passed to common text-bearing places must not contain
    // words. Interpolations such as '${AppConfig.appName}' are allowed.
    final suspicious = RegExp(
      r'''(Text\(|label(Text)?:|hintText:|tooltip:|title:)\s*(const )?(Text\()?\s*['"][^'"$]*[A-Za-z]{2,}''',
    );
    final offenders = [
      for (final file
          in Directory('lib')
              .listSync(recursive: true)
              .whereType<File>()
              .where((f) => f.path.endsWith('.dart'))
              .where((f) => !f.path.contains('generated')))
        if (suspicious.hasMatch(file.readAsStringSync())) file.path,
    ];
    expect(offenders, isEmpty);
  });

  test('language tags map to supported languages', () {
    expect(AppLanguage.tryParse('zh-Hans'), AppLanguage.zh);
    expect(AppLanguage.tryParse('zh_CN'), AppLanguage.zh);
    expect(AppLanguage.tryParse('pt-BR'), AppLanguage.pt);
    expect(AppLanguage.tryParse('de'), isNull);
    expect(AppLanguage.fromLocale(const Locale('de')), AppLanguage.en);
  });

  test('Arabic counts use the right plural forms', () {
    final l = strings(AppLanguage.ar);
    expect(l.commentCount(0), 'لا تعليقات');
    expect(l.commentCount(2), 'تعليقان');
    expect(l.commentCount(5), contains('تعليقات'));
    expect(l.commentCount(11), contains('تعليقًا'));
  });

  for (final language in AppLanguage.values) {
    testWidgets('all main screens are in ${language.name}', (tester) async {
      await pumpCampusConnect(tester, language: language);
      final l = strings(language);

      expect(find.text(l.newPost), findsOneWidget);
      expect(find.text(l.devBanner), findsOneWidget);
      await tester.tap(tab(l.navAnonymous));
      await tester.pumpAndSettle();
      expect(find.text(l.anonymousTitle), findsOneWidget);
      await tester.tap(tab(l.navMessages));
      await tester.pumpAndSettle();
      expect(find.text(l.messagesTitle), findsWidgets);
      await tester.tap(tab(l.navProfile));
      await tester.pumpAndSettle();
      expect(find.text(l.editBio), findsOneWidget);
      await tester.tap(find.byTooltip(l.settingsTitle));
      await tester.pumpAndSettle();
      expect(find.text(l.chooseLanguageHint), findsOneWidget);

      final expected = language == AppLanguage.ar
          ? TextDirection.rtl
          : TextDirection.ltr;
      expect(
        Directionality.of(tester.element(find.text(l.chooseLanguageHint))),
        expected,
      );
    });
  }

  testWidgets('first launch picks a language, which survives a restart', (
    tester,
  ) async {
    await pumpCampusConnect(tester, language: null, user: null);
    expect(find.text(strings(AppLanguage.en).chooseLanguage), findsOneWidget);

    await tester.tap(find.text('Français'));
    await tester.pumpAndSettle();
    final fr = strings(AppLanguage.fr);
    expect(find.text(fr.chooseLanguage), findsOneWidget);
    await tester.ensureVisible(find.text(fr.continueLabel));
    await tester.pumpAndSettle();
    await tester.tap(find.text(fr.continueLabel));
    await tester.pumpAndSettle();
    expect(find.text(fr.email), findsOneWidget);

    await pumpCampusConnect(tester, user: null, keepStorage: true);
    expect(find.text(fr.signIn), findsOneWidget);
  });

  testWidgets('switching language keeps the session, page and draft', (
    tester,
  ) async {
    await pumpCampusConnect(tester);
    final en = strings(AppLanguage.en);
    await openWriteSheet(tester);
    await tester.enterText(find.byType(EditableText), 'My draft');
    Navigator.of(tester.element(find.byType(EditableText))).pop();
    await tester.pumpAndSettle();
    await tester.tap(tab(en.navProfile));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip(en.settingsTitle));
    await tester.pumpAndSettle();
    await tester.tap(find.text('العربية'));
    await tester.pumpAndSettle();

    final ar = strings(AppLanguage.ar);
    expect(find.text(ar.settingsTitle), findsOneWidget);
    await tester.tap(tab(ar.navHome));
    await tester.pumpAndSettle();
    await openWriteSheet(tester);
    expect(find.text('My draft'), findsOneWidget);
  });

  testWidgets('Arabic mirrors the desktop sidebar to the right', (
    tester,
  ) async {
    const size = Size(1280, 800);
    await pumpCampusConnect(tester, language: AppLanguage.ar, size: size);
    final nav = tester.getCenter(tab(strings(AppLanguage.ar).navHome));
    expect(nav.dx, greaterThan(size.width / 2));
  });

  testWidgets('Arabic uses one digit style for times and counts', (
    tester,
  ) async {
    await pumpCampusConnect(tester, language: AppLanguage.ar);
    final interface = tester
        .widgetList<Text>(find.byType(Text))
        .map((t) => t.data ?? '')
        .join(' ');
    expect(interface, matches(RegExp(r'\d:\d\d')));
    expect(interface, isNot(matches(RegExp('[٠-٩]'))));
  });

  // Any overflow throws and fails the test.
  for (final (name, size) in [
    ('small phone', const Size(320, 568)),
    ('tablet', const Size(800, 1100)),
    ('desktop', const Size(1440, 900)),
  ]) {
    testWidgets('longest translations fit on a $name', (tester) async {
      for (final language in AppLanguage.values) {
        await pumpCampusConnect(tester, language: language, size: size);
        final l = strings(language);
        for (final label in [l.navAnonymous, l.navMessages, l.navProfile]) {
          await tester.tap(tab(label));
          await tester.pumpAndSettle();
        }
        await tester.tap(find.byTooltip(l.settingsTitle));
        await tester.pumpAndSettle();
      }
    });
  }
}
