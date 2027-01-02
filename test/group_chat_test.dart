import 'package:campus_connect/backend/fixtures/fixture_backend.dart';
import 'package:campus_connect/backend/fixtures/fixture_groups.dart';
import 'package:campus_connect/core/localization/app_language.dart';
import 'package:campus_connect/core/theme/app_theme.dart';
import 'package:campus_connect/features/groups/domain/group_chats.dart';
import 'package:campus_connect/features/groups/domain/groups_repository.dart';
import 'package:campus_connect/features/groups/presentation/group_chat_view.dart';
import 'package:campus_connect/features/groups/presentation/group_sides.dart';
import 'package:campus_connect/shared/widgets/chat_view.dart';
import 'package:campus_connect/shared/widgets/composer.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import 'support.dart';

void main() {
  final l = strings(AppLanguage.en);
  const name = 'Film club (fixture)';
  late String group;

  Future<FixtureBackend> open(
    WidgetTester tester, {
    String page = '',
    Size size = const Size(390, 844),
    AppLanguage language = AppLanguage.en,
  }) async {
    final store = FixtureBackend(
      latency: Duration.zero,
      signedInAs: FixtureBackend.me,
    );
    group = (await store.groups.mine()).single.id;
    await pumpCampusConnect(
      tester,
      backend: store,
      size: size,
      language: language,
    );
    GoRouter.of(tester.element(find.byType(Scaffold).last))
        .go(page.replaceFirst('GROUP', group));
    await tester.pumpAndSettle();
    return store;
  }

  Future<void> settle(WidgetTester tester) async {
    // The list of chats waits half a second for more changes.
    await tester.pump(const Duration(milliseconds: 600));
    await tester.pumpAndSettle();
  }

  Future<void> press(WidgetTester tester, Finder what) async {
    await tester.ensureVisible(what.last);
    await tester.tap(what.last);
    await tester.pumpAndSettle();
  }

  Finder field() => find.descendant(
    of: find.byType(Composer),
    matching: find.byType(EditableText),
  );

  Future<void> say(WidgetTester tester, String text) async {
    await tester.enterText(field(), text);
    await tester.pump();
    await tester.tap(find.byTooltip(l.send));
    await tester.pumpAndSettle();
  }

  Finder side(String label) =>
      find.descendant(of: find.byType(GroupSides), matching: find.text(label));

  Future<void> hold(WidgetTester tester, String text) async {
    await tester.longPress(find.text(text));
    await tester.pumpAndSettle();
  }

  testWidgets('groups are in Messages, and there is no tab for them', (
    tester,
  ) async {
    final store = await open(tester, page: '/messages');
    expect(find.byType(GroupChatTile), findsOneWidget);
    expect(find.byType(GroupInvitationTile), findsOneWidget);
    expect(find.text('2'), findsOneWidget, reason: 'one unread on each side');
    store.groups.receiveMessage(group, GroupSpace.official, 'And drinks?');
    await settle(tester);
    expect(find.textContaining('Lin (fixture): And drinks?'), findsOneWidget);
    expect(find.text('3'), findsOneWidget);
  });

  testWidgets('two sides, never mixed, and no name on the anonymous one', (
    tester,
  ) async {
    await open(tester, page: '/messages/group/GROUP');
    expect(find.text('Who brings snacks?'), findsOneWidget);
    expect(find.text('Lin (fixture)'), findsOneWidget);
    expect(find.text('I never liked that film'), findsNothing);
    await say(tester, 'I bring nuts');
    await press(tester, side(l.navAnonymous));
    expect(find.text('I never liked that film'), findsOneWidget);
    expect(find.text('I bring nuts'), findsNothing);
    expect(find.textContaining('Lin'), findsNothing);
    expect(find.textContaining('Falcon'), findsOneWidget);
    expect(find.text(l.groupChatNotice), findsOneWidget);
  });

  testWidgets('before the first anonymous message it says what stays visible', (
    tester,
  ) async {
    final store = await open(
      tester,
      page: '/messages/group/GROUP?side=anonymous',
    );
    expect(find.text(l.groupWarningBody), findsOneWidget);
    expect(find.byType(Composer), findsNothing, reason: 'no way around it');
    await press(tester, find.text(l.groupWarningOk));
    expect(find.text(l.groupAliasLater), findsOneWidget);
    await say(tester, 'My secret');
    final alias = (await store.groups.myAlias(group))!;
    expect(find.text(l.groupWritingHidden(alias)), findsOneWidget);
    final sent = await store.groups.messages(group, GroupSpace.anonymous);
    expect((sent.last.author, sent.last.alias), (null, alias));
    // Not again in another visit.
    await press(tester, side(l.groupOfficial));
    await press(tester, side(l.navAnonymous));
    expect(find.text(l.groupWarningBody), findsNothing);
  });

  testWidgets('the list does not say that an anonymous message is mine', (
    tester,
  ) async {
    final store = await open(tester, page: '/messages');
    await store.groups.send(group, GroupSpace.anonymous, 'My secret');
    await settle(tester);
    expect(find.text('${l.navAnonymous}: My secret'), findsOneWidget);
    expect(find.textContaining(l.you), findsNothing);
    final alias = (await store.groups.myAlias(group))!;
    expect(find.textContaining(alias), findsNothing);
  });

  testWidgets('a draft stays on its own side', (tester) async {
    final store = await open(tester, page: '/messages/group/GROUP');
    await store.groups.send(group, GroupSpace.anonymous, 'Been here');
    await tester.enterText(field(), 'With my name');
    await press(tester, side(l.navAnonymous));
    String typed() => tester.widget<EditableText>(field()).controller.text;
    expect(typed(), isEmpty);
    await tester.enterText(field(), 'Without it');
    await press(tester, side(l.groupOfficial));
    expect(typed(), 'With my name');
    await press(tester, side(l.navAnonymous));
    expect(typed(), 'Without it');
  });

  testWidgets('no voice messages on the anonymous side', (tester) async {
    final store = await open(tester, page: '/messages/group/GROUP');
    Composer composer() => tester.widget(find.byType(Composer));
    expect(composer().onVoice, isNotNull);
    await store.groups.send(group, GroupSpace.anonymous, 'Been here');
    await press(tester, side(l.navAnonymous));
    expect(composer().onVoice, isNull);
    expect(composer().photos, ComposerPhotos.anonymous);
  });

  testWidgets('new messages appear by themselves and removed ones go', (
    tester,
  ) async {
    final store = await open(tester, page: '/messages/group/GROUP');
    store.groups.receiveMessage(group, GroupSpace.official, 'One');
    store.groups.receiveMessage(
      group,
      GroupSpace.official,
      'Two',
      by: FixtureGroups.omar,
    );
    store.groups.receiveMessage(group, GroupSpace.official, 'Three');
    await settle(tester);
    final texts = [
      for (final text in ['One', 'Two', 'Three'])
        tester.getTopLeft(find.text(text)).dy,
    ];
    expect(texts, [...texts]..sort());
    expect(find.text('Omar (fixture)'), findsOneWidget);
    await hold(tester, 'Two');
    await press(tester, find.text(l.delete));
    await press(tester, find.text(l.delete));
    await settle(tester);
    expect(find.text('Two'), findsNothing);
    expect(find.text('Three'), findsOneWidget);
  });

  testWidgets('hold a message to reply to it or report it', (tester) async {
    final store = await open(tester, page: '/messages/group/GROUP');
    await hold(tester, 'Who brings snacks?');
    expect(find.text(l.report), findsOneWidget);
    await press(tester, find.text(l.reply));
    expect(find.text(l.replyingTo('Lin (fixture)')), findsOneWidget);
    await say(tester, 'Me');
    final sent = await store.groups.messages(group, GroupSpace.official);
    expect(sent.last.replyTo, sent.first.id);
    await hold(tester, 'Me');
    expect(find.text(l.report), findsNothing, reason: 'my own words');
  });

  testWidgets('a member cannot delete what others wrote', (tester) async {
    final store = await open(tester, page: '/messages');
    await store.groups.setRole(group, 'dev-lin', GroupRole.owner);
    await store.groups.setRole(group, 'dev-me', GroupRole.member);
    await press(tester, find.text(name));
    await press(tester, side(l.groupOfficial));
    await hold(tester, 'Who brings snacks?');
    expect(find.text(l.report), findsOneWidget);
    expect(find.text(l.delete), findsNothing);
  });

  testWidgets('older messages come on request, in their place', (tester) async {
    final store = await open(tester, page: '/messages');
    for (var i = 0; i < 60; i++) {
      store.groups.receiveMessage(group, GroupSpace.official, 'm$i');
    }
    await press(tester, find.text(name));
    expect(find.text('m10'), findsOneWidget);
    expect(find.text('m9'), findsNothing);
    await press(tester, find.text(l.groupOlderMessages));
    expect(find.text('Who brings snacks?'), findsOneWidget);
    expect(find.text('m59'), findsOneWidget);
    expect(find.text(l.groupOlderMessages), findsNothing);
  });

  testWidgets('reading takes the number away, one side at a time', (
    tester,
  ) async {
    final store = await open(tester, page: '/messages/group/GROUP');
    await settle(tester);
    GroupChat chat;
    chat = (await store.groups.chats()).single;
    expect((chat.official.unread, chat.anonymous.unread), (0, 1));
    expect(
      find.descendant(of: find.byType(GroupSides), matching: find.text('1')),
      findsOneWidget,
    );
    await press(tester, side(l.navAnonymous));
    await settle(tester);
    chat = (await store.groups.chats()).single;
    expect(chat.unread, 0);
  });

  testWidgets('info: both sides are always there, and a group can be muted', (
    tester,
  ) async {
    final store = await open(tester, page: '/messages/group/GROUP/info');
    await settle(tester);
    expect(find.text(l.groupAnonymousAlways), findsOneWidget);
    expect(find.byType(Switch), findsOneWidget, reason: 'only to mute');
    await press(tester, find.byType(Switch));
    expect((await store.groups.chats()).single.muted, isTrue);
    await press(tester, find.byType(BackButton));
    await press(tester, find.byType(BackButton));
    await settle(tester);
    expect(find.byIcon(Icons.notifications_off_outlined), findsOneWidget);
  });

  testWidgets('links from before groups moved still work', (tester) async {
    await open(tester, page: '/groups/GROUP');
    expect(find.byType(GroupChatView), findsOneWidget);
    final router = GoRouter.of(tester.element(find.byType(Scaffold).last));
    for (final (old, now) in [
      ('/groups', '/messages/groups'),
      ('/groups/$group/members', '/messages/group/$group/members'),
      (
        '/groups/$group/post/p?comment=c',
        '/messages/group/$group/topics/p?comment=c',
      ),
    ]) {
      router.go(old);
      await tester.pumpAndSettle();
      expect('${router.routerDelegate.currentConfiguration.uri}', now);
    }
  });

  testWidgets('beside the list on a wide screen, and in Arabic', (
    tester,
  ) async {
    await open(
      tester,
      page: '/messages/group/GROUP',
      size: const Size(1280, 800),
      language: AppLanguage.ar,
    );
    expect(find.byType(GroupChatTile), findsOneWidget);
    expect(find.byType(GroupChatView), findsOneWidget);
    final list = tester.getCenter(find.byType(GroupChatTile)).dx;
    expect(list, greaterThan(tester.getCenter(find.byType(ChatView)).dx));
  });

  testWidgets('names are readable on their bubbles', (tester) async {
    for (final brightness in Brightness.values) {
      final theme = brightness == Brightness.dark
          ? AppTheme.dark()
          : AppTheme.light();
      late List<Color> colors;
      await tester.pumpWidget(
        MaterialApp(
          theme: theme,
          home: Builder(
            builder: (context) {
              colors = [
                for (var i = 0; i < 60; i++)
                  senderNameColor(context, (name: 'Otter $i', person: null)),
              ];
              return const SizedBox();
            },
          ),
        ),
      );
      await tester.pumpAndSettle();
      final ground = theme.colorScheme.surfaceContainerHighest
          .computeLuminance();
      expect(colors.toSet(), hasLength(6));
      for (final color in colors.toSet()) {
        final ink = color.computeLuminance();
        final (high, low) = ink > ground ? (ink, ground) : (ground, ink);
        expect(
          (high + 0.05) / (low + 0.05),
          greaterThan(4.5),
          reason: '$color',
        );
      }
    }
  });
}
