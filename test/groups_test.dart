import 'package:campus_connect/backend/fixtures/fixture_backend.dart';
import 'package:campus_connect/backend/fixtures/fixture_groups.dart';
import 'package:campus_connect/core/localization/app_language.dart';
import 'package:campus_connect/features/groups/domain/groups_repository.dart';
import 'package:campus_connect/features/groups/presentation/group_content.dart';
import 'package:campus_connect/features/profile/presentation/person_picture.dart';
import 'package:campus_connect/shared/widgets/composer.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'support.dart';

void main() {
  final l = strings(AppLanguage.en);

  Future<FixtureBackend> openGroups(WidgetTester tester) async {
    final backend = await pumpCampusConnect(tester);
    await tester.tap(tab(l.navMessages));
    await tester.pumpAndSettle();
    return backend;
  }

  Future<void> press(WidgetTester tester, Finder what) async {
    await tester.ensureVisible(what.last);
    await tester.pumpAndSettle();
    await tester.tap(what.last);
    await tester.pumpAndSettle();
  }

  /// The topics of the group the reader is in.
  Future<FixtureBackend> openTopics(WidgetTester tester) async {
    final backend = await openGroups(tester);
    await press(tester, find.text('Film club (fixture)'));
    await press(tester, find.byTooltip(l.groupTopics));
    return backend;
  }

  Future<void> create(WidgetTester tester) async {
    await press(tester, find.byTooltip(l.messagesAdd));
    await press(tester, find.text(l.groupCreate));
  }

  Future<void> write(WidgetTester tester, String text) async {
    await tester.enterText(
      find.descendant(
        of: find.byType(Composer),
        matching: find.byType(EditableText),
      ),
      text,
    );
    await tester.pumpAndSettle();
  }

  testWidgets('names on one side, aliases on the other, never mixed', (
    tester,
  ) async {
    final backend = await openTopics(tester);
    expect(find.text('Film on Friday at 7'), findsOneWidget);
    expect(find.textContaining('@lin'), findsOneWidget);
    expect(find.text('I slept last time'), findsNothing);

    await press(tester, find.text(l.navAnonymous));
    expect(find.text('I slept last time'), findsOneWidget);
    expect(find.text('Film on Friday at 7'), findsNothing);
    expect(find.textContaining('lin'), findsNothing);
    expect(find.textContaining('Lin'), findsNothing);
    expect(find.byType(PersonPicture), findsNothing);
    expect(find.textContaining(l.groupAliasLater), findsOneWidget);

    await openWriteSheet(tester);
    await write(tester, 'Secret opinion');
    await tester.tap(find.byTooltip(l.publish).hitTestable());
    await tester.pumpAndSettle();
    expect(find.text('Secret opinion'), findsOneWidget);
    final group = (await backend.groups.mine()).single.id;
    final alias = (await backend.groups.myAlias(group))!;
    expect(find.textContaining(l.groupAliasToday(alias)), findsOneWidget);
    final posts = await backend.groups.posts(group, GroupSpace.anonymous);
    expect(posts.first.author, isNull);
    await press(tester, find.text(l.groupOfficial));
    expect(find.text('Secret opinion'), findsNothing);
  });

  testWidgets('a draft stays on the side it was written for', (tester) async {
    await openTopics(tester);
    await press(tester, find.text(l.navAnonymous));
    await openWriteSheet(tester);
    await write(tester, 'Not finished');
    Navigator.of(tester.element(find.byType(Composer))).pop();
    await tester.pumpAndSettle();
    await press(tester, find.text(l.groupOfficial));
    await openWriteSheet(tester);
    expect(find.text('Not finished'), findsNothing);
    expect(
      find.text(l.groupHintOfficial('\u2066@dev_student\u2069')),
      findsOneWidget,
    );
  });

  testWidgets('after midnight new words get a new name, old ones keep theirs', (
    tester,
  ) async {
    final backend = await openTopics(tester);
    await press(tester, find.text(l.navAnonymous));
    Future<void> post(String text) async {
      await openWriteSheet(tester);
      await write(tester, text);
      await tester.tap(find.byTooltip(l.publish).hitTestable());
      await tester.pumpAndSettle();
    }

    List<String?> shown() => [
      for (final a in tester.widgetList<GroupAuthor>(find.byType(GroupAuthor)))
        a.alias,
    ];
    await post('Before midnight');
    final before = shown();
    expect(find.textContaining(l.groupAliasToday(before[0]!)), findsOneWidget);
    backend.groups.nextDay();
    // Returning to the app is enough; nothing waits for midnight.
    for (final state in [
      AppLifecycleState.inactive,
      AppLifecycleState.hidden,
      AppLifecycleState.inactive,
      AppLifecycleState.resumed,
    ]) {
      tester.binding.handleAppLifecycleStateChanged(state);
    }
    await tester.pumpAndSettle();
    expect(shown(), before);
    expect(find.textContaining(l.groupAliasLater), findsOneWidget);
    await post('After midnight');
    expect(shown().skip(1), before);
    expect(before, isNot(contains(shown().first)));
  });

  testWidgets('comments, replies and removing', (tester) async {
    await openTopics(tester);
    await press(tester, find.text(l.navAnonymous));
    await press(tester, postButton(l.commentCount(0)));
    await write(tester, 'Me too');
    await tester.tap(find.byTooltip(l.send));
    await tester.pumpAndSettle();
    expect(find.text('Me too'), findsOneWidget);
    await press(tester, find.byTooltip(l.reply));
    await write(tester, 'And again');
    await tester.tap(find.byTooltip(l.send));
    await tester.pumpAndSettle();
    expect(find.textContaining('Replying to Falcon'), findsOneWidget);
    await press(tester, find.byTooltip(l.more).at(1));
    await press(tester, find.text(l.delete));
    await press(tester, find.text(l.delete));
    expect(find.textContaining(l.deletedComment), findsWidgets);
  });

  testWidgets('without permission only public groups can be created', (
    tester,
  ) async {
    final backend = await openGroups(tester);
    await create(tester);
    expect(find.text(l.groupRestrictedNeedsPermission), findsOneWidget);
    await tester.enterText(find.byType(TextField).first, '2024 Class');
    await press(tester, find.text(l.groupRestricted));
    await press(tester, find.text(l.save));
    final group = (await backend.groups.mine()).last;
    expect((group.name, group.restricted), ('2024 Class', false));
  });

  testWidgets('create an invitation-only group and invite by username', (
    tester,
  ) async {
    final backend = await openGroups(tester);
    backend.groups.restrictedAllowed = true;
    await create(tester);
    await tester.enterText(find.byType(TextField).first, 'Lab partners');
    await press(tester, find.text(l.groupRestricted));
    await press(tester, find.text(l.save));
    final group = (await backend.groups.mine()).last;
    expect((group.name, group.restricted), ('Lab partners', true));

    await press(tester, find.byTooltip(l.groupInfo));
    await press(tester, find.text(l.groupMembers));
    await tester.enterText(find.byType(TextField).last, '@omar, nobody');
    await press(tester, find.text(l.groupInviteSend));
    expect((await backend.groups.invited(group.id)).single, FixtureGroups.omar);
    expect(find.textContaining('@nobody'), findsOneWidget);
    expect(find.text('nobody'), findsOneWidget, reason: 'left to correct');
    await press(tester, find.text(l.groupWithdraw));
    expect(await backend.groups.invited(group.id), isEmpty);
  });

  testWidgets('accept an invitation, join an open group, leave', (
    tester,
  ) async {
    final backend = await openGroups(tester);
    expect(find.text('Class of 2027 (fixture)'), findsOneWidget);
    await press(tester, find.text('Class of 2027 (fixture)'));
    await press(tester, find.text(l.accept));
    expect((await backend.groups.mine()).length, 2);
    expect(find.text(l.emptyMessages), findsOneWidget, reason: 'the chat');
    await press(tester, find.byType(BackButton));

    await press(tester, find.byTooltip(l.messagesAdd));
    await press(tester, find.text(l.groupsFind));
    await press(tester, find.text('Running (fixture)'));
    await press(tester, find.text(l.groupJoin));
    expect((await backend.groups.mine()).length, 3);
    await press(tester, find.byTooltip(l.groupInfo));
    await press(tester, find.text(l.groupLeave));
    await press(tester, find.text(l.groupLeave));
    expect((await backend.groups.mine()).length, 2);
  });
}
