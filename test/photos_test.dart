import 'dart:async';
import 'dart:convert';

import 'package:campus_connect/backend/fixtures/fixture_backend.dart';
import 'package:campus_connect/core/errors/app_failure.dart';
import 'package:campus_connect/core/localization/app_language.dart';
import 'package:campus_connect/shared/widgets/write_sheet.dart';
import 'package:campus_connect/features/campus_feed/presentation/post_card.dart';
import 'package:campus_connect/features/photos/domain/photos.dart';
import 'package:campus_connect/features/photos/presentation/photo_grid.dart';
import 'package:campus_connect/features/translation/presentation/translatable_text.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'support.dart';

final _picture = base64Decode(
  'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mNk+M9QDwADhgGAWjR9awAAAABJRU5ErkJggg==',
);

class _Gallery implements PhotoDevice {
  List<Uint8List?> next = [_picture];
  final asked = <({bool camera, int max})>[];

  @override
  bool get isSupported => true;
  @override
  Future<List<Uint8List?>> pickAvatar() async => const [];
  @override
  Future<List<Uint8List?>> pick({
    required bool camera,
    required int max,
  }) async {
    asked.add((camera: camera, max: max));
    return next;
  }
}

class _Server extends FixtureBackend {
  _Server() : super(latency: Duration.zero, signedInAs: FixtureBackend.me);
  AppFailure? refuses;
  Completer<void>? waits;
  bool failsPosting = false;

  @override
  Future<void> createPost(String body, {List<String> photos = const []}) {
    if (failsPosting) throw const AppFailure(FailureCode.network);
    return super.createPost(body, photos: photos);
  }

  @override
  Future<String> upload(Uint8List jpeg) async {
    await waits?.future;
    if (refuses case final failure?) throw failure;
    return super.upload(jpeg);
  }
}

