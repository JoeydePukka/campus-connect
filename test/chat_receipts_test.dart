import 'package:campus_connect/backend/fixtures/fixture_backend.dart';
import 'package:campus_connect/core/localization/app_language.dart';
import 'package:campus_connect/features/messaging/domain/chat_receipts.dart';
import 'package:campus_connect/shared/widgets/chat_tile.dart';
import 'package:campus_connect/shared/widgets/chat_view.dart';
import 'package:campus_connect/shared/widgets/message_ticks.dart';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'support.dart';

const _chat = 'dev-chat-1';
const _name = 'João (fixture)';

FixtureBackend _store() =>
    FixtureBackend(latency: Duration.zero, signedInAs: FixtureBackend.me);

Future<void> _messages(WidgetTester tester, [AppLanguage? language]) async {
  await tester.tap(tab(strings(language ?? AppLanguage.en).navMessages));
  await tester.pumpAndSettle();
}

Finder _tile(String title) =>
    find.byWidgetPredicate((w) => w is ChatTile && w.title.startsWith(title));

ChatSummary? _summary(WidgetTester tester, String title) =>
    tester.widget<ChatTile>(_tile(title)).summary;

/// The ticks in the open chat, oldest message first.
List<MessageStatus> _ticks(WidgetTester tester) => [
  for (final w in tester.widgetList<MessageTicks>(
    find.descendant(
      of: find.byType(ChatView),
      matching: find.byType(MessageTicks),
    ),
  ))
    w.status,
];

void _lifecycle(WidgetTester tester, List<AppLifecycleState> states) =>
    states.forEach(tester.binding.handleAppLifecycleStateChanged);

