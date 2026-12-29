import 'package:campus_connect/backend/fixtures/fixture_backend.dart';
import 'package:campus_connect/core/localization/app_language.dart';
import 'package:campus_connect/shared/widgets/discussion.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'support.dart';

void main() {
  final l = strings(AppLanguage.en);

  Finder composerField() => find.widgetWithText(TextField, l.commentHint);

  Future<void> openFirstPost(WidgetTester tester) async {
    await tester.tap(find.byIcon(Icons.chat_bubble_outline).first);
    await tester.pumpAndSettle();
  }

  bool typing(WidgetTester tester) =>
      tester.widget<TextField>(composerField()).focusNode!.hasFocus;

  testWidgets('Reply on a feed post opens it ready to answer the author', (
    tester,
  ) async {
    await pumpCampusConnect(tester);
    await tester.tap(find.byType(ReplyButton).first);
    await tester.pumpAndSettle();
    expect(composerField(), findsOneWidget);
    expect(find.textContaining(l.replyingTo('').trim()), findsWidgets);
    expect(typing(tester), isTrue);
  });

  testWidgets('replying to a comment names its writer and keeps the parent', (
    tester,
  ) async {
    final FixtureBackend store = await pumpCampusConnect(tester);
    await openFirstPost(tester);
    final card = find.ancestor(
      of: find.text('Amina (fixture)'),
      matching: find.byType(Card),
    );
    final button = find.descendant(
      of: card.first,
      matching: find.byType(ReplyButton),
    );
    await tester.ensureVisible(button);
    await tester.tap(button);
    await tester.pumpAndSettle();
    expect(find.text(l.replyingTo('Amina (fixture)')), findsOneWidget);
    expect(typing(tester), isTrue);

    await tester.enterText(composerField(), 'See you there');
    await tester.pump();
    await tester.tap(find.byTooltip(l.send));
    await tester.pumpAndSettle();
    expect(find.text(l.replyingTo('Amina (fixture)')), findsNothing);

    final feed = store.asBackend().feed;
    final post = (await feed.fetchPosts()).first;
    final comments = await feed.fetchComments(post.id);
    final sent = comments.singleWhere((c) => c.content.text == 'See you there');
    expect(sent.parentId, 'dev-c1');
    await tester.scrollUntilVisible(
      find.text('See you there'),
      100,
      scrollable: find.byType(Scrollable).first,
    );
    expect(
      find.textContaining('${l.replyingTo('Amina (fixture)')}: '),
      findsOneWidget,
    );
  });

  testWidgets('cancelling goes back to an ordinary comment', (tester) async {
    await pumpCampusConnect(tester);
    await tester.tap(find.byType(ReplyButton).first);
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip(l.cancel));
    await tester.pumpAndSettle();
    expect(find.byTooltip(l.cancel), findsNothing);
  });

  testWidgets('holding a post on a phone offers Reply and Copy', (
    tester,
  ) async {
    String? copied;
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
      SystemChannels.platform,
      (call) async {
        if (call.method == 'Clipboard.setData') {
          copied = (call.arguments as Map)['text'] as String;
        }
        return null;
      },
    );
    await pumpCampusConnect(tester);
    await tester.longPressAt(
      tester.getTopLeft(find.byType(Card).first) + const Offset(12, 70),
    );
    await tester.pumpAndSettle();
    expect(find.widgetWithText(ListTile, l.reply), findsOneWidget);
    await tester.tap(find.text(l.copyText));
    await tester.pumpAndSettle();
    expect(copied, isNotEmpty);
    expect(find.text(l.textCopied), findsOneWidget);
  }, variant: TargetPlatformVariant.only(TargetPlatform.android));

  testWidgets('with a mouse, text stays selectable and holding does nothing', (
    tester,
  ) async {
    await pumpCampusConnect(tester);
    expect(find.byType(SelectableText), findsWidgets);
    await tester.longPressAt(
      tester.getTopLeft(find.byType(Card).first) + const Offset(12, 70),
    );
    await tester.pumpAndSettle();
    expect(find.text(l.copyText), findsNothing);
    expect(find.byType(ReplyButton), findsWidgets);
  }, variant: TargetPlatformVariant.only(TargetPlatform.windows));

  testWidgets('anonymous replies show aliases, never names', (tester) async {
    await pumpCampusConnect(tester);
    await tester.tap(find.text(l.navAnonymous).last);
    await tester.pumpAndSettle();
    final button = find.byType(ReplyButton).first;
    await tester.ensureVisible(button);
    await tester.tap(button);
    await tester.pumpAndSettle();
    expect(find.text(l.replyingTo('USX0')), findsOneWidget);
    expect(find.textContaining('(fixture)'), findsNothing);
  });

  testWidgets('replying fits a small phone in every language', (tester) async {
    for (final language in AppLanguage.values) {
      final words = strings(language);
      await pumpCampusConnect(
        tester,
        language: language,
        size: const Size(320, 568),
      );
      await tester.ensureVisible(find.byIcon(Icons.reply).first);
      await tester.pumpAndSettle();
      await tester.tap(find.byIcon(Icons.reply).first);
      await tester.pumpAndSettle();
      expect(
        find.widgetWithText(TextField, words.commentHint),
        findsOneWidget,
        reason: language.name,
      );
      expect(find.byTooltip(words.cancel), findsOneWidget);
    }
  });
}
