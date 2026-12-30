import 'package:campus_connect/core/theme/app_theme.dart';
import 'package:campus_connect/features/anonymous/presentation/alias_colors.dart';
import 'package:campus_connect/features/messaging/domain/chat_theme.dart';
import 'package:campus_connect/features/safety/presentation/safety_menu.dart';
import 'package:campus_connect/features/voting/presentation/vote_bar.dart';
import 'package:campus_connect/core/localization/app_language.dart';
import 'package:campus_connect/shared/widgets/post_surface.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'support.dart';

double contrast(Color a, Color b) {
  final (x, y) = (a.computeLuminance(), b.computeLuminance());
  return ((x > y ? x : y) + 0.05) / ((x > y ? y : x) + 0.05);
}

String hex(Color c) =>
    c.toARGB32().toRadixString(16).substring(2).toUpperCase();

void main() {
  final themes = {'light': AppTheme.light(), 'dark': AppTheme.dark()};

  group('contrast', () {
    for (final MapEntry(key: name, value: theme) in themes.entries) {
      final s = theme.colorScheme;
      final campus = theme.extension<CampusColors>()!;
      final accents = {
        'persimmon': campus.persimmon,
        'violet': campus.violet,
        'blue': campus.blue,
        'jade': campus.jade,
        'lamplight': campus.lamplight,
        'plum': campus.plum,
      };

      void check(String what, Color a, Color b) => test('$name $what', () {
        final ratio = contrast(a, b);
        expect(ratio, greaterThanOrEqualTo(4.5), reason: '$ratio');
      });

      for (final (place, set) in [
        ('home', campus.home),
        ('anonymous', campus.anonymous),
      ]) {
        for (final hue in PostHue.values) {
          final c = set[hue.index];
          // Also the avatar's letter and the chosen arrow, which swap the two.
          check('$place ${hue.name} words', c.foreground, c.background);
          check('$place ${hue.name} button', c.onButton, c.button);
          for (final accent in [campus.persimmon, campus.violet, campus.blue]) {
            check('$place ${hue.name} icon', accent.color, c.button);
          }
        }
      }
      for (final MapEntry(key: label, value: a) in accents.entries) {
        check('$label on its tint', a.color, a.tint);
        check('$label on the page', a.color, s.surface);
        check('$label on a card', a.color, s.surfaceContainerLow);
        check('words on $label tint', s.onSurface, a.tint);
      }
      for (final (label, ground) in [
        ('page', s.surface),
        ('card', s.surfaceContainerLow),
        ('raised', s.surfaceContainerHigh),
        ('highest', s.surfaceContainerHighest),
      ]) {
        check('words on $label', s.onSurface, ground);
        check('quiet words on $label', s.onSurfaceVariant, ground);
        check('links on $label', s.primary, ground);
        check('translate on $label', s.secondary, ground);
        check('errors on $label', s.error, ground);
        check('author label on $label', s.tertiary, ground);
      }
      for (final section in AppSection.values) {
        final c = campus.section(section);
        check('${section.name} title', c.foreground, c.background);
        check('${section.name} title on a circle', c.foreground, c.shade);
        check('${section.name} tab at rest', c.accent.color, c.accent.tint);
      }
      check('bell', campus.bell.color, campus.bell.tint);
      check('number on the bell', Colors.white, campus.badge);
      check('delete button', s.onError, s.error);
      check('main button', s.onPrimary, s.primary);
      check('quiet button', s.onSecondaryContainer, s.secondaryContainer);
      check('avatar', s.onPrimaryContainer, s.primaryContainer);
      for (final look in ChatTheme.values) {
        final c = ChatColors.of(look, theme.brightness);
        check('${look.name} own message', c.onBubble, c.bubble);
        // The time and the ticks are a little see-through.
        check(
          '${look.name} time',
          Color.alphaBlend(c.onBubble.withAlpha(215), c.bubble),
          c.bubble,
        );
        for (final ground in [c.page, c.shade].nonNulls) {
          check('words on ${look.name}', s.onSurface, ground);
          check('quiet words on ${look.name}', s.onSurfaceVariant, ground);
        }
      }
    }
  });

  test('the approved post colours', () {
    List<String> of(List<PostColors> set) => [
      for (final c in set) hex(c.background),
    ];
    const dull = '6E3426 46397F 28497A 1F5848 624E1E 692F51 1F5361 4A5825';
    expect(of(CampusColors.dark.home).join(' '), dull);
    expect(of(CampusColors.dark.anonymous).join(' '), dull);
    expect(
      of(CampusColors.light.anonymous).join(' '),
      'FFCDBD DACFFF C5DCFF BFEBD9 FFE7A8 FFCEE4 BEE5EC E2F2B8',
    );
    expect(
      of(CampusColors.light.home).join(' '),
      'D23C14 6B3DF5 1667E8 07805C FFC93C D0247F 0A7B93 B5E048',
    );
  });

  test('a post keeps its colour, and all eight are used', () {
    // Written out, so that recolouring every existing post cannot go unnoticed.
    expect(
      CampusColors.hueOf('7d5f1c2a-9f0e-4b9b-8f55-0c1d2e3f4a5b'),
      PostHue.yellow,
    );
    expect({
      for (var i = 0; i < 80; i++) CampusColors.hueOf('post-$i'),
    }, PostHue.values.toSet());
  });

  test('titles use the title font, and words do not', () {
    for (final theme in themes.values) {
      final text = theme.textTheme;
      for (final style in [text.titleLarge, text.headlineMedium]) {
        expect(style?.fontFamily, AppTheme.titleFont);
        expect(style?.fontFamilyFallback, contains('Noto Sans Arabic'));
        expect(style?.fontFamilyFallback, contains('Noto Sans SC'));
      }
      expect(text.bodyLarge?.fontFamily, isNot(AppTheme.titleFont));
      expect(text.titleSmall?.fontFamily, isNot(AppTheme.titleFont));
    }
  });

  testWidgets('the flag goes straight to the reasons', (tester) async {
    final l = strings(AppLanguage.en);
    await pumpCampusConnect(tester);
    await tester.tap(find.byType(ReportFlag).first);
    await tester.pumpAndSettle();
    expect(find.text(l.reportTitle), findsOneWidget);
    await tester.tap(find.text(l.reasonSpam));
    await tester.pumpAndSettle();
    expect(find.text(l.reportSent), findsOneWidget);
  });

  testWidgets('blocking moved to the sheet behind the name', (tester) async {
    final l = strings(AppLanguage.en);
    await pumpCampusConnect(tester);
    final posts = find.text('Lin (fixture)');
    expect(posts, findsWidgets);
    await tester.tap(posts.first);
    await tester.pumpAndSettle();
    await tester.tap(find.text(l.block('Lin (fixture)')));
    await tester.pumpAndSettle();
    expect(find.text(l.blocked('Lin (fixture)')), findsOneWidget);
    expect(posts, findsNothing);
  });

  for (final language in [AppLanguage.en, AppLanguage.ar]) {
    testWidgets('votes sit after the words in ${language.name}', (
      tester,
    ) async {
      await pumpCampusConnect(tester, language: language);
      final card = tester.getRect(find.byType(PostSurface).first);
      final votes = tester.getRect(find.byType(VoteBar).first);
      final rtl = language == AppLanguage.ar;
      expect(votes.center.dx > card.center.dx, !rtl);
    });
  }

  testWidgets('cards fit with large text in every language', (tester) async {
    tester.platformDispatcher.textScaleFactorTestValue = 1.6;
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    for (final language in AppLanguage.values) {
      await pumpCampusConnect(
        tester,
        language: language,
        size: const Size(320, 568),
      );
      expect(find.byType(PostSurface), findsWidgets, reason: language.name);
      await tester.tap(find.byIcon(Icons.theater_comedy_outlined).last);
      await tester.pumpAndSettle();
      // Below the notice, which is long at this size.
      await tester.dragUntilVisible(
        find.byType(PostSurface),
        find.byType(ListView).last,
        const Offset(0, -120),
      );
      await tester.pumpAndSettle();
      expect(find.byType(PostSurface), findsWidgets, reason: language.name);
    }
  });

  testWidgets('alias colours inside a discussion are untouched', (
    tester,
  ) async {
    final l = strings(AppLanguage.en);
    final store = await pumpCampusConnect(tester);
    final thread = (await store.asBackend().anonymous.fetchThreads()).single;
    await tester.tap(tab(l.navAnonymous));
    await tester.pumpAndSettle();
    await tester.tap(postButton(l.commentCount(1)));
    await tester.pumpAndSettle();
    expect(
      tester.widget<Text>(find.text('USX1').first).style?.color,
      AliasColors.from(thread.id, 1, Brightness.dark).name,
    );
  });
}
