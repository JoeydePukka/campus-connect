import 'dart:convert';
import 'dart:typed_data';

import 'package:campus_connect/backend/fixtures/fixture_backend.dart';
import 'package:campus_connect/core/localization/app_language.dart';
import 'package:campus_connect/features/photos/domain/photos.dart';
import 'package:campus_connect/features/photos/presentation/photo_grid.dart';
import 'package:campus_connect/shared/widgets/chat_view.dart';
import 'package:campus_connect/shared/widgets/text_and_time.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'support.dart';

final _picture = base64Decode(
  'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mNk+M9QDwADhgGAWjR9awAAAABJRU5ErkJggg==',
);

class _Gallery implements PhotoDevice {
  @override
  bool get isSupported => true;
  @override
  Future<List<Uint8List?>> pick({
    required bool camera,
    required int max,
  }) async => [_picture];
  @override
  Future<List<Uint8List?>> pickAvatar() async => const [];
}

class _Store extends FixtureBackend {
  _Store() : super(latency: Duration.zero, signedInAs: FixtureBackend.me);
  final downloaded = <String>{};

  @override
  Future<Uint8List> download(String id) {
    downloaded.add(id);
    return super.download(id);
  }
}

void main() {
  final l = strings(AppLanguage.en);

  Future<_Store> open(
    WidgetTester tester, {
    AppLanguage language = AppLanguage.en,
    Size size = const Size(390, 844),
    Future<void> Function(_Store store)? prepare,
  }) async {
    final store = _Store();
    await prepare?.call(store);
    await pumpCampusConnect(
      tester,
      backend: store,
      camera: _Gallery(),
      language: language,
      size: size,
    );
    await tester.tap(tab(strings(language).navMessages));
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(
      find.text('João (fixture)').hitTestable(),
      80,
      scrollable: find.byType(Scrollable).hitTestable().first,
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('João (fixture)').first);
    await tester.pumpAndSettle();
    return store;
  }

  Finder inChat(Finder finder) =>
      find.descendant(of: find.byType(ChatView), matching: finder);

  Future<void> attach(WidgetTester tester) async {
    await tester.tap(find.byTooltip(l.addPhotos(maxPhotos)));
    await tester.pumpAndSettle();
    if (find.text(l.choosePhotos).evaluate().isNotEmpty) {
      await tester.tap(find.text(l.choosePhotos));
      await tester.pumpAndSettle();
    }
  }

  testWidgets('a photo can be sent alone, opened and answered', (tester) async {
    await open(tester);
    await attach(tester);
    expect(find.text(l.photoNotice), findsOneWidget);
    await tester.tap(find.byTooltip(l.send));
    await tester.pumpAndSettle();
    expect(inChat(find.byType(PhotoGrid)), findsOneWidget);
    expect(find.byTooltip(l.removePhoto), findsNothing);

    // No words: nothing to copy or translate.
    final bubble = find
        .ancestor(of: find.byType(PhotoGrid), matching: find.byType(InkWell))
        .first;
    final box = tester.getRect(bubble);
    await tester.longPressAt(box.bottomLeft + const Offset(20, -8));
    await tester.pumpAndSettle();
    expect(find.text(l.copyText), findsNothing);
    await tester.tap(find.text(l.reply));
    await tester.pumpAndSettle();
    expect(find.text('[${l.photo}]'), findsOneWidget);
    await tester.enterText(find.byType(TextField), 'Look at that');
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip(l.send));
    await tester.pumpAndSettle();
    expect(inChat(find.text('[${l.photo}]')), findsOneWidget, reason: 'quote');

    await tester.tap(find.bySemanticsLabel(l.photoNumber(1, 1)));
    await tester.pumpAndSettle();
    expect(find.byType(InteractiveViewer), findsOneWidget);
  });

  testWidgets('an alias chat warns what a photo can show', (tester) async {
    final store = _Store()..receiveAliasRequest();
    await pumpCampusConnect(tester, backend: store, camera: _Gallery());
    await tester.tap(tab(l.navMessages));
    await tester.pumpAndSettle();
    await tester.tap(find.text(l.conversationRequest('USX1')));
    await tester.pumpAndSettle();
    await tester.tap(find.text(l.accept));
    await tester.pumpAndSettle();
    await attach(tester);
    expect(find.text(l.photoNoticeAnonymous), findsOneWidget);
    await tester.tap(find.byTooltip(l.send));
    await tester.pumpAndSettle();
    expect(inChat(find.byType(PhotoGrid)), findsOneWidget);
  });

  testWidgets('photos are downloaded only when the reader comes near', (
    tester,
  ) async {
    late String early, late;
    final store = await open(
      tester,
      prepare: (store) async {
        early = await store.upload(_picture);
        late = await store.upload(_picture);
        store.receiveMessage('', photos: [early]);
        for (var i = 0; i < 80; i++) {
          store.receiveMessage('Message $i');
        }
        store.receiveMessage('', photos: [late]);
      },
    );
    expect(store.downloaded, {late});
    final list = find
        .descendant(
          of: find.byType(ChatView),
          matching: find.byType(SingleChildScrollView),
        )
        .first;
    final position = tester
        .state<ScrollableState>(
          find.descendant(of: list, matching: find.byType(Scrollable)).first,
        )
        .position;
    final before = position.maxScrollExtent;
    position.jumpTo(before);
    await tester.pumpAndSettle();
    expect(store.downloaded, {early, late});
    expect(position.maxScrollExtent, before, reason: 'nothing moved');
  });

  testWidgets('words start at the start when the time goes below', (
    tester,
  ) async {
    for (final direction in TextDirection.values) {
      await tester.pumpWidget(
        Directionality(
          textDirection: direction,
          child: Center(
            child: SizedBox(
              width: 100,
              child: TextAndTime(
                text: const SizedBox(key: Key('text'), width: 80, height: 20),
                time: const SizedBox(key: Key('time'), width: 40, height: 10),
              ),
            ),
          ),
        ),
      );
      final all = tester.getRect(find.byType(TextAndTime));
      final text = tester.getRect(find.byKey(const Key('text')));
      final time = tester.getRect(find.byKey(const Key('time')));
      expect(time.top, text.bottom);
      if (direction == TextDirection.ltr) {
        expect((text.left, time.right), (all.left, all.right));
      } else {
        expect((text.right, time.left), (all.right, all.left));
      }
    }
  });

  for (final language in AppLanguage.values) {
    for (final (size, scale) in [
      (const Size(320, 568), 1.0),
      (const Size(320, 568), 2.0),
      (const Size(1280, 800), 1.0),
    ]) {
      testWidgets('fits: ${language.name}, ${size.width.toInt()}, x$scale', (
        tester,
      ) async {
        tester.platformDispatcher.textScaleFactorTestValue = scale;
        addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
        await open(
          tester,
          language: language,
          size: size,
          prepare: (store) async {
            final photo = await store.upload(_picture);
            store.receiveMessage('With words', photos: [photo]);
            await store.sendMessage('dev-chat-1', '', photos: [photo, photo]);
          },
        );
        expect(tester.takeException(), isNull);
        expect(inChat(find.byType(PhotoGrid)), findsNWidgets(2));
      });
    }
  }
}
