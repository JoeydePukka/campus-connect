import 'package:campus_connect/backend/fixtures/fixture_backend.dart';
import 'package:campus_connect/core/localization/app_language.dart';
import 'package:campus_connect/features/groups/domain/groups_repository.dart';
import 'package:campus_connect/shared/widgets/write_sheet.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import 'support.dart';

/// Every page on every kind of screen, also with the keyboard open. Anything
/// that does not fit throws and fails the test.
void main() {
  for (final (name, size, keyboard) in [
    ('folded phone', const Size(280, 653), 260.0),
    ('iPhone SE, first', const Size(320, 568), 253.0),
    ('small Android', const Size(360, 640), 260.0),
    ('iPhone SE', const Size(375, 667), 260.0),
    ('iPhone', const Size(393, 760), 390.0),
    ('large iPhone', const Size(440, 860), 400.0),
    ('iPhone SE sideways', const Size(667, 375), 200.0),
    ('iPhone sideways', const Size(852, 393), 220.0),
    ('Android sideways', const Size(915, 412), 230.0),
    ('small tablet', const Size(600, 960), 300.0),
    ('tablet', const Size(768, 1024), 320.0),
    ('tablet sideways', const Size(1180, 820), 400.0),
    ('desktop', const Size(1440, 900), 0.0),
  ]) {
    for (final (language, scale) in [
      (AppLanguage.en, 1.0),
      (AppLanguage.ar, 1.0),
      (AppLanguage.fr, 1.3),
    ]) {
      testWidgets('$name, ${language.tag}, text x$scale', (tester) async {
        tester.platformDispatcher.textScaleFactorTestValue = scale;
        addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
        final problems = <String>[];
        // The notch, and the line at the bottom that the keyboard covers.
        final notch = name.startsWith('iPhone SE') || !name.contains('iPhone')
            ? 0.0
            : 59.0;
        final sideways = size.width > size.height;
        void room({required bool typing}) {
          tester.view.padding = FakeViewPadding(
            top: sideways ? 0 : notch,
            left: sideways ? notch : 0,
            right: sideways ? notch : 0,
            bottom: typing || notch == 0 ? 0 : 34,
          );
          tester.view.viewInsets = FakeViewPadding(
            bottom: typing ? keyboard : 0,
          );
        }

        void check(String page) {
          final error = tester.takeException();
          if (error != null) {
            problems.add('$page: ${'$error'.split('\n').first}');
          }
        }

        /// Whether the field in use can be seen above the keyboard.
        Future<void> type(String page, Finder field) async {
          await tester.tap(field, warnIfMissed: false);
          room(typing: true);
          await tester.pumpAndSettle();
          await tester.enterText(field, 'Hello');
          await tester.pumpAndSettle();
          check('$page, typing');
          final text = tester.getRect(
            find.descendant(of: field, matching: find.byType(EditableText)),
          );
          if (text.top < 0 || text.bottom > size.height - keyboard) {
            problems.add(
              '$page: the field is at ${text.top} to ${text.bottom}',
            );
          } else if (find
              .descendant(of: field, matching: find.byType(EditableText))
              .hitTestable()
              .evaluate()
              .isEmpty) {
            problems.add('$page: the field is covered');
          }
          FocusManager.instance.primaryFocus?.unfocus();
          room(typing: false);
          await tester.pumpAndSettle();
        }

        final store = FixtureBackend(
          latency: Duration.zero,
          signedInAs: FixtureBackend.me,
        );
        final backend = store.asBackend();
        final post = (await backend.feed.fetchPosts()).first.id;
        final thread = (await backend.anonymous.fetchThreads()).first.id;
        final group = (await store.groups.mine()).first.id;
        // The warning before the first anonymous message is tested below.
        await store.groups.send(group, GroupSpace.anonymous, 'Hello');
        final groupPost = (await backend.groups.posts(
          group,
          GroupSpace.anonymous,
        )).first.id;
        await pumpCampusConnect(
          tester,
          backend: store,
          language: language,
          size: size,
          developmentBanner: false,
        );
        room(typing: false);
        await tester.pumpAndSettle();
        for (final page in [
          '/home',
          '/home/notifications',
          '/home/post/$post',
          '/anonymous',
          '/anonymous/$thread',
          '/messages/groups',
          '/messages/group/$group',
          '/messages/group/$group?side=anonymous',
          '/messages/group/$group/info',
          '/messages/group/$group/members',
          '/messages/group/$group/topics',
          '/messages/group/$group/topics/$groupPost',
          '/messages',
          '/messages/dev-chat-1',
          '/profile',
          '/profile/friends',
          '/profile/activity',
          '/profile/settings',
        ]) {
          GoRouter.of(tester.element(find.byType(Scaffold).last)).go(page);
          await tester.pumpAndSettle();
          check(page);
          final fields = find.byType(TextField).hitTestable().evaluate();
          if (fields.isNotEmpty) {
            // The same field, wherever the keyboard moves it.
            final field = fields.first;
            await type(page, find.byElementPredicate((e) => e == field));
          }
          if (page == '/anonymous' ||
              page == '/home' ||
              page == '/messages/group/$group/topics') {
            await tester.tap(find.byType(WriteButton));
            await tester.pumpAndSettle();
            await type('writing on $page', find.byType(TextField).last);
            Navigator.of(tester.element(find.byType(TextField).last)).pop();
            await tester.pumpAndSettle();
          }
        }

        await pumpCampusConnect(
          tester,
          user: null,
          language: language,
          size: size,
          developmentBanner: false,
        );
        room(typing: false);
        await tester.pumpAndSettle();
        for (final page in ['/welcome', '/sign-in']) {
          GoRouter.of(tester.element(find.byType(Scaffold).last)).go(page);
          await tester.pumpAndSettle();
          check(page);
          final count = find.byType(TextField).evaluate().length;
          for (var i = 0; i < count; i++) {
            await tester.ensureVisible(find.byType(TextField).at(i));
            await tester.pumpAndSettle();
            await type('$page, field ${i + 1}', find.byType(TextField).at(i));
          }
        }
        expect(problems, isEmpty);
      }, variant: TargetPlatformVariant.only(TargetPlatform.iOS));
    }
  }
}
