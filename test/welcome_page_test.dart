import 'package:campus_connect/core/localization/app_language.dart';
import 'package:campus_connect/core/theme/app_theme.dart';
import 'package:campus_connect/features/authentication/presentation/branded_page.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support.dart';

int _wholeFaces(WelcomeSlide slide, Rect photo, double from, double to) => slide
    .faces
    .where(
      (f) =>
          photo.left + f.$1 * photo.width >= from - 0.5 &&
          photo.left + f.$2 * photo.width <= to + 0.5,
    )
    .length;

void main() {
  setUp(WelcomePhotoState.restart);

  for (final slide in WelcomeSlide.all) {
    test('${slide.name} covers its box and shows whole faces', () {
      for (final size in const [
        Size(320, 205),
        Size(390, 304),
        Size(430, 335),
        Size(820, 425),
      ]) {
        final photo = slide.place(size);
        expect(photo.left <= 0.01 && photo.right >= size.width - 0.01, isTrue);
        expect(photo.top <= 0 && photo.bottom >= size.height, isTrue);
        final all = size.width > 800;
        expect(
          _wholeFaces(slide, photo, 0, size.width),
          greaterThanOrEqualTo(all ? slide.faces.length : 2),
          reason: '$size',
        );
      }
      for (final size in const [
        Size(1280, 800),
        Size(1440, 900),
        Size(1920, 1080),
      ]) {
        final free = size.width - 468;
        final ltr = slide.place(size, free: free);
        final rtl = slide.place(size, free: free, rtl: true);
        // Everything up to where the photo has faded.
        expect(ltr.left <= 0.01 && ltr.right >= free - 0.01, isTrue);
        expect(rtl.left <= 468.01 && rtl.right >= size.width - 0.01, isTrue);
        expect(_wholeFaces(slide, ltr, 0, free), greaterThanOrEqualTo(2));
        expect(
          _wholeFaces(slide, rtl, 468, size.width),
          greaterThanOrEqualTo(2),
        );
      }
    });
  }

  group('slideshow', () {
    WelcomeSlide shown(WidgetTester tester) =>
        tester.state<WelcomePhotoState>(find.byType(WelcomePhoto)).slide;

    /// Pictures only load outside the test's own clock.
    Future<void> load(WidgetTester tester) async {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 300)),
      );
      await tester.pumpAndSettle();
    }

    /// Waits for another photo than [before], however slow the computer is.
    Future<void> change(WidgetTester tester, WelcomeSlide before) async {
      for (var i = 0; i < 50 && shown(tester) == before; i++) {
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 100)),
        );
        await tester.pump();
      }
      await tester.pumpAndSettle();
    }

    testWidgets('a new photo by itself, and with "I’m new here"', (
      tester,
    ) async {
      await pumpCampusConnect(tester, user: null);
      final first = shown(tester);
      await tester.pump(WelcomePhoto.every);
      await change(tester, first);
      final second = shown(tester);
      expect(second, isNot(first));
      final l = strings(AppLanguage.en);
      await tester.ensureVisible(find.text(l.needAccount));
      await tester.tap(find.text(l.needAccount));
      await tester.pump();
      await change(tester, second);
      expect([first, second], isNot(contains(shown(tester))));
    });

    testWidgets('nothing moves while someone types', (tester) async {
      await pumpCampusConnect(tester, user: null);
      final before = shown(tester);
      await tester.ensureVisible(find.byType(TextFormField).first);
      await tester.tap(find.byType(TextFormField).first);
      await tester.pump(WelcomePhoto.every);
      await tester.pump(WelcomePhoto.every);
      await load(tester);
      expect(shown(tester), before);
    });

    testWidgets('nothing moves for those who asked for less movement', (
      tester,
    ) async {
      tester.platformDispatcher.accessibilityFeaturesTestValue =
          const FakeAccessibilityFeatures(disableAnimations: true);
      addTearDown(
        tester.platformDispatcher.clearAccessibilityFeaturesTestValue,
      );
      await pumpCampusConnect(tester, user: null);
      final before = shown(tester);
      await tester.pump(WelcomePhoto.every);
      await load(tester);
      expect(shown(tester), before);
    });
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