void main() {
  final l = strings(AppLanguage.en);

  test('a position covers messages up to and including its own time', () {
    final t = DateTime(2026, 12, 30, 12);
    final summary = ChatSummary(
      chatId: 'c',
      otherDeliveredUntil: t.add(const Duration(seconds: 1)),
      otherReadUntil: t,
    );
    expect(summary.statusOf(t), MessageStatus.read);
    expect(
      summary.statusOf(t.add(const Duration(milliseconds: 1))),
      MessageStatus.delivered,
    );
    expect(
      summary.statusOf(t.add(const Duration(seconds: 2))),
      MessageStatus.sent,
    );
    expect(const ChatSummary(chatId: 'c').statusOf(t), MessageStatus.sent);
  });

  testWidgets('sent, delivered, read: the same in the chat and in the list', (
    tester,
  ) async {
    final store = await pumpCampusConnect(tester, backend: _store());
    // An older message, from before receipts, claims nothing.
    await store.sendMessage(_chat, 'one');
    await _messages(tester);
    final semantics = tester.ensureSemantics();
    Future<void> check(MessageStatus status, String words) async {
      await tester.pumpAndSettle();
      expect(_summary(tester, _name)!.lastMine, isTrue);
      expect(find.bySemanticsLabel(RegExp(words)), findsWidgets);
      await tester.tap(_tile(_name));
      await tester.pumpAndSettle();
      expect(_ticks(tester), [status]);
      await tester.tap(find.byType(BackButton));
      await tester.pumpAndSettle();
    }

    await check(MessageStatus.sent, l.messageSent);
    store.otherReceives(_chat);
    await check(MessageStatus.delivered, l.messageDelivered);
    store.otherReads(_chat);
    await check(MessageStatus.read, l.messageRead);

    // A newer message starts again at one tick.
    await store.sendMessage(_chat, 'two');
    await tester.pumpAndSettle();
    await tester.tap(_tile(_name));
    await tester.pumpAndSettle();
    expect(_ticks(tester), [MessageStatus.read, MessageStatus.sent]);
    semantics.dispose();
  });

  testWidgets('a message is delivered on any page, and unread until opened', (
    tester,
  ) async {
    final store = await pumpCampusConnect(tester, backend: _store());
    store
      ..receiveMessage('first')
      ..receiveMessage('second');
    await tester.pumpAndSettle();
    expect(store.confirmed, isNotEmpty, reason: 'the app is on Home');
    await _messages(tester);
    expect(_summary(tester, _name)!.unread, 2);
    expect(
      find.descendant(of: _tile(_name), matching: find.text('second')),
      findsOneWidget,
    );
    expect(
      find.descendant(of: _tile(_name), matching: find.byType(MessageTicks)),
      findsNothing,
      reason: 'no ticks on what others wrote',
    );

    await tester.tap(_tile(_name));
    await tester.pumpAndSettle();
    expect(_ticks(tester), isEmpty);
    store.receiveMessage('third');
    await tester.pumpAndSettle();
    await tester.tap(find.byType(BackButton));
    await tester.pumpAndSettle();
    expect(_summary(tester, _name)!.unread, 0);
  });

  testWidgets('not read in the background, on another tab, or scrolled up', (
    tester,
  ) async {
    final store = await pumpCampusConnect(tester, backend: _store());
    for (var i = 0; i < 40; i++) {
      store.receiveMessage('message $i');
    }
    await _messages(tester);
    await tester.tap(_tile(_name));
    await tester.pumpAndSettle();
    Future<int> unread() async =>
        (await store.asBackend().receipts.watchChats().first)
            .singleWhere((c) => c.chatId == _chat)
            .unread;
    expect(await unread(), 0);

    _lifecycle(tester, [AppLifecycleState.inactive, AppLifecycleState.hidden]);
    store.receiveMessage('while away');
    await tester.pump();
    await tester.pump();
    expect(await unread(), 1);
    _lifecycle(tester, [AppLifecycleState.inactive, AppLifecycleState.resumed]);
    await tester.pumpAndSettle();
    expect(await unread(), 0);

    await tester.drag(find.byType(ChatView), const Offset(0, 400));
    await tester.pumpAndSettle();
    store.receiveMessage('below');
    await tester.pumpAndSettle();
    expect(await unread(), 1);
    await tester.tap(find.byTooltip(l.newestMessages));
    await tester.pumpAndSettle();
    expect(await unread(), 0);

    // Another section, with the chat still open behind it.
    await tester.binding.setSurfaceSize(const Size(1280, 800));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    tester.view.physicalSize = const Size(1280, 800);
    await tester.pumpAndSettle();
    await tester.tap(tab(l.navHome));
    await tester.pumpAndSettle();
    store.receiveMessage('elsewhere');
    await tester.pumpAndSettle();
    expect(await unread(), 1);
    await tester.tap(tab(l.navMessages));
    await tester.pumpAndSettle();
    expect(await unread(), 0);
  });

  testWidgets('an alias chat goes from sent to read, never delivered', (
    tester,
  ) async {
    final store = _store()..receiveAliasRequest();
    store.acceptMyAliasRequest();
    final chats = store.asBackend().aliasChats;
    final chat = (await chats.fetchChats()).first;
    await chats.sendMessage(chat.id, 'hello');
    store.receiveAliasMessage('hi, who is this?');
    await pumpCampusConnect(tester, backend: store);
    expect(store.confirmed, isEmpty);
    await _messages(tester);
    expect(_summary(tester, chat.alias)!.unread, 1);
    expect(
      find.descendant(
        of: _tile(chat.alias),
        matching: find.text('hi, who is this?'),
      ),
      findsOneWidget,
    );
    await tester.tap(_tile(chat.alias));
    await tester.pumpAndSettle();
    expect(_ticks(tester), [MessageStatus.sent]);
    store.otherReceives(chat.id);
    await tester.pumpAndSettle();
    expect(_ticks(tester), [MessageStatus.sent]);
    store.otherReads(chat.id);
    await tester.pumpAndSettle();
    expect(_ticks(tester), [MessageStatus.read]);
    expect(store.confirmed, isEmpty);
  });

  testWidgets('the chat with the latest message comes first', (tester) async {
    final store = _store()..receiveAliasRequest();
    store
      ..acceptMyAliasRequest()
      ..receiveAliasMessage('older');
    await pumpCampusConnect(tester, backend: store);
    store.receiveMessage('newer');
    await _messages(tester);
    double top(String title) => tester.getTopLeft(_tile(title)).dy;
    expect(top(_name), lessThan(top('USX')));
    store.receiveAliasMessage('newest');
    await tester.pumpAndSettle();
    expect(top('USX'), lessThan(top(_name)));
  });

  for (final language in AppLanguage.values) {
    for (final (size, scale) in [
      (const Size(320, 568), 1.0),
      (const Size(320, 568), 2.0),
      (const Size(1280, 800), 1.0),
    ]) {
      testWidgets('fits: ${language.name}, ${size.width.toInt()}, x$scale', (
        tester,
      ) async {
        tester.platformDispatcher.textScaleFactorTestValue = scale;
        addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
        final store = _store()..receiveAliasRequest();
        store.acceptMyAliasRequest();
        for (var i = 0; i < 120; i++) {
          store.receiveAliasMessage('A rather long message to cut short $i');
        }
        await store.sendMessage(_chat, 'one');
        store.otherReads(_chat);
        // The clock may not have moved on yet.
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 20)),
        );
        await store.sendMessage(_chat, 'two, somewhat longer than the first');
        await pumpCampusConnect(
          tester,
          backend: store,
          language: language,
          size: size,
        );
        await _messages(tester, language);
        expect(tester.takeException(), isNull);
        final list = find
            .descendant(
              of: find.byType(ListView),
              matching: find.byType(Scrollable),
            )
            .first;
        final many = find.textContaining('99+');
        await tester.scrollUntilVisible(many, 60, scrollable: list);
        expect(many, findsOneWidget);
        await tester.scrollUntilVisible(_tile(_name), -60, scrollable: list);
        await tester.ensureVisible(_tile(_name));
        await tester.pumpAndSettle();
        await tester.tap(_tile(_name));
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
        expect(_ticks(tester), [MessageStatus.read, MessageStatus.sent]);
      });
    }
  }
}
