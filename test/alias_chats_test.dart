import 'package:campus_connect/backend/fixtures/fixture_backend.dart';
import 'package:campus_connect/core/errors/app_failure.dart';
import 'package:campus_connect/core/localization/app_language.dart';
import 'package:campus_connect/features/alias_chats/domain/alias_chats_repository.dart';
import 'package:campus_connect/shared/widgets/common.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'support.dart';

/// Real names of the fixture students. USX1 in the seeded discussion is Amina.
final _anyName = find.textContaining('(fixture)');
final _l = strings(AppLanguage.en);

Finder _name(String name) =>
    find.byWidgetPredicate((w) => w is NameLink && w.name == name);

Future<void> _tap(WidgetTester tester, Finder finder) async {
  await tester.ensureVisible(finder);
  await tester.pumpAndSettle();
  await tester.tap(finder);
  await tester.pumpAndSettle();
}

Future<void> _openDiscussion(WidgetTester tester) async {
  await _tap(tester, find.text(_l.navAnonymous));
  await _tap(tester, postButton(_l.commentCount(1)));
}

void main() {
  test('an alias chat never carries a name before both agree', () async {
    final store = FixtureBackend(
      latency: Duration.zero,
      signedInAs: FixtureBackend.me,
    );
    final chats = store.asBackend().aliasChats;
    store.receiveAliasRequest();
    final id = (await chats.fetchChats()).single.id;
    Future<AliasChat> chat() async => (await chats.fetchChats()).single;

    expect((await chat()).status, AliasChatStatus.incoming);
    await expectLater(
      chats.sendMessage(id, 'early'),
      throwsA(
        isA<AppFailure>().having((e) => e.code, 'code', FailureCode.permission),
      ),
    );
    await chats.answerRequest(id, accept: true);
    store.receiveCloseFriendAsk();
    expect((await chat()).close, CloseFriendState.askedByThem);
    expect((await chat()).friend, isNull);
    await chats.askCloseFriend(id);
    expect((await chat()).friend?.id, 'dev-amina');
  });

  testWidgets('tap an alias, chat, then become close friends', (tester) async {
    final store = await pumpCampusConnect(tester);
    await _openDiscussion(tester);
    await _tap(tester, _name('USX1'));
    expect(find.text(_l.aliasSheetInfo('USX1')), findsOneWidget);
    await _tap(tester, find.text(_l.askToChat));
    expect(find.text(_l.aliasRequestSent('USX1')), findsOneWidget);

    // Asking again only shows that the request is waiting.
    await _tap(tester, _name('USX1'));
    expect(find.text(_l.askToChat), findsNothing);
    expect(find.text(_l.requestPending('USX1')), findsOneWidget);
    await tester.tapAt(const Offset(195, 200));
    await tester.pumpAndSettle();

    // The other student accepts and writes: the chat updates by itself.
    store.acceptMyAliasRequest();
    store.receiveAliasMessage('I read that book too');
    await tester.pumpAndSettle();
    await _tap(tester, _name('USX1'));
    await _tap(tester, find.text(_l.openChat));
    expect(find.text('USX1'), findsOneWidget);
    expect(find.text(_l.youAreAlias('USX2')), findsOneWidget);
    expect(find.textContaining('I read that book too'), findsOneWidget);
    expect(_anyName, findsNothing);

    await tester.enterText(find.byType(TextField), 'Which part?');
    await tester.pumpAndSettle();
    await _tap(tester, find.byTooltip(_l.send));
    expect(find.text('Which part?'), findsOneWidget);

    // Asking explains the consequence first, and changes nothing if cancelled.
    await _tap(tester, find.text(_l.addFriend));
    expect(find.text(_l.closeFriendExplain('USX1')), findsOneWidget);
    await _tap(tester, find.text(_l.cancel));
    expect(find.text(_l.closeFriendAsked('USX1')), findsNothing);
    await _tap(tester, find.text(_l.addFriend));
    await _tap(tester, find.widgetWithText(FilledButton, _l.addFriend));
    expect(find.text(_l.closeFriendAsked('USX1')), findsOneWidget);
    expect(_anyName, findsNothing);

    store.receiveCloseFriendAsk();
    await tester.pumpAndSettle();
    await _tap(tester, _name(_l.aliasRevealed('USX1', 'Amina (fixture)')));
    expect(find.text(_l.alreadyFriends), findsOneWidget);
  });

  testWidgets('answer a request from the bell, then end the chat', (
    tester,
  ) async {
    final store = await pumpCampusConnect(tester);
    store.receiveAliasRequest();
    await tester.pumpAndSettle();
    await _tap(tester, find.byTooltip(_l.notificationsTitle));
    await _tap(tester, find.text(_l.conversationRequest('USX1')));
    await _tap(tester, find.text(_l.accept));
    store.receiveAliasMessage('hello');
    store.receiveCloseFriendAsk();
    await tester.pumpAndSettle();
    expect(find.text(_l.closeFriendRequest('USX1')), findsOneWidget);
    await _tap(tester, find.text(_l.notNow));
    expect(find.text(_l.closeFriendRequest('USX1')), findsNothing);
    expect(_anyName, findsNothing);

    await _tap(tester, find.byTooltip(_l.more));
    expect(find.text(_l.report), findsOneWidget);
    await _tap(tester, find.text(_l.endChat));
    await _tap(tester, find.widgetWithText(FilledButton, _l.endChat));
    expect(find.text('USX1'), findsNothing);
  });

  testWidgets('a chat the other student ended is read-only', (tester) async {
    final store = await pumpCampusConnect(tester);
    store.receiveAliasRequest();
    store.acceptMyAliasRequest();
    store.receiveAliasMessage('goodbye');
    store.endAliasChatFromOtherSide();
    await _tap(tester, find.text(_l.navMessages));
    await _tap(tester, find.text('USX1'));
    expect(find.text('goodbye'), findsOneWidget);
    expect(find.text(_l.chatEnded), findsOneWidget);
    expect(find.byType(TextField), findsNothing);
  });

  testWidgets('your own alias and your own name are not links', (tester) async {
    await pumpCampusConnect(tester);
    await _openDiscussion(tester);
    await tester.enterText(find.byType(TextField), 'my comment');
    await tester.pumpAndSettle();
    await _tap(tester, find.byTooltip(_l.send));
    expect(tester.widget<NameLink>(_name('USX2')).onTap, isNull);
    expect(tester.widget<NameLink>(_name('USX1')).onTap, isNotNull);
  });

  testWidgets('tap a name on a post to add or message them', (tester) async {
    await pumpCampusConnect(tester);
    await _tap(tester, _name('Lin (fixture)').first);
    expect(find.text(_l.messageAuthor), findsOneWidget);
    await _tap(tester, find.text(_l.addFriend));
    expect(find.text(_l.friendRequestSent('Lin (fixture)')), findsOneWidget);
    await _tap(tester, _name('Lin (fixture)').first);
    expect(find.text(_l.requestPending('Lin (fixture)')), findsOneWidget);
    expect(find.text(_l.addFriend), findsNothing);
  });

  for (final language in AppLanguage.values) {
    for (final size in [const Size(320, 568), const Size(1440, 900)]) {
      testWidgets('fits at ${size.width.toInt()} wide in ${language.name}', (
        tester,
      ) async {
        final l = strings(language);
        final store = await pumpCampusConnect(
          tester,
          language: language,
          size: size,
        );
        store.receiveAliasRequest();
        await tester.pumpAndSettle();
        await _tap(tester, find.text(l.navMessages).last);
        await _tap(tester, find.text('USX1'));
        await _tap(tester, find.text(l.accept));
        store.receiveAliasMessage('hello');
        store.receiveCloseFriendAsk();
        await tester.pumpAndSettle();
        await _tap(tester, find.text(l.accept));
        expect(find.text(l.closeFriendExplain('USX1')), findsOneWidget);
        await _tap(tester, find.widgetWithText(FilledButton, l.addFriend));
        expect(
          _name(l.aliasRevealed('USX1', 'Amina (fixture)')),
          findsOneWidget,
        );
      });
    }
  }
}
