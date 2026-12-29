import 'package:campus_connect/backend/fixtures/fixture_backend.dart';
import 'package:campus_connect/core/localization/app_language.dart';
import 'package:campus_connect/features/notifications/domain/notifications_repository.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart' show BackButtonIcon;

import 'support.dart';

void main() {
  final l = strings(AppLanguage.en);

  Future<void> open(WidgetTester tester, [AppLanguage? language]) async {
    await tester.tap(
      find.byTooltip(strings(language ?? AppLanguage.en).notificationsTitle),
    );
    await tester.pumpAndSettle();
  }

  testWidgets('the bell counts unread, and opening the page clears it', (
    tester,
  ) async {
    await pumpCampusConnect(tester);
    final bell = find.byTooltip(l.notificationsTitle);
    expect(find.descendant(of: bell, matching: find.text('2')), findsOneWidget);

    await open(tester);
    // What was new stays bold while the page is open.
    final fresh = tester.widget<Text>(
      find.text(l.notifyMessage('João (fixture)')),
    );
    expect(fresh.style?.fontWeight, FontWeight.bold);
    final old = tester.widget<Text>(find.text(l.notifyReply('Lin (fixture)')));
    expect(old.style, isNull);

    await tester.tap(find.byType(BackButtonIcon));
    await tester.pumpAndSettle();
    expect(find.descendant(of: bell, matching: find.text('2')), findsNothing);
  });

  testWidgets('tapping goes to what happened', (tester) async {
    await pumpCampusConnect(tester);
    await open(tester);
    await tester.tap(find.text(l.friendRequestFrom('Amina (fixture)')));
    await tester.pumpAndSettle();
    expect(find.text(l.friendsIncoming), findsOneWidget);
  });

  testWidgets('a message notification opens the chat', (tester) async {
    await pumpCampusConnect(tester);
    await open(tester);
    await tester.tap(find.text(l.notifyMessage('João (fixture)')));
    await tester.pumpAndSettle();
    expect(find.text(l.messageHint), findsOneWidget);
  });

  testWidgets('a reply notification opens the post', (tester) async {
    await pumpCampusConnect(tester);
    await open(tester);
    await tester.tap(find.text(l.notifyReply('Lin (fixture)')));
    await tester.pumpAndSettle();
    expect(find.text(l.reply), findsWidgets);
  });

  test('blocked students disappear from notifications', () async {
    final backend = FixtureBackend(
      latency: Duration.zero,
      signedInAs: FixtureBackend.me,
    ).asBackend();
    await backend.safety.block('dev-amina');
    final items = await backend.notifications.watchNotifications().first;
    expect(items.map((n) => n.actor?.id), isNot(contains('dev-amina')));
    expect(items, hasLength(2));
  });

  testWidgets(
    'an answer in an anonymous discussion rings the bell and opens it',
    (tester) async {
      final store = FixtureBackend(
        latency: Duration.zero,
        signedInAs: FixtureBackend.me,
      );
      await pumpCampusConnect(tester, backend: store);
      final backend = store.asBackend();
      await tester.runAsync(
        () => backend.anonymous.createThread('Who else reads a lot?'),
      );
      final id = (await tester.runAsync(backend.anonymous.fetchThreads))!
          .first
          .id;
      store
        ..receiveAnswerInMyDiscussion(id, 'I do')
        ..receiveAnswerInMyDiscussion(id, 'Every evening');
      await tester.pumpAndSettle();
      expect(
        find.descendant(
          of: find.byTooltip(l.notificationsTitle),
          matching: find.text('3'),
        ),
        findsOneWidget,
      );

      await open(tester);
      // Only the alias, never the name behind it.
      await tester.tap(find.text(l.notifyComment('USX1')));
      await tester.pumpAndSettle();
      expect(find.text('Every evening'), findsOneWidget);
      expect(find.text('Lin (fixture)'), findsNothing);
    },
  );

  test('an unknown kind from a newer server is skipped, not a crash', () {
    expect(NotificationKind.tryParse('something_new'), isNull);
    for (final kind in NotificationKind.values) {
      expect(NotificationKind.tryParse(kind.wireName), kind);
    }
  });

  testWidgets('fits a small phone in every language', (tester) async {
    for (final language in AppLanguage.values) {
      await pumpCampusConnect(
        tester,
        language: language,
        size: const Size(320, 568),
      );
      await open(tester, language);
      expect(
        find.text(strings(language).notifyMessage('João (fixture)')),
        findsOneWidget,
        reason: language.name,
      );
    }
  });
}
