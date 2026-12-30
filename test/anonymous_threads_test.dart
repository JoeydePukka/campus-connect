import 'package:campus_connect/backend/fixtures/fixture_backend.dart';
import 'package:campus_connect/core/localization/app_language.dart';
import 'package:campus_connect/core/theme/app_theme.dart';
import 'package:campus_connect/features/anonymous/domain/anonymous_repository.dart';
import 'package:campus_connect/features/anonymous/presentation/alias_colors.dart';
import 'package:campus_connect/features/anonymous/presentation/thread_view.dart';
import 'package:campus_connect/shared/widgets/discussion.dart';
import 'package:campus_connect/features/notifications/domain/notifications_repository.dart';
import 'package:campus_connect/shared/models/content.dart';
import 'package:campus_connect/shared/widgets/chat_view.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import 'support.dart';

final l = strings(AppLanguage.en);

FixtureBackend _store() =>
    FixtureBackend(latency: Duration.zero, signedInAs: FixtureBackend.me);

Future<void> openThread(
  WidgetTester tester,
  FixtureBackend store, {
  AppLanguage language = AppLanguage.en,
  Size size = const Size(390, 844),
}) async {
  await pumpCampusConnect(
    tester,
    backend: store,
    language: language,
    size: size,
  );
  final words = strings(language);
  await tester.tap(tab(words.navAnonymous));
  await tester.pumpAndSettle();
  final open = find.byIcon(Icons.chat_bubble_outline);
  await tester.ensureVisible(open.last);
  await tester.pumpAndSettle();
  await tester.tap(open.last);
  await tester.pumpAndSettle();
  expect(find.byType(ThreadView), findsOneWidget);
}

Future<void> settleLive(WidgetTester tester) =>
    tester.pumpAndSettle(const Duration(seconds: 1));

final _field = find.descendant(
  of: find.byType(ThreadView),
  matching: find.byType(TextField),
);

Future<void> write(WidgetTester tester, String text) async {
  await tester.enterText(_field, text);
  await tester.pump();
}

Future<void> send(WidgetTester tester) async {
  await tester.tap(find.byTooltip(l.send));
  await tester.pumpAndSettle();
}

ScrollPosition position(WidgetTester tester) => tester
    .state<ScrollableState>(
      find
          .descendant(
            of: find.byType(ThreadView),
            matching: find.byType(Scrollable),
          )
          .first,
    )
    .position;

double contrast(Color a, Color b) {
  final (x, y) = (a.computeLuminance(), b.computeLuminance());
  return ((x > y ? x : y) + 0.05) / ((x > y ? y : x) + 0.05);
}

