import 'package:campus_connect/backend/fixtures/fixture_backend.dart';
import 'package:campus_connect/core/localization/app_language.dart';
import 'package:campus_connect/features/groups/domain/groups_repository.dart';
import 'package:campus_connect/features/search/domain/search_repository.dart';
import 'package:campus_connect/features/search/presentation/people_picker.dart';
import 'package:campus_connect/features/search/presentation/search_screen.dart';
import 'package:campus_connect/shared/models/person.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'support.dart';

/// Shown with marked words, so not a plain text.
Finder marked(String text) => find.textContaining(text, findRichText: true);

void main() {
  final l = strings(AppLanguage.en);

  Future<void> press(WidgetTester tester, Finder what) async {
    await tester.ensureVisible(what.first);
    await tester.pumpAndSettle();
    await tester.tap(what.first);
    await tester.pumpAndSettle();
  }

  Future<void> type(WidgetTester tester, String text) async {
    await tester.enterText(find.byType(EditableText).last, text);
    await tester.pump(const Duration(milliseconds: 400));
    await tester.pumpAndSettle();
  }

  Future<FixtureBackend> openSearch(WidgetTester tester) async {
    final backend = await pumpCampusConnect(tester);
    await press(tester, find.byTooltip(l.search));
    expect(find.byType(SearchScreen), findsOneWidget);
    return backend;
  }

  test('what counts as a query, and what is marked', () {
    expect(canSearch(''), isFalse);
    expect(canSearch('a'), isFalse);
    expect(canSearch(' @a '), isFalse);
    expect(canSearch('王'), isTrue);
    expect(canSearch('@li'), isTrue);
    expect(searchWords('  @Lin_92 FILM '), ['lin_92', 'film']);
    expect(matchesIn('João João', 'joao'), [(0, 4), (5, 9)]);
    expect(matchesIn('football', 'foot tball'), [(0, 8)]);
    expect(matchesIn('a.b', 'a.'), [(0, 2)]);
    final long = '${'word ' * 40}football at last';
    expect(excerpt(long, 'foot'), startsWith('…'));
    expect(excerpt(long, 'foot'), contains('football at last'));
    expect(excerpt('short foot', 'foot'), 'short foot');
  });

  testWidgets('waits for the typing, and asks nothing for one letter', (
    tester,
  ) async {
    final backend = await openSearch(tester);
    await tester.enterText(find.byType(EditableText), 'l');
    await tester.pump(const Duration(milliseconds: 400));
    await tester.pumpAndSettle();
    expect(find.text(l.searchTooShort), findsOneWidget);
    await tester.enterText(find.byType(EditableText), 'li');
    await tester.pump(const Duration(milliseconds: 100));
    await tester.enterText(find.byType(EditableText), 'lin');
    await tester.pump(const Duration(milliseconds: 400));
    await tester.pumpAndSettle();
    expect(backend.search.asked.map((a) => a.$2).toSet(), {'lin'});
  });

  testWidgets('finds a post, opens it, and comes back to the results', (
    tester,
  ) async {
    final backend = await pumpCampusConnect(tester);
    backend.receivePost('Lost a purple umbrella');
    await tester.pumpAndSettle();
    await press(tester, find.byTooltip(l.search));
    await type(tester, 'umbrella');
    expect(find.text(l.searchPosts), findsWidgets);
    await press(tester, marked('purple umbrella').last);
    expect(find.text(l.commentsTitle), findsOneWidget);
    await press(tester, find.byType(BackButton).last);
    expect(find.byType(SearchScreen), findsOneWidget);
    expect(marked('purple umbrella'), findsWidgets);
    // And is remembered for the next time.
    await press(tester, find.byTooltip(l.searchClear));
    expect(find.text(l.searchRecent), findsOneWidget);
    expect(find.text('umbrella'), findsOneWidget);
    await press(tester, find.byTooltip(l.searchForget('umbrella')));
    expect(find.text('umbrella'), findsNothing);
  });

  testWidgets('public groups, never private ones', (tester) async {
    await openSearch(tester);
    await type(tester, 'fixture');
    await press(tester, find.widgetWithText(ChoiceChip, l.searchGroups));
    expect(marked('Film club'), findsOneWidget);
    expect(marked('Running'), findsOneWidget);
    expect(marked('Class of 2027'), findsNothing);
    await press(tester, marked('Running'));
    expect(find.text(l.groupJoin), findsOneWidget);
  });

  testWidgets('an anonymous topic shows its alias and no person', (
    tester,
  ) async {
    final backend = await openSearch(tester);
    final group = (await backend.groups.mine()).single;
    final post = (await backend.groups.posts(
      group.id,
      GroupSpace.anonymous,
    )).single;
    await type(tester, 'slept last');
    expect(find.text(l.searchMyTopics), findsOneWidget);
    expect(marked(post.alias!), findsOneWidget);
    expect(marked('Lin'), findsNothing);
    expect(find.byIcon(Icons.theater_comedy_outlined), findsWidgets);
    await press(tester, marked('I slept last time'));
    expect(find.byType(SearchScreen), findsNothing);
    expect(marked('I slept last time'), findsWidgets);
  });

  testWidgets('asking someone to be friends changes the button', (
    tester,
  ) async {
    final backend = await openSearch(tester);
    await type(tester, 'fixture');
    await press(tester, find.widgetWithText(ChoiceChip, l.searchPeople));
    expect(find.text(l.searchHiddenNote), findsOneWidget);
    final before = find.text(l.searchAsked).evaluate().length;
    await press(tester, find.widgetWithText(FilledButton, l.searchAddFriend));
    expect(find.text(l.searchAsked).evaluate().length, before + 1);
    expect(
      (await backend.asBackend().friends.fetchFriends()).outgoing,
      hasLength(before + 1),
    );
  });

  testWidgets('blocking someone takes them out of the results', (tester) async {
    await openSearch(tester);
    await type(tester, 'amina');
    await press(tester, marked('@amina'));
    await press(tester, find.text(l.block('Amina (fixture)')));
    final confirm = find.widgetWithText(
      FilledButton,
      l.block('Amina (fixture)'),
    );
    if (confirm.evaluate().isNotEmpty) await press(tester, confirm);
    expect(marked('@amina'), findsNothing);
    expect(find.text(l.searchNothing), findsOneWidget);
  });

  testWidgets('opens from Anonymous and from Close friends, and goes back', (
    tester,
  ) async {
    await pumpCampusConnect(tester);
    await press(tester, tab(l.navAnonymous));
    await press(tester, find.byTooltip(l.search).hitTestable());
    expect(find.byType(SearchScreen), findsOneWidget);
    await press(tester, find.byType(BackButton));
    expect(find.text(l.anonymousTitle), findsOneWidget);

    await press(tester, tab(l.navProfile));
    await press(tester, find.text(l.friendsTitle));
    await press(tester, find.byTooltip(l.searchAddFriend));
    await type(tester, 'joao');
    expect(marked('João'), findsOneWidget);
    await press(tester, find.byType(BackButton).hitTestable());
    expect(find.byType(SearchScreen), findsNothing);
    expect(find.text(l.friendsTitle), findsOneWidget);
  });

  testWidgets('recent searches are not shown to the next account', (
    tester,
  ) async {
    await openSearch(tester);
    await type(tester, 'secret crush');
    await tester.testTextInput.receiveAction(TextInputAction.search);
    await tester.pumpAndSettle();
    await pumpCampusConnect(tester, keepStorage: true);
    await press(tester, find.byTooltip(l.search));
    expect(find.text('secret crush'), findsOneWidget);
    await pumpCampusConnect(
      tester,
      keepStorage: true,
      user: const SessionUser(id: 'dev-2', name: 'Two', username: 'two_2'),
    );
    await press(tester, find.byTooltip(l.search));
    expect(find.text('secret crush'), findsNothing);
  });

  testWidgets('the choice not to be found is saved', (tester) async {
    final backend = await pumpCampusConnect(tester);
    await press(tester, tab(l.navProfile));
    await press(tester, find.byTooltip(l.settingsTitle));
    await tester.scrollUntilVisible(
      find.text(l.findableTitle),
      200,
      scrollable: find.byType(Scrollable).hitTestable().first,
    );
    await press(tester, find.text(l.findableTitle));
    expect(await backend.search.findable(), isFalse);
    expect(
      tester.widget<SwitchListTile>(find.byType(SwitchListTile)).value,
      isFalse,
    );
  });

  testWidgets('people are chosen for a group without typing usernames', (
    tester,
  ) async {
    final backend = await pumpCampusConnect(tester);
    await press(tester, tab(l.navGroups));
    await press(tester, find.text('Film club (fixture)'));
    final group = (await backend.groups.mine()).single.id;
    await press(tester, find.byTooltip(l.groupMembers));
    await press(tester, find.text(l.pickPeople));
    // Somebody who is hidden from search is not offered, unless a friend.
    backend.search.hidden.addAll(['dev-joao', 'dev-amina']);
    await type(tester, 'amina');
    expect(find.text(l.searchNothing), findsOneWidget);
    await type(tester, 'joao');
    expect(marked('@joao_photos'), findsOneWidget);
    backend.search.hidden.clear();
    await type(tester, 'amin');
    await press(tester, marked('@amina'));
    await press(tester, find.text(l.pickPeopleDone(1)));
    expect(find.byType(Checkbox), findsNothing);
    // The sample groups do not know Amina; what matters is who was asked for.
    expect(
      find.text(l.groupInviteUnknown('\u2066@amina\u2069')),
      findsOneWidget,
    );
    expect(await backend.groups.invited(group), isEmpty);
  });

  testWidgets('results fit on a folded phone with large letters', (
    tester,
  ) async {
    tester.platformDispatcher.textScaleFactorTestValue = 1.6;
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    for (final language in [AppLanguage.fr, AppLanguage.ar]) {
      final l = strings(language);
      await pumpCampusConnect(
        tester,
        language: language,
        size: const Size(280, 653),
        developmentBanner: false,
      );
      await press(tester, find.byTooltip(l.search));
      await type(tester, 'fixture');
      expect(tester.takeException(), isNull);
      for (final kind in [l.searchPeople, l.searchGroups, l.searchPosts]) {
        await press(tester, find.widgetWithText(ChoiceChip, kind));
        expect(tester.takeException(), isNull);
      }
    }
  });

  testWidgets('the picker leaves out who is in already', (tester) async {
    await pumpCampusConnect(tester);
    // A page with no names of its own behind the list.
    await press(tester, tab(l.navProfile));
    final context = tester.element(find.byType(Scaffold).last);
    final chosen = pickPeople(context, withoutUsernames: {'amina'});
    await tester.pumpAndSettle();
    await type(tester, 'fixture');
    expect(marked('@amina'), findsNothing);
    await press(tester, marked('@lin_92'));
    await press(tester, marked('@joao_photos'));
    await press(tester, find.byTooltip(l.searchForget('Lin (fixture)')));
    await press(tester, find.text(l.pickPeopleDone(1)));
    expect((await chosen)!.map((p) => p.username), ['joao_photos']);
  });
}
