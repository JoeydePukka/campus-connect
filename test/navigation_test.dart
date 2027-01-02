import 'package:campus_connect/core/localization/app_language.dart';
import 'package:campus_connect/core/theme/app_theme.dart';
import 'package:campus_connect/features/home/presentation/section_tab.dart';
import 'package:campus_connect/shared/widgets/app_header.dart';
import 'package:campus_connect/shared/widgets/composer.dart';
import 'package:campus_connect/shared/widgets/post_surface.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'support.dart';

void main() {
  final l = strings(AppLanguage.en);

  testWidgets('each section has its own colour in the header', (tester) async {
    await pumpCampusConnect(tester);
    for (final (label, section) in [
      (l.navHome, AppSection.home),
      (l.navAnonymous, AppSection.anonymous),
      (l.navGroups, AppSection.groups),
      (l.navMessages, AppSection.messages),
      (l.navProfile, AppSection.profile),
    ]) {
      await tester.tap(tab(label));
      await tester.pumpAndSettle();
      expect(
        tester.widget<AppHeader>(find.byType(AppHeader).last).section,
        section,
      );
    }
  });

  testWidgets('the bar names the chosen tab, and all are read aloud', (
    tester,
  ) async {
    final semantics = tester.ensureSemantics();
    await pumpCampusConnect(tester);
    expect(find.text(l.navHome), findsOneWidget);
    expect(find.text(l.navProfile), findsNothing);
    for (final label in [
      l.navHome,
      l.navAnonymous,
      l.navGroups,
      l.navMessages,
      l.navProfile,
    ]) {
      expect(
        tester.getSemantics(
          find.descendant(of: tab(label), matching: find.byType(InkWell)),
        ),
        isSemantics(
          label: label,
          isButton: true,
          hasTapAction: true,
          isSelected: label == l.navHome,
        ),
      );
    }
    semantics.dispose();
  });

  testWidgets('the header does not draw over the page', (tester) async {
    await pumpCampusConnect(tester);
    final decoration = find.descendant(
      of: find.byType(AppHeader),
      matching: find.byWidgetPredicate(
        (w) => w is ClipPath && w.child is CustomPaint,
      ),
    );
    expect(decoration, findsOneWidget);
    expect(
      tester.getRect(decoration).bottom,
      lessThanOrEqualTo(tester.getRect(find.byType(AppHeader)).bottom),
    );
  });

  testWidgets('pages scroll clear of the floating bar', (tester) async {
    await pumpCampusConnect(tester, size: const Size(360, 640));
    await tester.fling(
      find.byType(PostSurface).first,
      const Offset(0, -6000),
      8000,
    );
    await tester.pumpAndSettle();
    final bar = tester.getTopLeft(tab(l.navHome)).dy;
    expect(
      tester.getBottomLeft(find.byType(PostSurface).last).dy,
      lessThan(bar),
    );
  });

  testWidgets('the comment box stands above the floating bar', (tester) async {
    await pumpCampusConnect(tester);
    await tester.tap(postButton(l.commentCount(2)));
    await tester.pumpAndSettle();
    expect(
      tester.getBottomLeft(find.byType(Composer).last).dy,
      lessThan(tester.getTopLeft(tab(l.navHome)).dy),
    );
  });

  testWidgets('tabs fit with large text on a small phone in every language', (
    tester,
  ) async {
    tester.platformDispatcher.textScaleFactorTestValue = 1.6;
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    for (final language in AppLanguage.values) {
      await pumpCampusConnect(
        tester,
        language: language,
        size: const Size(320, 640),
      );
      final words = strings(language);
      for (final label in [
        words.navAnonymous,
        words.navMessages,
        words.navProfile,
      ]) {
        await tester.tap(tab(label));
        await tester.pumpAndSettle();
        for (final e in find.byType(SectionTab).evaluate()) {
          final box = tester.getRect(find.byWidget(e.widget));
          expect(box.shortestSide, greaterThanOrEqualTo(48));
          expect(box.left, greaterThanOrEqualTo(0));
          expect(box.right, lessThanOrEqualTo(320));
        }
      }
    }
  });

  testWidgets('everything on a post is at least 44 to tap', (tester) async {
    await pumpCampusConnect(tester);
    final post = find.byType(PostSurface).first;
    for (final type in [IconButton, PostButton]) {
      final buttons = find.descendant(of: post, matching: find.byType(type));
      expect(buttons, findsWidgets);
      for (final e in buttons.evaluate()) {
        final size = tester.getSize(find.byWidget(e.widget));
        expect(size.shortestSide, greaterThanOrEqualTo(44), reason: '$type');
      }
    }
  });
}
