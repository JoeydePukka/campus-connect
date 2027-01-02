import 'package:campus_connect/backend/fixtures/fixture_backend.dart';
import 'package:campus_connect/backend/fixtures/fixture_texts.dart';
import 'package:campus_connect/core/localization/app_language.dart';
import 'package:campus_connect/shared/models/content.dart';
import 'package:campus_connect/shared/widgets/chat_view.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'support.dart';

ChatLine _line(String id, DateTime at) => (
  id: id,
  content: UserContent(ref: ContentRef(ContentType.message, id), text: id),
  sentAt: at,
  mine: false,
  sender: null,
  replyTo: null,
  photos: const [],
  voice: null,
);

Future<FixtureBackend> _open(
  WidgetTester tester, {
  AppLanguage language = AppLanguage.en,
  Size size = const Size(390, 844),
}) async {
  final store = await pumpCampusConnect(tester, language: language, size: size);
  await tester.tap(tab(strings(language).navMessages));
  await tester.pumpAndSettle();
  await tester.tap(find.text('João (fixture)').first);
  await tester.pumpAndSettle();
  return store;
}

Future<void> _send(WidgetTester tester, String text) async {
  await tester.enterText(find.byType(TextField), text);
  await tester.pumpAndSettle();
  await tester.tap(find.byTooltip(strings(AppLanguage.en).send));
  await tester.pumpAndSettle();
}

/// A message in the open chat, not its preview in the list beside it.
Finder _said(String text) =>
    find.descendant(of: find.byType(ChatView), matching: find.text(text));

/// The coloured shape around a message.
Rect _bubble(WidgetTester tester, String text) => tester.getRect(
  find.ancestor(of: _said(text), matching: find.byType(Material)).first,
);

