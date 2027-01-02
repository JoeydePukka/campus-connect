import 'package:campus_connect/backend/fixtures/fixture_backend.dart';
import 'package:campus_connect/core/errors/app_failure.dart';
import 'package:campus_connect/core/localization/app_language.dart';
import 'package:campus_connect/shared/live/live_updates.dart';
import 'package:campus_connect/shared/widgets/hold_menu.dart';
import 'package:campus_connect/shared/widgets/write_sheet.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'support.dart';

final l = strings(AppLanguage.en);

Matcher failsWith(FailureCode code) =>
    throwsA(isA<AppFailure>().having((e) => e.code, 'code', code));

/// The menu of the post or comment that shows [text].
Future<void> openMenu(WidgetTester tester, String text) async {
  final post = find.ancestor(
    of: find.text(text),
    matching: find.byType(HoldMenu),
  );
  final card = post.evaluate().isEmpty ? bubbleOf(text) : post;
  final menu = find.descendant(of: card, matching: find.byTooltip(l.more));
  await tester.ensureVisible(menu);
  await tester.pumpAndSettle();
  await tester.tap(menu);
  await tester.pumpAndSettle();
}

Future<void> tapText(WidgetTester tester, String text) async {
  await tester.tap(find.text(text).last);
  await tester.pumpAndSettle();
}

/// Opens the newest post, by its comment button.
Future<void> openPost(WidgetTester tester, int comments) async {
  await tester.tap(postButton(l.commentCount(comments)).first);
  await tester.pumpAndSettle();
}

final _field = find.descendant(
  of: find.byType(AlertDialog),
  matching: find.byType(TextField),
);

FixtureBackend _store() =>
    FixtureBackend(latency: Duration.zero, signedInAs: FixtureBackend.me);

