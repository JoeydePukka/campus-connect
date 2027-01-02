import 'dart:async';

import 'package:campus_connect/backend/fixtures/fixture_backend.dart';
import 'package:campus_connect/core/errors/app_failure.dart';
import 'package:campus_connect/core/localization/app_language.dart';
import 'package:campus_connect/features/authentication/presentation/choose_username_screen.dart';
import 'package:campus_connect/features/authentication/presentation/new_password_screen.dart';
import 'package:campus_connect/features/authentication/presentation/username_field.dart';
import 'package:campus_connect/features/groups/domain/groups_repository.dart';
import 'package:campus_connect/features/notifications/domain/notifications_repository.dart';
import 'package:campus_connect/features/notifications/presentation/notification_tap.dart';
import 'package:campus_connect/features/notifications/presentation/notifications_screen.dart';
import 'package:campus_connect/shared/models/person.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import 'support.dart';

const _lin = Person(id: 'dev-lin', name: 'Lin (fixture)');

AppNotification _notice(
  NotificationKind kind, {
  String id = 'tapped',
  String? comment = 'c',
}) {
  final hidden =
      kind.wireName.startsWith('alias') || kind.wireName.contains('anonymous');
  final inGroup = kind.wireName.startsWith('group');
  return AppNotification(
    id: id,
    kind: kind,
    createdAt: DateTime.now(),
    read: false,
    actor: hidden ? null : _lin,
    aliasNumber: hidden && !inGroup ? 2 : null,
    groupAlias: hidden && inGroup ? 'Falcon 4821' : null,
    groupId: 'g',
    groupName: 'Football',
    groupPostId: 'gp',
    groupCommentId: comment,
    postId: 'p',
    commentId: comment,
    conversationId: 'chat',
    aliasChatId: 'alias',
    threadId: 't',
    anonymousCommentId: comment,
  );
}

FixtureBackend _store({SessionUser? user = FixtureBackend.me}) =>
    FixtureBackend(latency: Duration.zero, signedInAs: user);

GoRouter _router(WidgetTester tester) =>
    GoRouter.of(tester.element(find.byType(Scaffold).first));

String _place(WidgetTester tester) =>
    _router(tester).routerDelegate.currentConfiguration.uri.toString();

/// What sw.js and push.js do with a tap.
Future<void> _tap(WidgetTester tester, String id) async {
  _router(tester).go('/home/notifications?open=$id');
  await tester.pumpAndSettle();
}

