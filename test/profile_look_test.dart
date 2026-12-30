import 'package:campus_connect/core/localization/app_language.dart';
import 'package:campus_connect/core/theme/app_theme.dart';
import 'package:campus_connect/features/profile/presentation/person_picture.dart';
import 'package:campus_connect/shared/widgets/common.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'support.dart';

double _contrast(Color a, Color b) {
  final (x, y) = (a.computeLuminance(), b.computeLuminance());
  return ((x > y ? x : y) + 0.05) / ((x > y ? y : x) + 0.05);
}

void main() {
  testWidgets('who, friends and requests come from real data', (tester) async {
    final semantics = tester.ensureSemantics();
    await pumpCampusConnect(tester);
    final l = strings(AppLanguage.en);
    await tester.tap(tab(l.navProfile));
    await tester.pumpAndSettle();
    expect(find.text('Dev Student'), findsOneWidget);
    expect(find.text(atUsername('dev_student')), findsOneWidget);
    expect(find.byType(PersonPicture), findsOneWidget);
    // João is a friend, Amina has asked.
    expect(find.text('1'), findsOneWidget);
    expect(find.text('${l.friendsIncoming}: 1'), findsOneWidget);
    // One settings button, apart from the profile itself.
    expect(find.byTooltip(l.settingsTitle), findsOneWidget);
    expect(find.text(l.settingsTitle), findsNothing);
    await expectLater(tester, meetsGuideline(labeledTapTargetGuideline));
    await expectLater(tester, meetsGuideline(androidTapTargetGuideline));
    semantics.dispose();
  });

  test('words on the cards are readable in both themes', () {
    for (final theme in [AppTheme.light(), AppTheme.dark()]) {
      final colors = theme.extension<CampusColors>()!;
      for (final a in [colors.persimmon, colors.violet, colors.lamplight]) {
        expect(_contrast(a.color, a.tint), greaterThanOrEqualTo(4.5));
        expect(
          _contrast(theme.colorScheme.onSurface, a.tint),
          greaterThanOrEqualTo(4.5),
        );
      }
    }
  });

  for (final language in AppLanguage.values) {
    for (final (size, scale) in [
      (const Size(320, 568), 1.0),
      (const Size(320, 568), 2.0),
      (const Size(820, 1180), 1.0),
      (const Size(1280, 800), 1.0),
    ]) {
      testWidgets('fits: ${language.name}, ${size.width.toInt()}, x$scale', (
        tester,
      ) async {
        tester.platformDispatcher.textScaleFactorTestValue = scale;
        addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
        await pumpCampusConnect(tester, language: language, size: size);
        final l = strings(language);
        await tester.tap(tab(l.navProfile));
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
        for (final text in [l.activityTitle, l.friendsTitle, l.editBio]) {
          await tester.scrollUntilVisible(
            find.text(text),
            80,
            scrollable: find.byType(Scrollable).hitTestable().first,
          );
          expect(tester.takeException(), isNull);
        }
      });
    }
  }
}
