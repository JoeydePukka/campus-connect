import 'package:campus_connect/backend/backend_providers.dart';
import 'package:campus_connect/backend/fixtures/fixture_backend.dart';
import 'package:campus_connect/core/errors/app_failure.dart';
import 'package:campus_connect/core/localization/app_language.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support.dart';

Matcher get _denied => throwsA(
  isA<AppFailure>().having((e) => e.code, 'code', FailureCode.permission),
);

Backend _backend() => FixtureBackend(
  latency: Duration.zero,
  signedInAs: FixtureBackend.me,
).asBackend();

void main() {
  group('friend request rules (fixtures)', () {
    test('starts with one incoming request and one friend', () async {
      final overview = await _backend().friends.fetchFriends();
      expect(overview.incoming.map((r) => r.person.id), ['dev-amina']);
      expect(overview.outgoing, isEmpty);
      expect(overview.friends.map((f) => f.person.id), ['dev-joao']);
    });

    test(
      'sending creates one outgoing request, and repeating is harmless',
      () async {
        final friends = _backend().friends;
        await friends.sendRequest('dev-lin');
        await friends.sendRequest('dev-lin');
        final overview = await friends.fetchFriends();
        expect(overview.outgoing.map((r) => r.person.id), ['dev-lin']);
        // Asking someone who is already a friend changes nothing.
        await friends.sendRequest('dev-joao');
        expect((await friends.fetchFriends()).friends, hasLength(1));
      },
    );

    test(
      'cannot ask yourself, an unknown campus or a blocked student',
      () async {
        final backend = _backend();
        await expectLater(backend.friends.sendRequest('dev-me'), _denied);
        await expectLater(backend.friends.sendRequest('other-campus'), _denied);
        await backend.safety.block('dev-lin');
        await expectLater(backend.friends.sendRequest('dev-lin'), _denied);
      },
    );

    test('a request from the other student makes a friendship', () async {
      final friends = _backend().friends;
      await friends.sendRequest('dev-amina');
      final overview = await friends.fetchFriends();
      expect(overview.incoming, isEmpty);
      expect(overview.outgoing, isEmpty);
      expect(
        overview.friends.map((f) => f.person.id),
        containsAll(['dev-amina', 'dev-joao']),
      );
    });

    test(
      'accept moves a request to friends, and accepting twice is harmless',
      () async {
        final friends = _backend().friends;
        final id = (await friends.fetchFriends()).incoming.single.id;
        await friends.acceptRequest(id);
        await friends.acceptRequest(id);
        final overview = await friends.fetchFriends();
        expect(overview.incoming, isEmpty);
        expect(overview.friends, hasLength(2));
      },
    );

    test('decline removes the request, and it can be sent again', () async {
      final friends = _backend().friends;
      final id = (await friends.fetchFriends()).incoming.single.id;
      await friends.declineRequest(id);
      expect((await friends.fetchFriends()).incoming, isEmpty);
      await expectLater(friends.declineRequest(id), _denied);
      await friends.sendRequest('dev-amina');
      expect((await friends.fetchFriends()).outgoing, hasLength(1));
    });

    test('cancel removes an outgoing request', () async {
      final friends = _backend().friends;
      await friends.sendRequest('dev-lin');
      final id = (await friends.fetchFriends()).outgoing.single.id;
      await friends.cancelRequest(id);
      expect((await friends.fetchFriends()).outgoing, isEmpty);
    });

    test('actions only work in the right direction', () async {
      final friends = _backend().friends;
      await friends.sendRequest('dev-lin');
      final overview = await friends.fetchFriends();
      final incoming = overview.incoming.single.id;
      final outgoing = overview.outgoing.single.id;
      final friend = overview.friends.single.id;
      await expectLater(friends.acceptRequest(outgoing), _denied);
      await expectLater(friends.declineRequest(outgoing), _denied);
      await expectLater(friends.cancelRequest(incoming), _denied);
      await expectLater(friends.cancelRequest(friend), _denied);
      await expectLater(friends.declineRequest(friend), _denied);
      await expectLater(friends.acceptRequest('nobody-s-request'), _denied);
      await expectLater(friends.cancelRequest('nobody-s-request'), _denied);
    });

    test('blocking hides requests and friends, and stops accepting', () async {
      final backend = _backend();
      final id = (await backend.friends.fetchFriends()).incoming.single.id;
      await backend.safety.block('dev-amina');
      await backend.safety.block('dev-joao');
      final overview = await backend.friends.fetchFriends();
      expect(overview.isEmpty, isTrue);
      await expectLater(backend.friends.acceptRequest(id), _denied);
    });
  });

  group('friends screen', () {
    testWidgets('accept an incoming request from the Friends screen', (
      tester,
    ) async {
      await pumpCampusConnect(tester);
      final l = strings(AppLanguage.en);
      await tester.tap(find.text(l.navProfile));
      await tester.pumpAndSettle();
      await tester.tap(find.text(l.friendsTitle));
      await tester.pumpAndSettle();

      expect(find.text(l.friendsIncoming), findsOneWidget);
      expect(find.text(l.friendsAccepted), findsOneWidget);
      expect(find.text(l.friendsOutgoing), findsNothing);
      expect(find.text(l.friendRequestFrom('Amina (fixture)')), findsOneWidget);

      await tester.tap(find.text(l.accept));
      await tester.pumpAndSettle();
      expect(find.text(l.friendsIncoming), findsNothing);
      expect(find.text('Amina (fixture)'), findsOneWidget);
      expect(find.text('João (fixture)'), findsOneWidget);
    });

    testWidgets('decline removes the request', (tester) async {
      await pumpCampusConnect(tester);
      final l = strings(AppLanguage.en);
      await tester.tap(find.text(l.navProfile));
      await tester.pumpAndSettle();
      await tester.tap(find.text(l.friendsTitle));
      await tester.pumpAndSettle();
      await tester.tap(find.text(l.decline));
      await tester.pumpAndSettle();
      expect(find.text(l.friendsIncoming), findsNothing);
      expect(find.text('Amina (fixture)'), findsNothing);
    });

    testWidgets('send from a post, see it as sent, then cancel it', (
      tester,
    ) async {
      await pumpCampusConnect(tester);
      final l = strings(AppLanguage.en);
      // The first post is written by Lin.
      await tester.tap(find.text('Lin (fixture)').first);
      await tester.pumpAndSettle();
      await tester.tap(find.text(l.addFriend));
      await tester.pumpAndSettle();
      expect(find.text(l.friendRequestSent('Lin (fixture)')), findsOneWidget);

      await tester.tap(find.text(l.navProfile));
      await tester.pumpAndSettle();
      await tester.tap(find.text(l.friendsTitle));
      await tester.pumpAndSettle();
      expect(find.text(l.friendsOutgoing), findsOneWidget);
      expect(find.text(l.requestPending('Lin (fixture)')), findsOneWidget);

      await tester.tap(find.text(l.cancelRequest));
      await tester.pumpAndSettle();
      expect(find.text(l.friendsOutgoing), findsNothing);
    });

    for (final size in [const Size(320, 568), const Size(1440, 900)]) {
      for (final language in [AppLanguage.ar, AppLanguage.pt]) {
        testWidgets('fits at ${size.width.toInt()} wide in ${language.name}', (
          tester,
        ) async {
          await pumpCampusConnect(tester, language: language, size: size);
          final l = strings(language);
          await tester.tap(find.text(l.navProfile).last);
          await tester.pumpAndSettle();
          await tester.ensureVisible(find.text(l.friendsTitle));
          await tester.pumpAndSettle();
          await tester.tap(find.text(l.friendsTitle));
          await tester.pumpAndSettle();
          expect(find.text(l.friendsIncoming), findsOneWidget);
        });
      }
    }
  });
}