void main() {
  final l = strings(AppLanguage.en);

  test('every kind leads to the exact thing it is about', () {
    const expected = {
      NotificationKind.comment: '/home/post/p?comment=c',
      NotificationKind.reply: '/home/post/p?comment=c',
      NotificationKind.like: '/home/post/p',
      NotificationKind.friendPost: '/home/post/p',
      NotificationKind.friendRequest: '/profile/friends',
      NotificationKind.friendAccepted: '/profile/friends',
      NotificationKind.chatRequest: '/messages/chat',
      NotificationKind.chatAccepted: '/messages/chat',
      NotificationKind.message: '/messages/chat',
      NotificationKind.aliasRequest: '/messages/alias/alias',
      NotificationKind.aliasAccepted: '/messages/alias/alias',
      NotificationKind.aliasMessage: '/messages/alias/alias',
      NotificationKind.aliasClose: '/messages/alias/alias',
      NotificationKind.anonymousComment: '/anonymous/t?comment=c',
      NotificationKind.anonymousReply: '/anonymous/t?comment=c',
      NotificationKind.anonymousMention: '/anonymous/t?comment=c',
      NotificationKind.groupInvite: '/messages/group/g',
      NotificationKind.groupMessage: '/messages/group/g?side=official',
      NotificationKind.groupAnonymousMessage:
          '/messages/group/g?side=anonymous',
      NotificationKind.groupComment: '/messages/group/g/topics/gp?comment=c',
      NotificationKind.groupReply: '/messages/group/g/topics/gp?comment=c',
      NotificationKind.groupAnonymousComment:
          '/messages/group/g/topics/gp?comment=c',
      NotificationKind.groupAnonymousReply:
          '/messages/group/g/topics/gp?comment=c',
    };
    expect(expected.keys, unorderedEquals(NotificationKind.values));
    for (final MapEntry(key: kind, value: path) in expected.entries) {
      expect(notificationPath(_notice(kind)), path);
    }
    expect(
      notificationPath(_notice(NotificationKind.anonymousReply, comment: null)),
      '/anonymous/t',
    );
  });

  testWidgets('phone taps and the list lead to the same place', (tester) async {
    for (final kind in NotificationKind.values) {
      final store = _store()..receiveNotification(_notice(kind));
      await pumpCampusConnect(tester, backend: store);
      _router(tester).go('/profile/settings');
      await tester.pumpAndSettle();
      await _tap(tester, 'tapped');
      final byPhone = _place(tester);
      expect(byPhone, notificationPath(_notice(kind)), reason: kind.name);

      _router(tester).go('/home/notifications');
      await tester.pumpAndSettle();
      await tester.tap(find.byType(ListTile).first);
      await tester.pumpAndSettle();
      expect(_place(tester), byPhone, reason: kind.name);
    }
  });

  testWidgets('a named comment is scrolled to and marked', (tester) async {
    final store = _store();
    final feed = store.asBackend().feed;
    final post = (await feed.fetchPosts()).first.id;
    for (var i = 0; i < 40; i++) {
      await feed.addComment(post, 'Filler $i');
    }
    final target = (await feed.fetchComments(post))
        .firstWhere((c) => c.content.text == 'Filler 25');
    store.receiveNotification(
      AppNotification(
        id: 'tapped',
        kind: NotificationKind.comment,
        createdAt: DateTime.now(),
        read: false,
        actor: _lin,
        postId: post,
        commentId: target.id,
      ),
    );
    await pumpCampusConnect(tester, backend: store);
    _router(tester).go('/home/notifications?open=tapped');
    // Long enough to arrive, before the mark fades.
    for (var i = 0; i < 10; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
    expect(find.text('Filler 25').hitTestable(), findsOneWidget);
    expect(find.text('Filler 0').hitTestable(), findsNothing);
    BorderSide edge() =>
        (tester.widget<Material>(bubbleOf('Filler 25')).shape!
                as RoundedRectangleBorder)
            .side;
    expect(edge(), isNot(BorderSide.none));
    await tester.pump(const Duration(seconds: 3));
    expect(edge(), BorderSide.none);
  });

  testWidgets('an answer in a discussion is scrolled to, by alias only', (
    tester,
  ) async {
    final store = _store();
    final anonymous = store.asBackend().anonymous;
    await anonymous.createThread('Mine');
    final id = (await anonymous.fetchThreads()).first.id;
    for (var i = 0; i < 40; i++) {
      store.receiveAnswerInMyDiscussion(id, 'Answer $i');
    }
    final notice =
        (await store.asBackend().notifications.watchNotifications().first)
            .first;
    await pumpCampusConnect(tester, backend: store);
    await _tap(tester, notice.id);
    expect(find.text('Answer 39').hitTestable(), findsOneWidget);
    expect(find.textContaining('Lin'), findsNothing);
  });

  testWidgets('an answer in a group is scrolled to and marked, by alias only', (
    tester,
  ) async {
    final store = _store();
    final groups = store.groups;
    final group = (await groups.mine()).first;
    await groups.addPost(group.id, GroupSpace.anonymous, 'Mine');
    final post = (await groups.posts(group.id, GroupSpace.anonymous)).first.id;
    await pumpCampusConnect(tester, backend: store);
    // The page is already open behind another tab, without the answers.
    _router(tester).go('/groups/${group.id}/post/$post');
    await tester.pumpAndSettle();
    _router(tester).go('/home');
    await tester.pumpAndSettle();
    final answers = [
      for (var i = 0; i < 40; i++) groups.receiveComment(post, 'Answer $i'),
    ];
    final (comment, alias) = answers[25];
    store.receiveNotification(
      AppNotification(
        id: 'tapped',
        kind: NotificationKind.groupAnonymousComment,
        createdAt: DateTime.now(),
        read: false,
        groupId: group.id,
        groupName: group.name,
        groupPostId: post,
        groupCommentId: comment,
        groupAlias: alias,
      ),
    );
    _router(tester).go('/home/notifications');
    await tester.pumpAndSettle();
    expect(find.text(l.notifyGroupComment(alias!, group.name)), findsOneWidget);
    _router(tester).go('/home/notifications?open=tapped');
    for (var i = 0; i < 10; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
    expect(find.text('Answer 25').hitTestable(), findsOneWidget);
    expect(find.text('Answer 0').hitTestable(), findsNothing);
    Color? color() => tester
        .widget<Card>(
          find.ancestor(
            of: find.text('Answer 25'),
            matching: find.byType(Card),
          ),
        )
        .color;
    expect(color(), isNotNull);
    expect(find.textContaining('Lin'), findsNothing);
    await tester.pump(const Duration(seconds: 3));
    expect(color(), isNull);
  });

  testWidgets(
    'an invitation appears in Messages by itself, and opens the group',
    (tester) async {
      final store = _store();
      await pumpCampusConnect(tester, backend: store);
      await tester.tap(tab(l.navMessages));
      await tester.pumpAndSettle();
      expect(find.text('New class'), findsNothing);
      final group = store.groups.receiveInvitation('New class');
      store.receiveNotification(
        AppNotification(
          id: 'tapped',
          kind: NotificationKind.groupInvite,
          createdAt: DateTime.now(),
          read: false,
          actor: _lin,
          groupId: group,
          groupName: 'New class',
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('New class'), findsOneWidget);
      await _tap(tester, 'tapped');
      expect(_place(tester), '/messages/group/$group');
      expect(find.text('New class'), findsWidgets);
    },
  );

  testWidgets('only the tapped entry counts as read', (tester) async {
    final store = _store()
      ..receiveNotification(_notice(NotificationKind.friendRequest));
    await pumpCampusConnect(tester, backend: store);
    await _tap(tester, 'tapped');
    final unread =
        (await store.asBackend().notifications.watchNotifications().first)
            .where((n) => !n.read)
            .map((n) => n.id);
    expect(unread, ['dev-n0', 'dev-n1']);
  });

  testWidgets('gone, foreign, blocked and nonsense ids open the list', (
    tester,
  ) async {
    final store = _store()
      ..receiveNotification(_notice(NotificationKind.message, id: 'blocked'));
    await store.asBackend().safety.block(_lin.id);
    await pumpCampusConnect(tester, backend: store);
    for (final id in [
      'gone',
      'blocked',
      '%2F%2Fexample.com',
      '..%2Fx',
      'mention',
    ]) {
      _router(tester).go('/messages');
      await tester.pumpAndSettle();
      await _tap(tester, id);
      expect(_place(tester), '/home/notifications', reason: id);
      expect(find.byType(NotificationsScreen), findsOneWidget);
    }
  });

  testWidgets('a failing or silent server leads to the list', (tester) async {
    for (final answer in [
      () =>
          Future<AppNotification?>.error(const AppFailure(FailureCode.network)),
      () => Completer<AppNotification?>().future,
    ]) {
      await pumpCampusConnect(tester, notifications: _Answers(answer));
      _router(tester).go('/home/notifications?open=x');
      await tester.pump();
      await tester.pump(const Duration(seconds: 11));
      await tester.pumpAndSettle();
      expect(_place(tester), '/home/notifications');
    }
  });

  testWidgets('leaving before the answer arrives is respected', (tester) async {
    final answer = Completer<AppNotification?>();
    await pumpCampusConnect(
      tester,
      notifications: _Answers(() => answer.future),
    );
    _router(tester).go('/home/notifications?open=x');
    await tester.pump();
    await tester.pump();
    expect(find.byType(NotificationTap), findsOneWidget);
    _router(tester).go('/profile');
    await tester.pumpAndSettle();
    answer.complete(_notice(NotificationKind.message));
    await tester.pumpAndSettle();
    expect(_place(tester), '/profile');
    await tester.tap(tab(l.navHome));
    await tester.pumpAndSettle();
    expect(find.byType(NotificationsScreen), findsOneWidget);
  });

  group('comes after what must be done first:', () {
    final notice = _notice(NotificationKind.friendRequest);

    Future<void> press(WidgetTester tester, Finder what) async {
      await tester.ensureVisible(what);
      await tester.tap(what);
      await tester.pumpAndSettle();
    }

    testWidgets('signing in', (tester) async {
      final store = _store(user: null)..receiveNotification(notice);
      await pumpCampusConnect(tester, backend: store);
      await _tap(tester, notice.id);
      expect(_place(tester), startsWith('/sign-in'));
      final fields = find.byType(TextFormField);
      await tester.enterText(fields.first, 'dee@example.invalid');
      await tester.enterText(fields.last, 'long enough 1');
      await press(tester, find.widgetWithText(FilledButton, l.signIn));
      expect(_place(tester), '/profile/friends');
    });

    testWidgets('choosing a username', (tester) async {
      final store = _store(
        user: const SessionUser(
          id: 'dev-me',
          name: 'Dev Student',
          mustChooseUsername: true,
        ),
      )..receiveNotification(notice);
      await pumpCampusConnect(tester, backend: store);
      await _tap(tester, notice.id);
      expect(find.byType(ChooseUsernameScreen), findsOneWidget);
      await tester.enterText(find.byType(UsernameField), 'tapper_1');
      await tester.pump(const Duration(milliseconds: 600));
      await tester.pumpAndSettle();
      await press(tester, find.byType(FilledButton));
      expect(_place(tester), '/profile/friends');
    });

    testWidgets('choosing a new password', (tester) async {
      final store = _store()..receiveNotification(notice);
      await pumpCampusConnect(tester, backend: store);
      store.openResetLink();
      await tester.pumpAndSettle();
      await _tap(tester, notice.id);
      expect(find.byType(NewPasswordScreen), findsOneWidget);
      final fields = find.byType(TextFormField);
      await tester.enterText(fields.first, 'long enough 1');
      await tester.enterText(fields.last, 'long enough 1');
      await press(tester, find.text(l.savePassword));
      expect(_place(tester), '/profile/friends');
    });
  });
}

/// Answers taps as told.
class _Answers implements NotificationsRepository {
  _Answers(this.answer);
  final Future<AppNotification?> Function() answer;

  @override
  Future<AppNotification?> open(String id) => answer();
  @override
  Stream<List<AppNotification>> watchNotifications() => Stream.value(const []);
  @override
  Future<void> markAllRead() async {}
}
