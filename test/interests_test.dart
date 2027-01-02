import 'dart:io';

import 'package:campus_connect/backend/fixtures/fixture_backend.dart';
import 'package:campus_connect/core/errors/app_failure.dart';
import 'package:campus_connect/core/localization/app_language.dart';
import 'package:campus_connect/core/theme/app_theme.dart';
import 'package:campus_connect/features/profile/domain/interest.dart';
import 'package:campus_connect/features/profile/presentation/interests.dart';
import 'package:campus_connect/l10n/generated/app_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'support.dart';

double _contrast(Color a, Color b) {
  final (x, y) = (a.computeLuminance(), b.computeLuminance());
  return ((x > y ? x : y) + 0.05) / ((x > y ? y : x) + 0.05);
}

void main() {
  final l = strings(AppLanguage.en);
  late FixtureBackend store;
  setUp(
    () => store = FixtureBackend(
      latency: Duration.zero,
      signedInAs: FixtureBackend.me,
    ),
  );

  Future<void> show(WidgetTester tester, Finder target) async {
    await tester.scrollUntilVisible(
      target,
      80,
      scrollable: find.byType(Scrollable).hitTestable().first,
    );
    await tester.pumpAndSettle();
  }

  Future<void> profile(
    WidgetTester tester, {
    AppLanguage language = AppLanguage.en,
    Size size = const Size(390, 844),
  }) async {
    await pumpCampusConnect(
      tester,
      backend: store,
      language: language,
      size: size,
    );
    await tester.tap(tab(strings(language).navProfile));
    await tester.pumpAndSettle();
    await show(
      tester,
      find.widgetWithText(OutlinedButton, strings(language).editInterests),
    );
  }

  Future<void> edit(WidgetTester tester, AppLocalizations l) async {
    await tester.tap(find.widgetWithText(OutlinedButton, l.editInterests));
    await tester.pumpAndSettle();
  }

  Finder choice(String label) => find.widgetWithText(FilterChip, label);
  Future<void> pick(WidgetTester tester, String label) async {
    await tester.ensureVisible(choice(label));
    await tester.pumpAndSettle();
    await tester.tap(choice(label));
    await tester.pump();
  }

  bool enabled(WidgetTester tester, String label) =>
      tester.widget<FilterChip>(choice(label)).onSelected != null;

  testWidgets('empty at first; chosen, saved, changed and cleared', (
    tester,
  ) async {
    await profile(tester);
    expect(find.text(l.interestsEmpty), findsOneWidget);
    await edit(tester, l);
    await pick(tester, l.interestCoffee);
    await pick(tester, l.interestFootball);
    expect(find.text(l.interestsChosen(2, 6)), findsOneWidget);
    await tester.tap(find.text(l.save));
    await tester.pumpAndSettle();
    expect(store.interests, [Interest.coffee, Interest.football]);
    expect(find.text(l.interestsEmpty), findsNothing);
    expect(
      find.descendant(
        of: find.byType(InterestChips),
        matching: find.text(l.interestCoffee),
      ),
      findsOneWidget,
    );

    await edit(tester, l);
    await pick(tester, l.interestCoffee);
    await tester.tap(find.text(l.cancel));
    await tester.pumpAndSettle();
    expect(store.interests, hasLength(2));

    await edit(tester, l);
    await pick(tester, l.interestCoffee);
    await pick(tester, l.interestFootball);
    await tester.tap(find.text(l.save));
    await tester.pumpAndSettle();
    expect(store.interests, isEmpty);
    expect(find.text(l.interestsEmpty), findsOneWidget);
  });

  testWidgets('six at most, and one can be swapped', (tester) async {
    store.interests = Interest.values.take(5).toList();
    await profile(tester);
    await edit(tester, l);
    expect(enabled(tester, l.interestCoffee), isTrue);
    await pick(tester, l.interestCoffee);
    expect(enabled(tester, l.interestAnime), isFalse);
    expect(enabled(tester, l.interestCoffee), isTrue);
    await pick(tester, l.interestCoffee);
    expect(enabled(tester, l.interestAnime), isTrue);
  });

  testWidgets('a failure is said, and nothing changes', (tester) async {
    await profile(tester);
    store.profileFailure = const AppFailure(FailureCode.network);
    await edit(tester, l);
    await pick(tester, l.interestArt);
    await tester.tap(find.text(l.save));
    await tester.pumpAndSettle();
    expect(find.byType(SnackBar), findsOneWidget);
    expect(store.interests, isEmpty);
  });

  testWidgets('a close friend sees them', (tester) async {
    await pumpCampusConnect(tester, backend: store);
    await tester.tap(tab(l.navProfile));
    await tester.pumpAndSettle();
    await tester.tap(find.text(l.friendsTitle));
    await tester.pumpAndSettle();
    await tester.tap(find.text('João (fixture)').first);
    await tester.pumpAndSettle();
    expect(find.byType(InterestChips), findsOneWidget);
    expect(find.text(l.interestPhotography), findsOneWidget);
  });

  test('nothing about anonymity uses them', () {
    for (final folder in ['anonymous', 'alias_chats']) {
      final files = Directory('lib/features/$folder')
          .listSync(recursive: true)
          .whereType<File>();
      expect(files, isNotEmpty);
      for (final file in files) {
        expect(
          file.readAsStringSync().toLowerCase(),
          isNot(contains('interest')),
          reason: file.path,
        );
      }
    }
  });

  test('unknown keys are left out; every colour can be read', () {
    expect(Interest.fromKeys(['coffee', 'later', null]), [Interest.coffee]);
    for (final theme in [AppTheme.light(), AppTheme.dark()]) {
      final colors = theme.extension<CampusColors>()!;
      for (final interest in Interest.values) {
        final accent = interest.accent(colors);
        expect(_contrast(accent.color, accent.tint), greaterThan(4.5));
      }
    }
  });

  for (final language in AppLanguage.values) {
    test('every interest has its own word: ${language.name}', () {
      final l = strings(language);
      expect({for (final i in Interest.values) i.label(l)}, hasLength(24));
    });
    testWidgets('fits in large text: ${language.name}', (tester) async {
      tester.platformDispatcher.textScaleFactorTestValue = 2;
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      store.interests = Interest.values.skip(12).take(6).toList();
      await profile(tester, language: language, size: const Size(320, 568));
      expect(tester.takeException(), isNull);
      await edit(tester, strings(language));
      expect(tester.takeException(), isNull);
      await pick(tester, Interest.photography.label(strings(language)));
      expect(tester.takeException(), isNull);
    });
  }
}
