import 'package:campus_connect/core/localization/app_language.dart';
import 'package:campus_connect/core/theme/app_theme.dart';
import 'package:campus_connect/features/authentication/presentation/branded_page.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support.dart';

/// Where the three faces are, as parts of the photo's width.
const _faces = [(0.17, 0.31), (0.45, 0.59), (0.78, 0.92)];

int _wholeFaces(Rect photo, double from, double to) => _faces
    .where(
      (f) =>
          photo.left + f.$1 * photo.width >= from - 0.5 &&
          photo.left + f.$2 * photo.width <= to + 0.5,
    )
    .length;

void main() {
  test('the photo covers its box and shows whole faces', () {
    for (final (size, faces) in [
      (const Size(320, 205), 2),
      (const Size(390, 304), 2),
      (const Size(430, 335), 2),
      (const Size(820, 425), 3),
    ]) {
      final photo = WelcomePhoto.place(size);
      expect(photo.left <= 0 && photo.right >= size.width, isTrue);
      expect(photo.top <= 0 && photo.bottom >= size.height, isTrue);
      expect(
        _wholeFaces(photo, 0, size.width),
        greaterThanOrEqualTo(faces),
        reason: '$size',
      );
    }
    for (final size in [
      const Size(1280, 800),
      const Size(1440, 900),
      const Size(1920, 1080),
    ]) {
      final free = size.width - 468;
      final ltr = WelcomePhoto.place(size, free: free);
      final rtl = WelcomePhoto.place(size, free: free, rtl: true);
      for (final photo in [ltr, rtl]) {
        expect(photo.left <= 0 && photo.right >= size.width, isTrue);
      }
      expect(_wholeFaces(ltr, 0, free), greaterThanOrEqualTo(2));
      expect(_wholeFaces(rtl, 468, size.width), greaterThanOrEqualTo(2));
    }
  });

  test('white words are readable where the photo has faded', () {
    for (final theme in [AppTheme.light(), AppTheme.dark()]) {
      final ground = theme
          .extension<CampusColors>()!
          .section(AppSection.anonymous)
          .shade;
      expect(1.05 / (ground.computeLuminance() + 0.05), greaterThan(4.5));
    }
  });

  for (final language in AppLanguage.values) {
    for (final (size, scale) in [
      (const Size(320, 568), 1.0),
      (const Size(320, 568), 2.0),
      (const Size(844, 390), 1.0),
      (const Size(820, 1180), 1.0),
      (const Size(1280, 800), 1.0),
      (const Size(1280, 800), 2.0),
    ]) {
      testWidgets(
        'every form fits: ${language.name}, ${size.width.toInt()}, x$scale',
        (tester) async {
          tester.platformDispatcher.textScaleFactorTestValue = scale;
          addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
          await pumpCampusConnect(
            tester,
            language: language,
            size: size,
            user: null,
          );
          final l = strings(language);
          expect(find.text(l.welcomeHeadline), findsOneWidget);
          expect(find.byType(WelcomePhoto), findsOneWidget);
          Future<void> open(String label) async {
            await tester.ensureVisible(find.text(label));
            await tester.pumpAndSettle();
            await tester.tap(find.text(label));
            await tester.pumpAndSettle();
            expect(tester.takeException(), isNull);
          }

          await open(l.needAccount);
          expect(find.text(l.signUp), findsOneWidget);
          await open(l.haveAccount);
          await open(l.forgotPassword);
          expect(find.text(l.sendResetLink), findsOneWidget);
          await open(l.backToSignIn);
        },
      );
    }
  }

  testWidgets('the photo stays put while the keyboard is open', (tester) async {
    await pumpCampusConnect(tester, user: null);
    final before = tester.getSize(find.byType(WelcomePhoto));
    tester.view.viewInsets = const FakeViewPadding(bottom: 340);
    addTearDown(tester.view.resetViewInsets);
    await tester.pumpAndSettle();
    expect(tester.getSize(find.byType(WelcomePhoto)), before);
    expect(tester.takeException(), isNull);
  });

  testWidgets('first launch shows the welcome before the language', (
    tester,
  ) async {
    await pumpCampusConnect(tester, language: null, user: null);
    final l = strings(AppLanguage.en);
    expect(find.text(l.welcomeHeadline), findsOneWidget);
    expect(find.text(l.chooseLanguage), findsOneWidget);
  });
}