void main() {
  final l = strings(AppLanguage.en);
  final study = FixtureTexts.study.original;

  test('order follows server time, then id, however messages arrive', () {
    final t = DateTime(2026, 12, 29, 12);
    final lines = [
      _line('d', t.add(const Duration(seconds: 2))),
      _line('b', t),
      _line('c', t.add(const Duration(milliseconds: 1))),
      _line('a', t),
      _line('b', t), // the same message twice
    ];
    for (final arrival in [
      lines,
      lines.reversed,
      [...lines]..shuffle(),
    ]) {
      expect(arrangeMessages(arrival).map((m) => m.id), ['a', 'b', 'c', 'd']);
    }
  });

  testWidgets('a late message takes its place by time', (tester) async {
    final store = await _open(tester);
    await _send(tester, 'mine');
    store.receiveMessage('newest');
    store.receiveMessage(
      'late',
      sentAt: DateTime.now().subtract(const Duration(minutes: 5)),
    );
    await tester.pumpAndSettle();
    final tops = [
      for (final text in [study, 'late', 'mine', 'newest'])
        _bubble(tester, text).top,
    ];
    expect(tops, [...tops]..sort());
    // A short chat sits by the composer.
    expect(
      tester.getRect(find.byType(TextField)).top -
          _bubble(tester, 'newest').bottom,
      lessThan(40),
    );
  });

  for (final (language, size) in [
    (AppLanguage.en, const Size(320, 640)),
    (AppLanguage.ar, const Size(390, 844)),
    (AppLanguage.en, const Size(1280, 800)),
  ]) {
    testWidgets('sides and widths, ${language.name} ${size.width}', (
      tester,
    ) async {
      final store = await _open(tester, language: language, size: size);
      final long = 'https://example.com/${'long' * 60}';
      store.receiveMessage(long);
      await tester.enterText(find.byType(TextField), 'ok');
      await tester.pumpAndSettle();
      await tester.tap(find.byTooltip(strings(language).send));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);

      final area = tester.getRect(find.byType(ChatView));
      final (mine, theirs) = (_bubble(tester, 'ok'), _bubble(tester, long));
      expect(theirs.width, lessThanOrEqualTo(area.width * 0.75));
      if (language == AppLanguage.ar) {
        expect(mine.left, area.left + 16);
        expect(theirs.right, area.right - 16);
      } else {
        expect(mine.right, area.right - 16);
        expect(theirs.left, area.left + 16);
      }
      expect(mine.height, lessThan(50));
    });
  }

  testWidgets('days are named once, times stand alone', (tester) async {
    final store = await _open(tester);
    final now = DateTime.now();
    final yesterday = DateTime(now.year, now.month, now.day - 1, 9, 5);
    store.receiveMessage('early', sentAt: yesterday);
    store.receiveMessage(
      'later',
      sentAt: yesterday.add(const Duration(minutes: 1)),
    );
    await tester.pumpAndSettle();
    expect(find.text(l.dayYesterday), findsOneWidget);
    expect(find.textContaining('9:05'), findsOneWidget);
    expect(
      tester.getRect(find.text(l.dayYesterday)).bottom,
      lessThan(_bubble(tester, 'early').top),
    );
    // Beside a short message, not below it.
    expect(
      tester.getRect(find.textContaining('9:05')).left,
      greaterThan(tester.getRect(find.text('early')).right),
    );
  });

  testWidgets('an open chat on a phone has one header and a way back', (
    tester,
  ) async {
    await _open(tester);
    expect(find.byType(ChatHeader), findsOneWidget);
    expect(find.byType(AppBar), findsNothing);
    await tester.tap(find.byType(BackButton));
    await tester.pumpAndSettle();
    expect(find.byType(ChatView), findsNothing);
    expect(find.text(l.messagesTitle), findsWidgets);
  });

  testWidgets('hold to reply; the quote leads to the original', (tester) async {
    final store = await _open(tester);
    await tester.longPress(find.text(study));
    await tester.pumpAndSettle();
    await tester.tap(find.text(l.reply));
    await tester.pumpAndSettle();
    expect(find.text(l.replyingTo('João (fixture)')), findsOneWidget);
    await _send(tester, 'answer');
    expect(find.text(l.replyingTo('João (fixture)')), findsNothing);

    final messages = await store
        .asBackend()
        .messaging
        .watchMessages('dev-chat-1')
        .first;
    expect(messages.last.replyTo, messages.first.id);

    // The next message is an ordinary one again.
    await _send(tester, 'plain');
    for (var i = 0; i < 30; i++) {
      store.receiveMessage('filler $i');
    }
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('answer'));
    await tester.pumpAndSettle();
    final quote = find.descendant(
      of: find
          .ancestor(of: find.text('answer'), matching: find.byType(Material))
          .first,
      matching: find.text('João (fixture)'),
    );
    expect(quote, findsOneWidget);
    await tester.tap(quote);
    await tester.pumpAndSettle();
    expect(find.text(study).hitTestable(), findsWidgets);
    await tester.pump(const Duration(seconds: 2));
  });

  testWidgets('a click opens the menu on a computer', (tester) async {
    debugDefaultTargetPlatformOverride = TargetPlatform.windows;
    await _open(tester, size: const Size(1280, 800));
    await tester.tap(_said(study));
    await tester.pumpAndSettle();
    expect(find.text(l.reply), findsOneWidget);
    expect(find.text(l.copyText), findsOneWidget);
    debugDefaultTargetPlatformOverride = null;
  });

  testWidgets('translate goes to the app language, and back', (tester) async {
    final store = await _open(tester, language: AppLanguage.fr);
    final fr = strings(AppLanguage.fr);
    final offer = fr.translateTo(AppLanguage.fr.nameIn(fr));
    expect(find.text(offer), findsNothing, reason: 'only in the menu');
    await tester.longPress(find.text(study));
    await tester.pumpAndSettle();
    await tester.tap(find.text(offer));
    await tester.pumpAndSettle();
    expect(store.translationCalls, 1);
    expect(find.text(FixtureTexts.study.into(AppLanguage.fr)), findsOneWidget);
    // The menu now leads back instead of translating again.
    await tester.longPress(find.text(FixtureTexts.study.into(AppLanguage.fr)));
    await tester.pumpAndSettle();
    expect(find.text(offer), findsNothing);
    await tester.tap(find.text(fr.showOriginal).last);
    await tester.pumpAndSettle();
    expect(find.text(study), findsOneWidget);
  });

  testWidgets('new messages follow at the bottom, never pull a reader down', (
    tester,
  ) async {
    final store = await _open(tester);
    for (var i = 0; i < 40; i++) {
      store.receiveMessage('m$i');
    }
    await tester.pumpAndSettle();
    expect(find.text('m39').hitTestable(), findsOneWidget);
    store.receiveMessage('followed');
    await tester.pumpAndSettle();
    expect(find.text('followed').hitTestable(), findsOneWidget);

    await tester.drag(find.text('m35'), const Offset(0, 600));
    await tester.pumpAndSettle();
    final reading = find.textContaining(RegExp(r'^m\d+$')).hitTestable().first;
    final text = tester.widget<Text>(reading).data!;
    final before = tester.getTopLeft(find.text(text));
    store.receiveMessage('new one\nwith\nseveral lines');
    await tester.pumpAndSettle();
    expect(tester.getTopLeft(find.text(text)), before);
    await tester.tap(find.byTooltip(l.newestMessages));
    await tester.pumpAndSettle();
    expect(find.textContaining('new one').hitTestable(), findsOneWidget);
    expect(find.byTooltip(l.newestMessages), findsNothing);
  });

  testWidgets('an alias chat keeps its place when a message arrives', (
    tester,
  ) async {
    final store = await pumpCampusConnect(tester);
    store.receiveAliasRequest();
    store.acceptMyAliasRequest();
    for (var i = 0; i < 40; i++) {
      store.receiveAliasMessage('m$i');
    }
    await tester.pumpAndSettle();
    await tester.tap(tab(l.navMessages));
    await tester.pumpAndSettle();
    await tester.tap(find.text('USX1'));
    await tester.pumpAndSettle();
    await tester.drag(find.text('m35'), const Offset(0, 500));
    await tester.pumpAndSettle();
    final reading = find.textContaining(RegExp(r'^m\d+$')).hitTestable().first;
    final text = tester.widget<Text>(reading).data!;
    final before = tester.getTopLeft(find.text(text));
    store.receiveAliasMessage('new');
    for (var i = 0; i < 5; i++) {
      await tester.pump();
      expect(find.text(text), findsOneWidget, reason: 'never a spinner');
    }
    await tester.pumpAndSettle();
    expect(find.text('new'), findsOneWidget);
    expect(tester.getTopLeft(find.text(text)), before);
  });

  testWidgets('coming back to the app keeps the reply and the translation', (
    tester,
  ) async {
    await _open(tester);
    await tester.longPress(find.text(study));
    await tester.pumpAndSettle();
    await tester.tap(find.text(l.translateTo(AppLanguage.en.nameIn(l))));
    await tester.pumpAndSettle();
    await tester.longPress(find.text(FixtureTexts.study.en));
    await tester.pumpAndSettle();
    for (final state in [
      AppLifecycleState.inactive,
      AppLifecycleState.hidden,
      AppLifecycleState.inactive,
      AppLifecycleState.resumed,
    ]) {
      tester.binding.handleAppLifecycleStateChanged(state);
      await tester.pump();
    }
    await tester.pumpAndSettle();
    await tester.tap(find.text(l.reply));
    await tester.pumpAndSettle();
    expect(find.text(l.replyingTo('João (fixture)')), findsOneWidget);
    expect(find.text(FixtureTexts.study.en), findsOneWidget);
  });
}
