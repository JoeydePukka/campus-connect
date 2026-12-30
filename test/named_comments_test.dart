import 'package:campus_connect/backend/fixtures/fixture_backend.dart';
import 'package:campus_connect/core/localization/app_language.dart';
import 'package:campus_connect/features/campus_feed/domain/feed_repository.dart';
import 'package:campus_connect/shared/widgets/common.dart';
import 'package:campus_connect/shared/widgets/discussion.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'support.dart';

/// Comments on Home look and work as in Anonymous, but say who wrote them.
void main() {
  final l = strings(AppLanguage.en);

  Future<FixtureBackend> open(
    WidgetTester tester, {
    AppLanguage language = AppLanguage.en,
    Size size = const Size(390, 844),
  }) async {
    final store = await pumpCampusConnect(
      tester,
      language: language,
      size: size,
    );
    await tester.tap(find.byIcon(Icons.chat_bubble_outline).first);
    await tester.pumpAndSettle();
    return store;
  }

  Future<void> send(WidgetTester tester, String text) async {
    await tester.enterText(find.byType(TextField), text);
    await tester.pump();
    await tester.tap(find.byTooltip(l.send));
    await tester.pumpAndSettle();
  }

  Finder inBubble(String text, Finder what) =>
      find.descendant(of: bubbleOf(text), matching: what);

  Color? bubbleColor(WidgetTester tester, String text) =>
      tester.widget<Material>(bubbleOf(text)).color;

  testWidgets('show the name and username, never an alias', (tester) async {
    final store = await open(tester);
    final post = (await store.fetchPosts()).first;
    for (final c in await store.fetchComments(post.id)) {
      final text = c.content.text;
      expect(inBubble(text, find.text(c.author.name)), findsWidgets);
      expect(
        inBubble(text, find.textContaining(atUsername(c.author.username!))),
        findsOneWidget,
      );
    }
    expect(find.textContaining('USX0'), findsNothing);
    expect(find.textContaining('USX1'), findsNothing);
  });

  testWidgets('one\'s own go to the other side, in one colour', (tester) async {
    final store = await open(tester);
    final post = (await store.fetchPosts()).first;
    final other = (await store.fetchComments(post.id))
        .firstWhere((c) => c.author.id != FixtureBackend.me.id);
    await send(tester, 'Mine one');
    await send(tester, 'Mine two');

    expect(inBubble('Mine one', find.text(l.you)), findsOneWidget);
    final view = tester.getRect(find.byType(DiscussionView));
    expect(
      tester.getRect(bubbleOf('Mine two')).right,
      greaterThan(view.right - 20),
    );
    expect(
      tester.getRect(bubbleOf(other.content.text)).left,
      lessThan(view.left + 20),
    );
    expect(bubbleColor(tester, 'Mine one'), bubbleColor(tester, 'Mine two'));
    expect(
      bubbleColor(tester, 'Mine one'),
      isNot(bubbleColor(tester, other.content.text)),
    );
    // Sending brings it into view.
    expect(find.text('Mine two').hitTestable(), findsOneWidget);
  });

  testWidgets('answers stay in the order of writing', (tester) async {
    final store = await open(tester);
    final post = (await store.fetchPosts()).first;
    final first = (await store.fetchComments(post.id)).first;
    await send(tester, 'Written before');
    await store.addComment(post.id, 'The answer', parentId: first.id);
    await send(tester, 'Written after');
    double top(String text) => tester.getTopLeft(bubbleOf(text)).dy;
    expect(top('Written before'), lessThan(top('The answer')));
    expect(top('The answer'), lessThan(top('Written after')));
  });

  testWidgets('the menu blocks others, and edits one\'s own', (tester) async {
    final store = await open(tester);
    final post = (await store.fetchPosts()).first;
    final other = (await store.fetchComments(post.id))
        .firstWhere((c) => c.author.id != FixtureBackend.me.id);
    Future<void> menu(String text) async {
      final button = inBubble(text, find.byTooltip(l.more));
      await tester.ensureVisible(button);
      await tester.pumpAndSettle();
      await tester.tap(button);
      await tester.pumpAndSettle();
    }

    await send(tester, 'Mine');
    await menu('Mine');
    expect(find.text(l.edit), findsOneWidget);
    expect(find.text(l.report), findsNothing);
    await tester.tapAt(const Offset(5, 200));
    await tester.pumpAndSettle();

    await menu(other.content.text);
    expect(find.text(l.edit), findsNothing);
    expect(find.text(l.report), findsOneWidget);
    await tester.tap(find.text(l.block(other.author.name)));
    await tester.pumpAndSettle();
    expect(find.text(l.blocked(other.author.name)), findsOneWidget);
  });

  testWidgets('an alias can be reported but not blocked', (tester) async {
    await pumpCampusConnect(tester);
    await tester.tap(tab(l.navAnonymous));
    await tester.pumpAndSettle();
    await tester.tap(find.byIcon(Icons.chat_bubble_outline).last);
    await tester.pumpAndSettle();
    final more = find.byTooltip(l.more).last;
    await tester.ensureVisible(more);
    await tester.pumpAndSettle();
    await tester.tap(more);
    await tester.pumpAndSettle();
    expect(find.text(l.report), findsOneWidget);
    expect(find.byIcon(Icons.block), findsNothing);
  });

  test('mentions are whole words, also next to Chinese and Arabic', () {
    expect(usernamesIn('@lin_92 @Amina, @amina'), {'lin_92', 'amina'});
    expect(usernamesIn('你好@amina你好'), {'amina'});
    expect(usernamesIn('شكرا @amina!'), {'amina'});
    expect(usernamesIn('a@amina @ab @9lin @ amina'), isEmpty);
    expect(usernamesIn('@abcdefghijklmnopqrstu'), isEmpty);
  });

  testWidgets('mentions are suggested, sent and marked', (tester) async {
    final store = await open(tester);
    final post = (await store.fetchPosts()).first;
    Future<void> type(String text) async {
      await tester.enterText(find.byType(TextField), text);
      await tester.pump();
    }

    TextEditingController field() =>
        tester.widget<TextField>(find.byType(TextField)).controller!;

    await type('mail me a@');
    expect(find.byIcon(Icons.alternate_email), findsNothing);
    // Lin and Amina are under this post, João is not. Nor is oneself listed.
    await send(tester, 'Here too');
    await type('Hello @');
    expect(find.byIcon(Icons.alternate_email), findsNWidgets(2));
    expect(find.widgetWithText(ListTile, 'João (fixture)'), findsNothing);
    // By name and by username, which can have an underscore.
    await type('Hello @lin_');
    expect(find.byIcon(Icons.alternate_email), findsOneWidget);
    await tester.tap(find.widgetWithText(ListTile, atUsername('lin_92')));
    await tester.pump();
    expect(field().text, 'Hello @lin_92 ');

    await type('Hi @joao_photos ');
    expect(
      find.text(l.mentionUnknown(atUsername('joao_photos'))),
      findsOneWidget,
    );
    await type('Hi @dev_student and @LIN_92 ');
    expect(find.textContaining('no one will be notified'), findsNothing);

    await send(tester, 'See @lin_92 and @joao_photos');
    final sent = (await store.fetchComments(post.id)).last;
    expect(sent.mentions, {'lin_92'});
    final marked = <String>[];
    tester
        .widget<Text>(find.textContaining('See ').last)
        .textSpan!
        .visitChildren((s) {
          if (s is TextSpan && s.style?.fontWeight == FontWeight.w700) {
            marked.add(s.text!);
          }
          return true;
        });
    expect(marked, [atUsername('lin_92')]);
  });

  testWidgets('a mention notifies, and leads to the comment', (tester) async {
    final store = FixtureBackend(
      latency: Duration.zero,
      signedInAs: FixtureBackend.me,
    );
    final post = (await store.fetchPosts()).first;
    store.receiveComment(post.id, 'Not here yet @dev_student');
    await store.addComment(post.id, 'I am here');
    for (var i = 0; i < 20; i++) {
      store.receiveComment(post.id, 'Filler $i');
    }
    store.receiveComment(post.id, 'Look, @dev_student');
    for (var i = 20; i < 40; i++) {
      store.receiveComment(post.id, 'Filler $i');
    }
    await pumpCampusConnect(tester, backend: store);
    await tester.tap(find.byTooltip(l.notificationsTitle));
    await tester.pumpAndSettle();
    await tester.tap(find.text(l.notifyNamedMention('Lin (fixture)')));
    await tester.pumpAndSettle();
    expect(find.textContaining('Look, ').hitTestable(), findsOneWidget);
  });

  testWidgets('long names fit a small phone in every language', (tester) async {
    tester.platformDispatcher.textScaleFactorTestValue = 1.6;
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    for (final language in AppLanguage.values) {
      await open(tester, language: language, size: const Size(320, 568));
      expect(tester.takeException(), isNull, reason: language.name);
    }
  });
}