void main() {
  group('colours', () {
    const thread = '7d5f1c2a-9f0e-4b9b-8f55-0c1d2e3f4a5b';

    test('are fixed by the discussion and the alias', () {
      // Written out, so that a change that would recolour every existing
      // discussion does not go unnoticed.
      expect(
        [
          for (final alias in [0, 1, 2])
            AliasColors.from(
              thread,
              alias,
              Brightness.dark,
            ).name.toARGB32().toRadixString(16),
        ],
        ['ff47eb63', 'ffc5a3f5', 'ffebc247'],
      );
      final starts = {
        for (var i = 0; i < 40; i++)
          AliasColors.from('thread-$i', 0, Brightness.dark).name,
      };
      expect(starts.length, greaterThan(6), reason: 'no signal across threads');
    });

    for (final brightness in Brightness.values) {
      test('differ and are readable on every bubble, ${brightness.name}', () {
        final all = [
          for (var alias = 0; alias < 24; alias++)
            AliasColors.from(thread, alias, brightness),
        ];
        expect({for (final c in all) c.name}, hasLength(24));
        expect({for (final c in all) c.bubble}, hasLength(24));
        final dark = brightness == Brightness.dark;
        final scheme = (dark ? AppTheme.dark() : AppTheme.light()).colorScheme;
        final ink = scheme.onSurface;
        final lists = [
          for (final c in all) ...[
            c.bubble,
            // A quote inside the bubble.
            Color.alphaBlend(ink.withAlpha(18), c.bubble),
          ],
          scheme.surfaceContainerLow,
          scheme.surfaceContainerHighest,
        ];
        for (final background in lists) {
          expect(contrast(ink, background), greaterThan(7));
          for (final c in all) {
            expect(contrast(c.name, background), greaterThanOrEqualTo(4.5));
          }
        }
      });
    }

    testWidgets('an alias keeps its colour for late comments', (tester) async {
      final store = _store();
      await openThread(tester, store);
      Color? colorOf(Finder f) => tester.widget<Text>(f).style?.color;
      final before = colorOf(find.text('USX1').first);
      store.receiveAnonymousComment('Hours later');
      await settleLive(tester);
      expect(find.text('USX1'), findsNWidgets(2));
      expect(colorOf(find.text('USX1').last), before);
      expect(colorOf(find.text('USX0').first), isNot(before));
    });
  });

  group('order', () {
    DiscussionEntry at(String id, int minute, [String text = 'x']) =>
        DiscussionEntry(
          id: id,
          number: 1,
          name: 'USX1',
          mine: false,
          content: UserContent(
            ref: ContentRef(ContentType.anonymousComment, id),
            text: text,
          ),
          createdAt: DateTime(2026, 12, 30, 8, minute),
        );

    test('is by time, then id, without duplicates', () {
      final wanted = ['a', 'c', 'd', 'b'];
      final comments = [at('a', 1), at('d', 2), at('c', 2), at('b', 3)];
      for (final arrival in [
        comments,
        comments.reversed,
        [comments[2], ...comments, comments[0]],
      ]) {
        expect(arrangeEntries(arrival).map((c) => c.id), wanted);
      }
      expect(
        arrangeEntries([at('a', 1), at('a', 1, 'new')]).single.content.text,
        'new',
      );
    });

    testWidgets('a reply stays at its time and quotes its parent', (
      tester,
    ) async {
      final store = _store();
      final now = DateTime.now();
      final first = store.receiveAnonymousComment(
        'First words',
        sentAt: now.subtract(const Duration(minutes: 9)),
      );
      store
        ..receiveAnonymousComment(
          'Something else',
          sentAt: now.subtract(const Duration(minutes: 8)),
        )
        ..receiveAnonymousComment('An answer', alias: 2, parentId: first);
      await openThread(tester, store);
      double y(String text) => tester.getTopLeft(find.text(text).last).dy;
      expect(y('Something else'), lessThan(y('An answer')));
      final quote = find.byType(QuotedMessage);
      expect(quote, findsOneWidget);
      expect(
        find.descendant(of: quote, matching: find.text('USX1')),
        findsOneWidget,
      );
      expect(
        find.descendant(of: quote, matching: find.text('First words')),
        findsOneWidget,
      );
    });

    testWidgets('a deleted parent leaves the reply readable', (tester) async {
      final store = _store();
      final anonymous = store.asBackend().anonymous;
      final thread = (await anonymous.fetchThreads()).last.id;
      await anonymous.addComment(thread, 'Regretted');
      final mine = (await anonymous.fetchComments(thread)).last;
      store.receiveAnonymousComment('Still here', parentId: mine.id);
      await store.delete(mine.content.ref);
      await openThread(tester, store);
      expect(find.text('Still here'), findsOneWidget);
      expect(find.textContaining('Regretted'), findsNothing);
      // The placeholder and the quote.
      expect(find.text(l.deletedComment), findsNWidgets(2));
    });
  });

  group('scrolling', () {
    FixtureBackend long() {
      final store = _store();
      final start = DateTime.now().subtract(const Duration(minutes: 40));
      for (var i = 0; i < 30; i++) {
        store.receiveAnonymousComment(
          'Comment $i',
          alias: 1 + i % 3,
          sentAt: start.add(Duration(minutes: i)),
        );
      }
      return store;
    }

    testWidgets('new comments do not move someone reading older ones', (
      tester,
    ) async {
      final store = long();
      await openThread(tester, store);
      position(tester).jumpTo(900);
      await tester.pumpAndSettle();
      final reading = find.text('Comment 9');
      final before = tester.getTopLeft(reading).dy;

      store.receiveAnonymousComment('Below');
      await settleLive(tester);
      expect(tester.getTopLeft(reading).dy, before);

      // Delayed on its way, so it belongs above what is being read.
      store.receiveAnonymousComment(
        'Late',
        sentAt: DateTime.now().subtract(
          const Duration(minutes: 39, seconds: 30),
        ),
      );
      await settleLive(tester);
      expect(find.text('Late'), findsOneWidget);
      expect(
        tester.getTopLeft(reading).dy,
        moreOrLessEquals(before, epsilon: 1),
      );
    });

    testWidgets('at the end, new comments are followed', (tester) async {
      final store = long();
      await openThread(tester, store);
      await tester.tap(find.byTooltip(l.newestMessages));
      await tester.pumpAndSettle();
      expect(position(tester).extentAfter, lessThan(1));
      expect(find.byTooltip(l.newestMessages), findsNothing);
      store.receiveAnonymousComment('Newest');
      await settleLive(tester);
      expect(position(tester).extentAfter, lessThan(1));
      expect(find.text('Newest').hitTestable(), findsOneWidget);
    });

    testWidgets('tapping a quote shows and marks the original', (tester) async {
      final store = long();
      final thread = (await store.asBackend().anonymous.fetchThreads()).last.id;
      final comments = await store.asBackend().anonymous.fetchComments(thread);
      final target = comments.firstWhere((c) => c.content.text == 'Comment 2');
      store.receiveAnonymousComment('Far below', parentId: target.id);
      await openThread(tester, store);
      await tester.tap(find.byTooltip(l.newestMessages));
      await tester.pumpAndSettle();
      expect(find.text('Comment 2').first.hitTestable(), findsNothing);
      await tester.tap(find.byType(QuotedMessage));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));
      expect(find.text('Comment 2').first.hitTestable(), findsOneWidget);
      bool marked() => tester
          .widgetList<Material>(find.byType(Material))
          .any(
            (m) =>
                m.shape is RoundedRectangleBorder &&
                (m.shape! as RoundedRectangleBorder).side.width == 2,
          );
      expect(marked(), isTrue);
      await tester.pump(const Duration(seconds: 3));
      await tester.pumpAndSettle();
      expect(marked(), isFalse);
    });
  });

  group('actions', () {
    Future<void> hold(WidgetTester tester, String text) async {
      await tester.longPress(find.text(text));
      await tester.pumpAndSettle();
    }

    testWidgets(
      'holding offers Reply, Translate, Copy and Report',
      (tester) async {
        final store = _store()..receiveAnonymousComment('你好，今天去图书馆吗？');
        await openThread(tester, store);
        // Only on the opening text, not on every comment.
        expect(
          postButton(l.translateTo(AppLanguage.en.nameIn(l))),
          findsOneWidget,
        );
        await hold(tester, '你好，今天去图书馆吗？');
        for (final label in [
          l.reply,
          l.translateTo(AppLanguage.en.nameIn(l)),
          l.copyText,
          l.report,
        ]) {
          expect(find.widgetWithText(ListTile, label), findsOneWidget);
        }
        expect(find.text(l.edit), findsNothing);
        await tester.tap(find.widgetWithText(ListTile, l.reply));
        await tester.pumpAndSettle();
        expect(find.text(l.replyingTo('USX1')), findsOneWidget);
      },
      variant: const TargetPlatformVariant({
        TargetPlatform.android,
        TargetPlatform.iOS,
      }),
    );

    testWidgets('with a mouse the button opens the same menu', (tester) async {
      final store = _store()..receiveAnonymousComment('Selectable words');
      await openThread(tester, store, size: const Size(1200, 900));
      expect(
        find.widgetWithText(SelectableText, 'Selectable words'),
        findsOneWidget,
      );
      await tester.tap(find.byTooltip(l.more).last);
      await tester.pumpAndSettle();
      expect(find.text(l.copyText), findsOneWidget);
      expect(find.text(l.report), findsOneWidget);
      expect(find.byType(BottomSheet), findsNothing);
    }, variant: TargetPlatformVariant.only(TargetPlatform.windows));

    testWidgets('own comments can be edited and deleted', (tester) async {
      final store = _store();
      await openThread(tester, store);
      await write(tester, 'My words');
      await send(tester);
      await hold(tester, 'My words');
      expect(find.text(l.edit), findsOneWidget);
      expect(find.text(l.report), findsNothing);
      await tester.tap(find.text(l.delete));
      await tester.pumpAndSettle();
      await tester.tap(find.text(l.delete).last);
      await tester.pumpAndSettle();
      expect(find.text('My words'), findsNothing);
    }, variant: TargetPlatformVariant.only(TargetPlatform.android));
  });

  group('mentions', () {
    test('are whole words, also next to Chinese and Arabic', () {
      expect(mentionsIn('@USX0 @usx2, @USX2'), {0, 2});
      expect(mentionsIn('你好@USX1你好'), {1});
      expect(mentionsIn('شكرا @USX3!'), {3});
      expect(mentionsIn('a@USX1 @USX1a @USX01 USX1 @ USX1'), isEmpty);
    });

    testWidgets('are suggested, inserted and sent', (tester) async {
      final store = _store()..receiveAnonymousComment('Hi', alias: 2);
      await openThread(tester, store);
      await write(tester, 'mail me a@');
      expect(find.byIcon(Icons.alternate_email), findsNothing);
      await write(tester, 'Hello @');
      expect(find.byIcon(Icons.alternate_email), findsNWidgets(3));
      await write(tester, 'Hello @2');
      expect(find.byIcon(Icons.alternate_email), findsOneWidget);
      await tester.tap(find.widgetWithText(ListTile, 'USX2'));
      await tester.pump();
      final field = tester.widget<TextField>(_field);
      expect(field.controller!.text, 'Hello @USX2 ');
      expect(field.focusNode!.hasFocus, isTrue);
      await write(tester, 'Hello @USX2 and @USX0');
      await send(tester);

      final anonymous = store.asBackend().anonymous;
      final thread = (await anonymous.fetchThreads()).last.id;
      final sent = (await anonymous.fetchComments(thread)).last;
      expect(sent.content.text, 'Hello @USX2 and @USX0');
      expect(sent.mentions, {0, 2});
      // Shown in the colour of whoever is mentioned.
      final span = tester
          .widget<Text>(find.textContaining('and').last)
          .textSpan!;
      final colors = <String, Color?>{};
      span.visitChildren((s) {
        if (s is TextSpan && (s.text?.contains('@USX') ?? false)) {
          colors[s.text!.replaceAll(RegExp('[\u2066\u2069]'), '')] =
              s.style?.color;
        }
        return true;
      });
      expect(colors, {
        for (final n in [0, 2])
          '@USX$n': AliasColors.from(thread, n, Brightness.dark).name,
      });
    });

    testWidgets('one in the middle of a draft keeps the rest', (tester) async {
      await openThread(tester, _store());
      await tester.enterText(_field, 'Ask @us about it');
      tester.testTextInput.updateEditingValue(
        const TextEditingValue(
          text: 'Ask @us about it',
          selection: TextSelection.collapsed(offset: 6),
        ),
      );
      await tester.pump();
      await tester.tap(find.widgetWithText(ListTile, 'USX1'));
      await tester.pump();
      expect(
        tester.widget<TextField>(_field).controller!.text,
        'Ask @USX1 about it',
      );
    });

    testWidgets('work with the keyboard alone', (tester) async {
      await openThread(tester, _store());
      final text = tester.widget<TextField>(_field).controller!;
      await write(tester, '@');
      await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
      await tester.pump();
      await tester.sendKeyEvent(LogicalKeyboardKey.enter);
      await tester.pump();
      expect(text.text, '@USX1 ');
      await write(tester, '@');
      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await tester.pump();
      expect(find.byIcon(Icons.alternate_email), findsNothing);
      expect(text.text, '@');
    });

    testWidgets('leave out oneself and warn about strangers', (tester) async {
      final store = _store();
      await openThread(tester, store);
      await write(tester, 'I join');
      await send(tester);
      await write(tester, '@');
      expect(find.widgetWithText(ListTile, 'USX2'), findsNothing);
      expect(find.widgetWithText(ListTile, 'USX1'), findsOneWidget);
      await write(tester, 'Hi @USX9 ');
      expect(find.text(l.mentionUnknown('@USX9')), findsOneWidget);
      await write(tester, 'Hi @USX1 ');
      expect(find.textContaining('no one will be notified'), findsNothing);
    });

    testWidgets('more than five are refused and the draft stays', (
      tester,
    ) async {
      final store = _store();
      for (var alias = 3; alias < 9; alias++) {
        store.receiveAnonymousComment('Hi', alias: alias);
      }
      await openThread(tester, store);
      const text = '@USX0 @USX3 @USX4 @USX5 @USX6 @USX7';
      await write(tester, text);
      await send(tester);
      expect(find.text(l.errorTooManyMentions), findsOneWidget);
      expect(tester.widget<TextField>(_field).controller!.text, text);
    });

    testWidgets('notify, and lead to the comment', (tester) async {
      final store = _store();
      final anonymous = store.asBackend().anonymous;
      final thread = (await anonymous.fetchThreads()).last.id;
      await anonymous.addComment(thread, 'I am here');
      final alias = (await anonymous.myAlias(thread))!;
      for (var i = 0; i < 20; i++) {
        store.receiveAnonymousComment('Filler $i');
      }
      store.receiveAnonymousComment('Look, @USX$alias');
      for (var i = 20; i < 40; i++) {
        store.receiveAnonymousComment('Filler $i');
      }
      final notice =
          (await store.asBackend().notifications.watchNotifications().first)
              .firstWhere((n) => n.kind == NotificationKind.anonymousMention);
      expect(notice.actor, isNull);

      await pumpCampusConnect(tester, backend: store);
      await tester.tap(find.byTooltip(l.notificationsTitle));
      await tester.pumpAndSettle();
      await tester.tap(find.text(l.notifyMention('USX1')));
      await tester.pumpAndSettle();
      expect(find.textContaining('Look, ').hitTestable(), findsOneWidget);

      // As after tapping the phone notification.
      final context = tester.element(find.byType(ThreadView));
      store.receiveAnonymousComment('Again @USX$alias');
      final again =
          (await store.asBackend().notifications.watchNotifications().first)
              .firstWhere((n) => !n.read);
      GoRouter.of(context).go('/home/notifications?open=${again.id}');
      await settleLive(tester);
      expect(find.textContaining('Again ').hitTestable(), findsOneWidget);
    });
  });

  testWidgets('fits narrow phones, desktops, and all languages', (
    tester,
  ) async {
    for (final (size, languages) in [
      (const Size(320, 568), AppLanguage.values),
      (const Size(1200, 900), [AppLanguage.en, AppLanguage.ar]),
    ]) {
      for (final language in languages) {
        final store = _store();
        final parent = store.receiveAnonymousComment('A long one. ' * 40);
        store.receiveAnonymousComment(
          'مرحبا @USX1 ${'word ' * 30}',
          alias: 0,
          parentId: parent,
        );
        await openThread(tester, store, language: language, size: size);
        await write(tester, '@');
        expect(find.byIcon(Icons.alternate_email), findsWidgets);
        await tester.pumpAndSettle();
        // Others' comments start where reading starts.
        final bubble = tester.getRect(
          find.byType(QuotedMessage, skipOffstage: false).first,
        );
        final middle = size.width / 2;
        if (size.width > 1000) {
          expect(
            language == AppLanguage.ar
                ? bubble.right > middle
                : bubble.left < middle,
            isTrue,
          );
        } else {
          expect(bubble.left, greaterThanOrEqualTo(0));
          expect(bubble.right, lessThanOrEqualTo(size.width));
        }
      }
    }
  });
}
