import 'package:campus_connect/backend/fixtures/fixture_backend.dart';
import 'package:campus_connect/core/localization/app_language.dart';
import 'package:campus_connect/shared/widgets/chat_tile.dart';
import 'package:campus_connect/shared/widgets/chat_view.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'support.dart';

const _chat = 'dev-chat-1';
const _name = 'João (fixture)';

void main() {
  final l = strings(AppLanguage.en);
  late FixtureBackend store;
  setUp(
    () => store = FixtureBackend(
      latency: Duration.zero,
      signedInAs: FixtureBackend.me,
    ),
  );

  Future<void> messages(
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
    await tester.tap(tab(strings(language).navMessages));
    await tester.pumpAndSettle();
  }

  Future<void> open(WidgetTester tester, String title) async {
    await tester.scrollUntilVisible(
      find.text(title).hitTestable(),
      80,
      scrollable: find.byType(Scrollable).hitTestable().first,
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text(title).first);
    await tester.pumpAndSettle();
  }

  Finder within(Type type, String text) =>
      find.descendant(of: find.byType(type), matching: find.text(text));

  testWidgets('shows in the list and the header, and ends by itself', (
    tester,
  ) async {
    await messages(tester);
    store.otherTypes(_chat);
    await tester.pump();
    await tester.pump();
    expect(within(ChatTile, l.typing), findsOneWidget);
    // Goes on while signals come.
    await tester.pump(const Duration(seconds: 4));
    store.otherTypes(_chat);
    await tester.pump(const Duration(seconds: 4));
    expect(within(ChatTile, l.typing), findsOneWidget);
    await tester.pump(const Duration(seconds: 3));
    expect(find.text(l.typing), findsNothing);

    await open(tester, _name);
    store.otherTypes(_chat);
    await tester.pump();
    await tester.pump();
    expect(within(ChatHeader, l.typing), findsOneWidget);
    store.otherTypes(_chat, typing: false);
    await tester.pump();
    await tester.pump();
    expect(find.text(l.typing), findsNothing);
  });

  testWidgets('an old signal found when the app opens shows nothing', (
    tester,
  ) async {
    store.otherTypes(_chat);
    await messages(tester);
    expect(find.text(l.typing), findsNothing);
  });

  testWidgets('says so now and then, and when sent or emptied', (tester) async {
    await messages(tester);
    await open(tester, _name);
    final field = find.byType(TextField);
    await tester.enterText(field, 'a');
    await tester.enterText(field, 'ab');
    await tester.enterText(field, 'abc');
    expect(store.typed, [(_chat, true)]);
    await tester.pump(const Duration(seconds: 5));
    await tester.enterText(field, 'abcd');
    expect(store.typed, [(_chat, true), (_chat, true)]);
    await tester.pump();
    await tester.tap(find.byTooltip(l.send));
    await tester.pumpAndSettle();
    expect(store.typed.last, (_chat, false));

    store.typed.clear();
    await tester.enterText(field, 'x');
    await tester.enterText(field, '');
    await tester.enterText(field, '   ');
    expect(store.typed, [(_chat, true), (_chat, false)]);
  });

  testWidgets('stops when the chat is left, or loses the keyboard', (
    tester,
  ) async {
    await messages(tester);
    await open(tester, _name);
    await tester.enterText(find.byType(TextField), 'x');
    FocusManager.instance.primaryFocus?.unfocus();
    await tester.pump();
    expect(store.typed, [(_chat, true), (_chat, false)]);
    store.typed.clear();
    await tester.enterText(find.byType(TextField), 'xy');
    await tester.pageBack();
    await tester.pumpAndSettle();
    expect(store.typed, [(_chat, true), (_chat, false)]);
    expect(tester.takeException(), isNull);
  });

  testWidgets('between aliases, only in that chat', (tester) async {
    store
      ..receiveAliasRequest()
      ..acceptMyAliasRequest();
    await messages(tester);
    await open(tester, 'USX1');
    await tester.enterText(find.byType(TextField), 'x');
    final chat = store.typed.single.$1;
    expect(chat, isNot(_chat));
    store.otherTypes(chat);
    await tester.pump();
    await tester.pump();
    expect(within(ChatHeader, l.typing), findsOneWidget);
    await tester.pageBack();
    await tester.pumpAndSettle();
    expect(within(ChatTile, l.typing), findsOneWidget);
  });

  for (final language in AppLanguage.values) {
    testWidgets('fits in large text: ${language.name}', (tester) async {
      tester.platformDispatcher.textScaleFactorTestValue = 2;
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      await messages(tester, language: language, size: const Size(320, 568));
      await open(tester, _name);
      store.otherTypes(_chat);
      await tester.pump();
      await tester.pump();
      expect(find.text(strings(language).typing), findsWidgets);
      expect(tester.takeException(), isNull);
    });
  }
}