void main() {
  final l = strings(AppLanguage.en);
  final add = find.byTooltip(l.addPhotos(maxPhotos));

  Future<void> choose(WidgetTester tester) async {
    await tester.tap(add);
    await tester.pumpAndSettle();
    // A menu on phones, straight to the files on a computer.
    if (find.text(l.choosePhotos).evaluate().isNotEmpty) {
      await tester.tap(find.text(l.choosePhotos));
      await tester.pumpAndSettle();
    }
  }

  Future<void> write(WidgetTester tester, String text, String label) async {
    await tester.enterText(find.byType(TextField), text);
    await tester.pump();
    await tester.tap(find.byTooltip(label));
    await tester.pumpAndSettle();
  }

  PhotoGrid gridOf(WidgetTester tester) =>
      tester.widget<PhotoGrid>(find.byType(PhotoGrid).first);

  testWidgets('add two, remove one, publish, and open it full screen', (
    tester,
  ) async {
    final gallery = _Gallery()..next = [_picture, _picture];
    await pumpCampusConnect(tester, camera: gallery);
    await openWriteSheet(tester);
    await choose(tester);
    expect(find.byTooltip(l.removePhoto), findsNWidgets(2));
    expect(find.text(l.photoNotice), findsOneWidget);
    await tester.tap(find.byTooltip(l.removePhoto).first);
    await tester.pumpAndSettle();

    await write(tester, 'With a photo', l.publish);
    expect(find.byTooltip(l.removePhoto), findsNothing, reason: 'sent');
    expect(gridOf(tester).photos, hasLength(1));
    await tester.tap(find.bySemanticsLabel(l.photoNumber(1, 1)));
    await tester.pumpAndSettle();
    expect(find.byType(InteractiveViewer), findsOneWidget);
  });

  testWidgets('phones offer the camera, and four is the most', (tester) async {
    final gallery = _Gallery()..next = [_picture, _picture, _picture];
    await pumpCampusConnect(tester, camera: gallery);
    await openWriteSheet(tester);
    await choose(tester);
    await tester.tap(add);
    await tester.pumpAndSettle();
    await tester.tap(find.text(l.takePhoto));
    await tester.pumpAndSettle();
    expect(gallery.asked, [(camera: false, max: 4), (camera: true, max: 1)]);
    expect(find.byTooltip(l.removePhoto), findsNWidgets(4));
    await tester.tap(add, warnIfMissed: false);
    await tester.pumpAndSettle();
    expect(find.text(l.takePhoto), findsNothing);
  }, variant: TargetPlatformVariant.only(TargetPlatform.android));

  testWidgets('waits for the upload; a failure can be retried', (tester) async {
    final server = _Server()..waits = Completer();
    await pumpCampusConnect(tester, camera: _Gallery(), backend: server);
    await openWriteSheet(tester);
    await tester.enterText(find.byType(TextField), 'Patience');
    await tester.tap(add);
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));
    if (find.text(l.choosePhotos).evaluate().isNotEmpty) {
      await tester.tap(find.text(l.choosePhotos));
      await tester.pump();
      await tester.pump(const Duration(seconds: 1));
    }
    expect(find.bySemanticsLabel(l.photoUploading), findsOneWidget);
    IconButton publish() => tester.widget<IconButton>(
      find.ancestor(
        of: find.byIcon(Icons.send),
        matching: find.byType(IconButton),
      ),
    );
    expect(publish().onPressed, isNull);

    server.refuses = const AppFailure(FailureCode.photoFull);
    server.waits!.complete();
    await tester.pumpAndSettle();
    expect(find.text(l.errorPhotoFull), findsOneWidget);
    expect(publish().onPressed, isNull, reason: 'never posted without it');

    server.refuses = null;
    await tester.tap(find.byTooltip(l.retry));
    await tester.pumpAndSettle();
    expect(publish().onPressed, isNotNull);
    expect(find.text('Patience'), findsOneWidget);
  });

  testWidgets('says when a picture cannot be opened, and keeps the others', (
    tester,
  ) async {
    await pumpCampusConnect(
      tester,
      camera: _Gallery()..next = [null, _picture],
    );
    await openWriteSheet(tester);
    await choose(tester);
    expect(find.text(l.errorPhotoUnreadable), findsOneWidget);
    expect(find.byTooltip(l.removePhoto), findsOneWidget);
  });

  testWidgets('anonymous discussions warn, and comments take photos too', (
    tester,
  ) async {
    await pumpCampusConnect(tester, camera: _Gallery());
    await tester.tap(tab(l.navAnonymous));
    await tester.pumpAndSettle();
    await tester.tap(find.byType(WriteButton));
    await tester.pumpAndSettle();
    await choose(tester);
    expect(find.text(l.photoNoticeAnonymous), findsOneWidget);
    await write(tester, 'Secret view', l.publish);
    expect(gridOf(tester).photos, hasLength(1));

    await tester.ensureVisible(replyButtons.first);
    await tester.tap(replyButtons.first);
    await tester.pumpAndSettle();
    await choose(tester);
    await write(tester, 'Mine too', l.send);
    expect(
      tester
          .widgetList<PhotoGrid>(find.byType(PhotoGrid))
          .where((g) => g.photos.isNotEmpty),
      hasLength(2),
    );
  });

  IconButton sendButton(WidgetTester tester) => tester.widget<IconButton>(
    find.ancestor(
      of: find.byIcon(Icons.send).first,
      matching: find.byType(IconButton),
    ),
  );

  testWidgets('a photo is enough, in posts and in comments', (tester) async {
    final server = _Server();
    await pumpCampusConnect(tester, camera: _Gallery(), backend: server);
    await openWriteSheet(tester);
    expect(sendButton(tester).onPressed, isNull, reason: 'nothing to send');
    await tester.enterText(find.byType(TextField), '  \n ');
    await tester.pump();
    expect(sendButton(tester).onPressed, isNull, reason: 'only spaces');
    await choose(tester);
    await tester.tap(find.byTooltip(l.publish));
    await tester.pumpAndSettle();

    final post = (await server.fetchPosts()).first;
    expect((post.content.text, post.photos.length), ('', 1));
    expect(find.byType(TextField), findsNothing, reason: 'sent once');
    expect(
      find.descendant(
        of: find.byType(PostCard).first,
        matching: find.byType(TranslatableText),
      ),
      findsNothing,
      reason: 'no empty line above the photo',
    );

    await tester.tap(
      find.descendant(
        of: find.byType(PostCard).first,
        matching: find.byIcon(Icons.chat_bubble_outline),
      ),
    );
    await tester.pumpAndSettle();
    await choose(tester);
    await tester.tap(find.byTooltip(l.send));
    await tester.pumpAndSettle();
    final comment = (await server.fetchComments(post.id)).single;
    expect((comment.content.text, comment.photos.length), ('', 1));

    // Where only words are listed, it says what it is.
    await tester.tap(tab(l.navProfile));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text(l.activityTitle));
    await tester.tap(find.text(l.activityTitle));
    await tester.pumpAndSettle();
    expect(find.text('[${l.photo}]'), findsAtLeast(2));
    expect(find.textContaining('[${l.sticker}]'), findsNothing);
  });

  testWidgets('a photo is enough anonymously, and is named when answered', (
    tester,
  ) async {
    final backend = _Server();
    await pumpCampusConnect(tester, camera: _Gallery(), backend: backend);
    await tester.tap(tab(l.navAnonymous));
    await tester.pumpAndSettle();
    await tester.tap(find.byType(WriteButton));
    await tester.pumpAndSettle();
    await choose(tester);
    await tester.tap(find.byTooltip(l.publish));
    await tester.pumpAndSettle();
    final store = backend.asBackend().anonymous;
    final thread = (await store.fetchThreads()).first;
    expect((thread.content.text, thread.photos.length), ('', 1));

    await tester.ensureVisible(replyButtons.first);
    await tester.tap(replyButtons.first);
    await tester.pumpAndSettle();
    await choose(tester);
    await tester.tap(find.byTooltip(l.send));
    await tester.pumpAndSettle();
    final comment = (await store.fetchComments(thread.id)).single;
    expect((comment.content.text, comment.photos.length), ('', 1));

    await tester.ensureVisible(find.byTooltip(l.reply).last);
    await tester.tap(find.byTooltip(l.reply).last);
    await tester.pumpAndSettle();
    expect(find.text('[${l.photo}]'), findsOneWidget);
  });

  testWidgets('without words, waits for the photo and never sends half', (
    tester,
  ) async {
    final server = _Server()..waits = Completer();
    await pumpCampusConnect(tester, camera: _Gallery(), backend: server);
    final before = (await server.fetchPosts()).length;
    await openWriteSheet(tester);
    await tester.tap(add);
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));
    if (find.text(l.choosePhotos).evaluate().isNotEmpty) {
      await tester.tap(find.text(l.choosePhotos));
      await tester.pump();
      await tester.pump(const Duration(seconds: 1));
    }
    expect(find.bySemanticsLabel(l.photoUploading), findsOneWidget);
    expect(sendButton(tester).onPressed, isNull, reason: 'on its way');
    server.refuses = const AppFailure(FailureCode.photoFull);
    server.waits!.complete();
    await tester.pumpAndSettle();
    expect(sendButton(tester).onPressed, isNull, reason: 'failed');
    server.refuses = null;
    await tester.tap(find.byTooltip(l.retry));
    await tester.pumpAndSettle();

    // The draft survives a refusal, and tapping twice posts once.
    server.failsPosting = true;
    await tester.tap(find.byTooltip(l.publish));
    await tester.pumpAndSettle();
    expect(find.byTooltip(l.removePhoto), findsOneWidget);
    server.failsPosting = false;
    final send = sendButton(tester).onPressed!;
    send();
    send();
    await tester.pumpAndSettle();
    expect(await server.fetchPosts(), hasLength(before + 1));

    await openWriteSheet(tester);
    expect(find.byTooltip(l.removePhoto), findsNothing, reason: 'sent');
    await choose(tester);
    await tester.tap(find.byTooltip(l.removePhoto));
    await tester.pumpAndSettle();
    expect(sendButton(tester).onPressed, isNull, reason: 'taken off again');
  });

  test('the sample server refuses what says nothing', () async {
    final server = _Server();
    final backend = server.asBackend();
    final post = (await server.fetchPosts()).first.id;
    final thread = (await backend.anonymous.fetchThreads()).first.id;
    for (final empty in [
      () => backend.feed.createPost(' '),
      () => backend.feed.addComment(post, ''),
      () => backend.anonymous.createThread(''),
      () => backend.anonymous.addComment(thread, ' '),
    ]) {
      await expectLater(empty(), throwsA(isA<AppFailure>()));
    }
  });

  testWidgets('no button where photos cannot be added, nor in messages', (
    tester,
  ) async {
    await pumpCampusConnect(tester);
    await openWriteSheet(tester);
    expect(add, findsNothing);
    await write(tester, 'Only words', l.publish);
    expect(find.text('Only words'), findsOneWidget);
  });

  for (final language in AppLanguage.values) {
    testWidgets('fits a small screen in ${language.tag}', (tester) async {
      final words = strings(language);
      await pumpCampusConnect(
        tester,
        language: language,
        size: const Size(320, 640),
        camera: _Gallery()..next = List.filled(4, _picture),
      );
      await openWriteSheet(tester);
      await tester.tap(find.byTooltip(words.addPhotos(maxPhotos)));
      await tester.pumpAndSettle();
      if (find.text(words.choosePhotos).evaluate().isNotEmpty) {
        await tester.tap(find.text(words.choosePhotos));
        await tester.pumpAndSettle();
      }
      expect(find.byTooltip(words.removePhoto), findsNWidgets(4));
      expect(tester.takeException(), isNull);
    });
  }
}