void main() {
  testWidgets('editing changes a post in place and marks it', (tester) async {
    final store = _store();
    await store.createPost('Helo everyone');
    await pumpCampusConnect(tester, backend: store);
    expect(find.textContaining(l.edited), findsNothing);

    await openMenu(tester, 'Helo everyone');
    await tapText(tester, l.edit);
    final save = find.widgetWithText(FilledButton, l.save);
    expect(tester.widget<FilledButton>(save).onPressed, isNull);
    await tester.enterText(_field, '   ');
    await tester.pump();
    expect(tester.widget<FilledButton>(save).onPressed, isNull);
    await tester.enterText(_field, 'Hello everyone');
    await tester.pump();
    await tester.tap(save);
    await tester.pumpAndSettle();

    expect(find.byType(AlertDialog), findsNothing);
    expect(find.text('Hello everyone'), findsOneWidget);
    expect(find.text('Helo everyone'), findsNothing);
    expect(find.textContaining('· ${l.edited}'), findsOneWidget);
    expect((await store.fetchPosts()).first.content.text, 'Hello everyone');
  });

  testWidgets('after five minutes the menu says why editing is off', (
    tester,
  ) async {
    final store = _store()..editWindow = Duration.zero;
    await store.createPost('Old post');
    await pumpCampusConnect(tester, backend: store);
    await openMenu(tester, 'Old post');
    expect(find.text(l.editWindow), findsOneWidget);
    await tapText(tester, l.edit);
    expect(_field, findsNothing);
    expect(find.text(l.delete), findsOneWidget);
  });

  testWidgets('a refused edit keeps what was typed', (tester) async {
    final store = _store();
    await store.createPost('First');
    await pumpCampusConnect(tester, backend: store);
    await openMenu(tester, 'First');
    await tapText(tester, l.edit);
    await tester.enterText(_field, 'My long correction');
    await tester.pump();

    final post = (await store.fetchPosts()).first;
    await store.edit(post.content.ref, 'From my laptop');
    await tapText(tester, l.save);
    expect(find.text(l.errorEditConflict), findsOneWidget);
    expect(find.text('My long correction'), findsOneWidget);

    store.editWindow = Duration.zero;
    await tapText(tester, l.save);
    expect(find.text(l.errorEditExpired), findsOneWidget);
    expect((await store.fetchPosts()).first.content.text, 'From my laptop');
  });

  testWidgets('deleting a post asks first and leaves its page', (tester) async {
    final store = _store();
    await store.createPost('Delete me');
    final id = (await store.fetchPosts()).first.id;
    await store.addComment(id, 'A comment');
    await pumpCampusConnect(tester, backend: store);
    await openPost(tester, 1);
    expect(find.text('A comment'), findsOneWidget);

    await openMenu(tester, 'Delete me');
    await tapText(tester, l.delete);
    expect(find.text(l.deletePostScope), findsOneWidget);
    await tapText(tester, l.cancel);
    expect(find.text('Delete me'), findsOneWidget);

    await openMenu(tester, 'Delete me');
    await tapText(tester, l.delete);
    await tapText(tester, l.delete);
    expect(find.text('Delete me'), findsNothing);
    expect(find.text('A comment'), findsNothing);
    expect(
      find.byType(WriteButton),
      findsOneWidget,
      reason: 'back on the feed',
    );
    await expectLater(store.fetchPost(id), failsWith(FailureCode.gone));
  });

  testWidgets('a reported answer keeps its post, and the app says why', (
    tester,
  ) async {
    final store = _store();
    await store.createPost('Delete me');
    final id = (await store.fetchPosts()).first.id;
    await store.addComment(id, 'A comment');
    store.receiveReport((await store.fetchComments(id)).single.content.ref);
    await pumpCampusConnect(tester, backend: store);
    Future<void> delete() async {
      await openMenu(tester, 'Delete me');
      await tapText(tester, l.delete);
      await tapText(tester, l.delete);
    }

    await delete();
    expect(find.text(l.errorUnderReview), findsOneWidget);
    expect(find.text('Delete me'), findsOneWidget);
    store.resolveReports();
    await tester.pumpAndSettle(const Duration(seconds: 5));
    await delete();
    expect(find.text('Delete me'), findsNothing);
  });

  testWidgets('a deleted comment keeps its replies in place', (tester) async {
    final store = _store();
    await store.createPost('A post');
    final id = (await store.fetchPosts()).first.id;
    await store.addComment(id, 'Parent comment');
    final parent = (await store.fetchComments(id)).single;
    await store.addComment(id, 'A reply', parentId: parent.id);
    await pumpCampusConnect(tester, backend: store);
    await openPost(tester, 2);

    await openMenu(tester, 'Parent comment');
    await tapText(tester, l.delete);
    expect(find.text(l.deleteCommentScope), findsOneWidget);
    await tapText(tester, l.delete);
    // In its place, and in the quote above the answer.
    expect(find.text(l.deletedComment), findsNWidgets(2));
    expect(find.textContaining('Parent comment'), findsNothing);
    expect(find.text('A reply'), findsOneWidget);
    expect((await store.fetchPosts()).first.commentCount, 1);

    await openMenu(tester, 'A reply');
    await tapText(tester, l.delete);
    await tapText(tester, l.delete);
    expect(find.text(l.deletedComment), findsNothing);
    expect(await store.fetchMyComments(), isEmpty);
  });

  testWidgets('anonymous authors get the menu, and others only report', (
    tester,
  ) async {
    final store = _store();
    final anonymous = store.asBackend().anonymous;
    await anonymous.createThread('My secret');
    await pumpCampusConnect(tester, backend: store);
    await tester.tap(tab(l.navAnonymous));
    await tester.pumpAndSettle();

    await openMenu(tester, 'My secret');
    expect(find.text(l.report), findsNothing);
    await tapText(tester, l.delete);
    expect(find.text(l.deleteThreadScope), findsOneWidget);
    await tapText(tester, l.delete);
    expect(find.text('My secret'), findsNothing);

    final other = (await anonymous.fetchThreads()).single;
    expect(other.isMine, isFalse);
    expect(find.byTooltip(l.report), findsOneWidget);
    expect(find.byTooltip(l.more), findsNothing);
    expect(find.text(l.edit), findsNothing);
    expect(find.text(l.delete), findsNothing);
  });

  testWidgets('a post deleted while open does not stay on screen', (
    tester,
  ) async {
    final store = _store();
    await store.createPost('Short-lived');
    final post = (await store.fetchPosts()).first;
    await pumpCampusConnect(tester, backend: store);
    await openPost(tester, 0);
    expect(find.text('Short-lived'), findsOneWidget);
    await store.delete(post.content.ref);
    store.announce(LiveArea.feed);
    await tester.pumpAndSettle(const Duration(seconds: 1));
    expect(find.text('Short-lived'), findsNothing);
    expect(find.text(l.errorGone), findsOneWidget);
  });

  test('only the author can edit or delete', () async {
    final store = _store();
    final post = (await store.fetchPosts()).first;
    final comment = (await store.fetchComments(post.id)).first;
    for (final item in [post.content.ref, comment.content.ref]) {
      await expectLater(
        store.edit(item, 'hacked'),
        failsWith(FailureCode.permission),
      );
      await expectLater(store.delete(item), failsWith(FailureCode.permission));
    }
  });

  testWidgets('the dialogs fit a small phone in every language', (
    tester,
  ) async {
    for (final language in AppLanguage.values) {
      final words = strings(language);
      final store = _store();
      await store.createPost('Text');
      await pumpCampusConnect(
        tester,
        backend: store,
        language: language,
        size: const Size(320, 568),
      );
      for (final (action, shown) in [
        (words.edit, words.editWindow),
        (words.delete, words.deletePostScope),
      ]) {
        await tester.tap(find.byTooltip(words.more).first);
        await tester.pumpAndSettle();
        await tapText(tester, action);
        expect(find.text(shown), findsOneWidget, reason: language.name);
        await tapText(tester, words.cancel);
      }
    }
  });
}
