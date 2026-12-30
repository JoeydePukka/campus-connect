import 'package:campus_connect/backend/fixtures/fixture_backend.dart';
import 'package:campus_connect/core/localization/app_language.dart';
import 'package:campus_connect/core/theme/app_theme.dart';
import 'package:campus_connect/features/messaging/domain/chat_theme.dart';
import 'package:campus_connect/features/messaging/presentation/chat_themes.dart';
import 'package:campus_connect/shared/widgets/chat_view.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'support.dart';

const _chat = 'dev-chat-1';

void main() {
  final l = strings(AppLanguage.en);
  late FixtureBackend store;
  setUp(
    () => store = FixtureBackend(
      latency: Duration.zero,
      signedInAs: FixtureBackend.me,
    ),
  );

  Future<void> openChat(WidgetTester tester, String title) async {
    await tester.scrollUntilVisible(
      find.text(title).hitTestable(),
      80,
      scrollable: find.byType(Scrollable).hitTestable().first,
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text(title).first);
    await tester.pumpAndSettle();
  }

  Future<void> open(
    WidgetTester tester, {
    String title = 'João (fixture)',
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
    await openChat(tester, title);
  }

  ChatTheme shown(WidgetTester tester) =>
      ChatThemeScope.of(tester.element(find.byType(ChatView)));

  Future<void> choose(WidgetTester tester, String name) async {
    await tester.tap(find.byTooltip(l.chatTheme));
    await tester.pumpAndSettle();
    await tester.tap(find.text(name));
    await tester.pumpAndSettle();
  }

  test('names stay, and an unknown one is the usual look', () {
    // Stored with accounts: renaming one would reset those chats.
    expect(
      ChatTheme.values.map((t) => t.name).join(' '), //
      'campus ocean forest sunset candy lemon lagoon night',
    );
    expect(ChatTheme.named('from-a-newer-app'), ChatTheme.campus);
    expect(ChatTheme.named(null), ChatTheme.campus);
  });

  testWidgets('a look colours one chat, stays, and can be taken off', (
    tester,
  ) async {
    await open(tester);
    expect(shown(tester), ChatTheme.campus);
    await choose(tester, l.chatThemeOcean);
    expect(shown(tester), ChatTheme.ocean);
    expect(store.themes, {_chat: ChatTheme.ocean});
    final ocean = ChatColors.of(ChatTheme.ocean, Brightness.light);
    final send = tester.widget<IconButton>(
      find.descendant(
        of: find.byType(ChatView),
        matching: find.byWidgetPredicate(
          (w) =>
              w is IconButton &&
              w.style?.backgroundColor?.resolve({}) == ocean.bubble,
        ),
      ),
    );
    expect(send.style?.foregroundColor?.resolve({}), ocean.onBubble);

    await tester.pageBack();
    await tester.pumpAndSettle();
    await openChat(tester, 'João (fixture)');
    expect(shown(tester), ChatTheme.ocean);
    await choose(tester, l.chatThemeCampus);
    expect(shown(tester), ChatTheme.campus);
  });

  testWidgets('one kept with the account shows; a refused one goes back', (
    tester,
  ) async {
    store.themes[_chat] = ChatTheme.forest;
    await open(tester);
    expect(shown(tester), ChatTheme.forest);
    store.refuseTheme = true;
    await choose(tester, l.chatThemeNight);
    expect(find.text(l.errorNetwork), findsOneWidget);
    expect(shown(tester), ChatTheme.forest);
  });

  testWidgets('alias chats have their own', (tester) async {
    store
      ..receiveAliasRequest()
      ..acceptMyAliasRequest();
    await open(tester, title: 'USX1');
    await choose(tester, l.chatThemeCandy);
    expect(shown(tester), ChatTheme.candy);
    expect(store.themes.containsKey(_chat), isFalse);
    expect(store.themes.length, 1);
  });

  for (final language in AppLanguage.values) {
    for (final scale in [1.0, 2.0]) {
      testWidgets('all looks fit: ${language.name}, x$scale', (tester) async {
        tester.platformDispatcher.textScaleFactorTestValue = scale;
        addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
        await open(tester, language: language, size: const Size(320, 568));
        final s = strings(language);
        await tester.tap(find.byTooltip(s.chatTheme));
        await tester.pumpAndSettle();
        await tester.ensureVisible(find.text(s.chatThemeNight));
        await tester.pumpAndSettle();
        await tester.tap(find.text(s.chatThemeNight));
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
        expect(shown(tester), ChatTheme.night);
      });
    }
  }
}
