import 'dart:io';

import 'package:campus_connect/backend/fixtures/fixture_backend.dart';
import 'package:campus_connect/core/localization/app_language.dart';
import 'package:campus_connect/features/profile/domain/profile_repository.dart';
import 'package:campus_connect/l10n/generated/app_localizations.dart';
import 'package:campus_connect/shared/models/person.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support.dart';

void main() {
  final l = strings(AppLanguage.en);

  FixtureBackend backendFor(SessionUser user) =>
      FixtureBackend(latency: Duration.zero, signedInAs: user);
  // Keeps "newest first" checks independent of the clock's resolution.
  Future<void> tick() => Future<void>.delayed(const Duration(milliseconds: 5));

  group('repository contract on fixtures', () {
    test('a new student has no activity at all', () async {
      final backend = backendFor(FixtureBackend.me);
      expect(await backend.fetchMyPosts(), isEmpty);
      expect(await backend.fetchMyComments(), isEmpty);
      expect(await backend.fetchMyAnonymousActivity(), isEmpty);
    });

    test('own posts and comments are listed, newest first', () async {
      final backend = backendFor(FixtureBackend.me);
      final target = (await backend.fetchPosts()).first;
      await backend.createPost('First of mine');
      await tick();
      await backend.createPost('Second of mine');
      await backend.addComment(target.id, 'My comment');
      await tick();
      await backend.addComment(target.id, 'My reply', parentId: 'dev-c0');

      final posts = await backend.fetchMyPosts();
      expect(posts.map((p) => p.content.text), [
        'Second of mine',
        'First of mine',
      ]);
      expect(posts.every((p) => p.author.id == FixtureBackend.me.id), isTrue);

      final comments = await backend.fetchMyComments();
      expect(comments.map((c) => c.content.text), ['My reply', 'My comment']);
      expect(comments.every((c) => c.postId == target.id), isTrue);
      expect(comments.first.postPreview, target.content.text);
    });

    test('own anonymous threads and comments are listed', () async {
      final backend = backendFor(FixtureBackend.me).asBackend();
      final seeded = (await backend.anonymous.fetchThreads()).single;
      await backend.anonymous.createThread('Started by me');
      await tick();
      await backend.anonymous.addComment(seeded.id, 'Joined by me');

      final mine = await backend.profiles.fetchMyAnonymousActivity();
      expect(mine.map((a) => (a.kind, a.content.text)), [
        (AnonymousActivityKind.comment, 'Joined by me'),
        (AnonymousActivityKind.thread, 'Started by me'),
      ]);
      expect(mine.first.threadId, seeded.id);
      expect(mine.first.threadPreview, seeded.content.text);
      expect(mine.last.threadPreview, 'Started by me');
    });

    test('commenting in a thread you started lists the comment too', () async {
      final backend = backendFor(FixtureBackend.me).asBackend();
      await backend.anonymous.createThread('Mine');
      final id = (await backend.anonymous.fetchThreads()).first.id;
      await tick();
      await backend.anonymous.addComment(id, 'Follow-up');
      final mine = await backend.profiles.fetchMyAnonymousActivity();
      expect(mine.map((a) => a.kind), [
        AnonymousActivityKind.comment,
        AnonymousActivityKind.thread,
      ]);
    });

    test('another student gets only their own anonymous history', () async {
      // Amina is alias 1 in the seeded thread; the signed-in student is not
      // part of it.
      final amina = backendFor(
        const SessionUser(id: 'dev-amina', name: 'Amina (fixture)'),
      );
      final herAnonymous = await amina.fetchMyAnonymousActivity();
      expect(herAnonymous, hasLength(1));
      expect(herAnonymous.single.kind, AnonymousActivityKind.comment);

      final me = backendFor(FixtureBackend.me);
      expect(await me.fetchMyAnonymousActivity(), isEmpty);

      // Joao started the seeded thread. Neither of them can see it as theirs
      // unless the account matches.
      final joao = backendFor(
        const SessionUser(id: 'dev-joao', name: 'João (fixture)'),
      );
      final his = await joao.fetchMyAnonymousActivity();
      expect(his.single.kind, AnonymousActivityKind.thread);
      expect(his.single.content.text, isNot(herAnonymous.single.content.text));
    });

    test('a new thread by one student never shows for another', () async {
      final store = backendFor(FixtureBackend.me).asBackend();
      await store.anonymous.createThread('Only mine');
      expect(await store.profiles.fetchMyAnonymousActivity(), hasLength(1));
      final amina = backendFor(
        const SessionUser(id: 'dev-amina', name: 'Amina (fixture)'),
      );
      expect(
        (await amina.fetchMyAnonymousActivity()).map((a) => a.content.text),
        isNot(contains('Only mine')),
      );
    });

    test('comments under a post by a blocked student are hidden', () async {
      final backend = backendFor(FixtureBackend.me);
      final target = (await backend.fetchPosts()).first; // by Lin
      await backend.addComment(target.id, 'Hello Lin');
      expect(await backend.fetchMyComments(), hasLength(1));
      await backend.block(target.author.id);
      expect(await backend.fetchMyComments(), isEmpty);
    });
  });

  group('privacy boundaries in the code', () {
    String read(String path) => File(path).readAsStringSync();

    test('no repository method takes a user id for activity', () {
      final source = read(
        'lib/features/profile/domain/profile_repository.dart',
      );
      for (final name in [
        'fetchMyPosts',
        'fetchMyComments',
        'fetchMyAnonymousActivity',
      ]) {
        expect(source, contains('$name();'), reason: name);
      }
    });

    test('public anonymous models gain no identity fields', () {
      final source = read(
        'lib/features/anonymous/domain/anonymous_repository.dart',
      );
      expect(source, isNot(matches(RegExp('userId|authorId|accountId|email'))));
      final activity = read(
        'lib/features/profile/domain/profile_repository.dart',
      );
      final model = activity.substring(
        activity.indexOf('class MyAnonymousActivity'),
        activity.indexOf('abstract interface class ProfileRepository'),
      );
      expect(model, isNot(matches(RegExp('userId|authorId|alias|email'))));
    });

    test('the live call sends no parameters and nothing reads the mapping', () {
      final source = read('lib/backend/supabase/supabase_backend.dart');
      expect(source, contains("rpc<List<dynamic>>('my_anonymous_activity')"));
      expect(source, isNot(contains('anonymous_participants')));
    });

    test('the migration is caller-only and authenticated-only', () {
      final sql = read(
        'supabase/migrations/20261229000004_my_anonymous_activity.sql',
      );
      expect(sql, contains('function public.my_anonymous_activity()'));
      expect(sql, contains('security definer set search_path = \'\''));
      expect(sql, contains('auth.uid()'));
      expect(
        sql,
        contains(
          'grant execute on function public.my_anonymous_activity() '
          'to authenticated;',
        ),
      );
      expect(sql, isNot(contains('to authenticated,')));
      expect(sql, isNot(matches(RegExp('grant execute[^;]*service_role'))));
      expect(sql, isNot(contains('to anon')));
      expect(sql, isNot(contains('to public')));
    });
  });

  group('screens', () {
    Future<void> openActivity(WidgetTester tester, AppLocalizations l) async {
      await tester.tap(tab(l.navProfile));
      await tester.pumpAndSettle();
      await tester.ensureVisible(find.text(l.activityTitle));
      await tester.pumpAndSettle();
      await tester.tap(find.text(l.activityTitle));
      await tester.pumpAndSettle();
    }

    testWidgets('profile is a dashboard with clear navigation', (tester) async {
      await pumpCampusConnect(tester);
      await tester.tap(tab(l.navProfile));
      await tester.pumpAndSettle();
      expect(find.text('Dev Student'), findsOneWidget);
      expect(find.text(l.bio), findsOneWidget);
      expect(find.text(l.editBio), findsOneWidget);
      expect(find.text(l.activityTitle), findsOneWidget);
      expect(find.text(l.friendsTitle), findsOneWidget);

      await tester.tap(find.byTooltip(l.settingsTitle));
      await tester.pumpAndSettle();
      expect(find.text(l.chooseLanguageHint), findsOneWidget);
    });

    testWidgets('the activity button opens the private activity area', (
      tester,
    ) async {
      await pumpCampusConnect(tester);
      await openActivity(tester, l);
      expect(find.text(l.activityPosts), findsOneWidget);
      expect(find.text(l.activityPostsEmpty), findsOneWidget);
      expect(find.text(l.activityCommentsEmpty), findsOneWidget);
      await tester.scrollUntilVisible(
        find.text(l.activityAnonymousEmpty),
        200,
        scrollable: find.byType(Scrollable).first,
      );
      expect(find.text(l.activityAnonymousPrivate), findsOneWidget);
    });

    testWidgets('own post and comment open their post', (tester) async {
      final backend = await pumpCampusConnect(tester);
      final target = (await backend.fetchPosts()).first;
      await backend.createPost('A post I wrote');
      await backend.addComment(target.id, 'A comment I wrote');
      await openActivity(tester, l);

      expect(find.text('A post I wrote'), findsOneWidget);
      expect(find.text('A comment I wrote'), findsOneWidget);
      await tester.tap(find.text('A comment I wrote'));
      await tester.pumpAndSettle();
      expect(find.text(l.activityTitle), findsNothing);
      expect(find.text(l.reply), findsWidgets);
    });

    testWidgets('own anonymous activity links to its thread', (tester) async {
      final backend = await pumpCampusConnect(tester);
      await backend.asBackend().anonymous.createThread('My secret thread');
      await openActivity(tester, l);
      await tester.scrollUntilVisible(
        find.text('My secret thread'),
        200,
        scrollable: find.byType(Scrollable).first,
      );
      expect(find.text(l.activityAnonymousThread), findsOneWidget);
      await tester.tap(find.text('My secret thread'));
      await tester.pumpAndSettle();
      expect(find.text(l.activityTitle), findsNothing);
      expect(find.text('My secret thread'), findsWidgets);
    });

    testWidgets('the anonymous page itself shows no personal history', (
      tester,
    ) async {
      final backend = await pumpCampusConnect(tester);
      await backend.asBackend().anonymous.createThread('Visible thread');
      await tester.tap(tab(l.navAnonymous));
      await tester.pumpAndSettle();
      expect(find.text(l.activityAnonymousThread), findsNothing);
      expect(find.text(l.activityAnonymous), findsNothing);
    });

    for (final language in AppLanguage.values) {
      testWidgets('activity fits a 320px phone in ${language.name}', (
        tester,
      ) async {
        final text = strings(language);
        final backend = await pumpCampusConnect(
          tester,
          language: language,
          size: const Size(320, 568),
        );
        await backend.createPost('A post I wrote');
        await backend.asBackend().anonymous.createThread('My thread');
        await openActivity(tester, text);
        expect(find.text(text.activityPosts), findsOneWidget);
        await tester.scrollUntilVisible(
          find.text(text.activityAnonymousPrivate),
          200,
          scrollable: find.byType(Scrollable).first,
        );
        expect(
          Directionality.of(
            tester.element(find.text(text.activityAnonymousPrivate)),
          ),
          language == AppLanguage.ar ? TextDirection.rtl : TextDirection.ltr,
        );
      });
    }
  });
}
