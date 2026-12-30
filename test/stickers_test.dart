import 'dart:convert';
import 'dart:io';
import 'dart:ui' show Tristate;

import 'package:campus_connect/backend/fixtures/fixture_backend.dart';
import 'package:campus_connect/core/errors/app_failure.dart';
import 'package:campus_connect/core/localization/app_language.dart';
import 'package:campus_connect/features/anonymous/presentation/thread_view.dart';
import 'package:campus_connect/features/anonymous/presentation/write_sheet.dart';
import 'package:campus_connect/features/stickers/domain/stickers.dart';
import 'package:campus_connect/features/stickers/presentation/sticker_tray.dart';
import 'package:campus_connect/features/stickers/presentation/sticker_view.dart';
import 'package:campus_connect/shared/widgets/chat_tile.dart';
import 'package:campus_connect/shared/models/content.dart';
import 'package:campus_connect/shared/widgets/chat_view.dart';
import 'package:campus_connect/shared/widgets/discussion.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'support.dart';

final _picture = base64Decode(
  'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mNk+M9QDwADhgGAWjR9awAAAABJRU5ErkJggg==',
);

class _Pictures implements StickerDevice {
  _Pictures([this.next = const []]);
  List<Uint8List?> next;
  @override
  bool get isSupported => true;
  @override
  Future<List<Uint8List?>> pickSticker() async => next;
}

FixtureBackend _store() =>
    FixtureBackend(latency: Duration.zero, signedInAs: FixtureBackend.me);

void main() {
  final l = strings(AppLanguage.en);
  final sent = find.byWidgetPredicate((w) => w is StickerView && w.size == 128);
  final chosen = find.byWidgetPredicate(
    (w) => w is StickerView && w.size == 72,
  );

  Finder inTray(String pack) => find.descendant(
    of: find.byType(StickerTray),
    matching: find.byWidgetPredicate(
      (w) => w is StickerView && w.sticker.pack == pack,
    ),
  );
  final own = find.descendant(
    of: find.byType(StickerTray),
    matching: find.byWidgetPredicate(
      (w) => w is StickerView && w.sticker.pack == null,
    ),
  );

  Future<void> tap(WidgetTester tester, Finder what) async {
    await tester.ensureVisible(what);
    await tester.pumpAndSettle();
    await tester.tap(what);
    await tester.pumpAndSettle();
  }

  Future<FixtureBackend> open(
    WidgetTester tester, {
    bool anonymous = false,
    FixtureBackend? store,
    StickerDevice? device,
    AppLanguage language = AppLanguage.en,
    Size size = const Size(390, 844),
  }) async {
    final words = strings(language);
    final backend = await pumpCampusConnect(
      tester,
      backend: store ?? _store(),
      stickerDevice: device ?? _Pictures(),
      language: language,
      size: size,
    );
    if (anonymous) await tap(tester, tab(words.navAnonymous));
    await tap(
      tester,
      anonymous
          ? find.byIcon(Icons.chat_bubble_outline).last
          : find.byIcon(Icons.chat_bubble_outline).first,
    );
    expect(
      find.byType(anonymous ? ThreadView : DiscussionView),
      findsOneWidget,
    );
    return backend;
  }

  Future<void> openTray(WidgetTester tester) =>
      tap(tester, find.byTooltip(l.stickers));

  /// Named comments stay where the reader was.
  Future<void> toEnd(WidgetTester tester) async {
    if (find.byType(DiscussionView).evaluate().isEmpty) return;
    await tester.drag(
      find
          .descendant(
            of: find.byType(DiscussionView),
            matching: find.byType(SingleChildScrollView),
          )
          .first,
      const Offset(0, -3000),
    );
    await tester.pumpAndSettle();
  }

  Future<void> send(WidgetTester tester) async {
    await tap(tester, find.byTooltip(l.send));
    await toEnd(tester);
  }

  for (final anonymous in [false, true]) {
    group(anonymous ? 'anonymous comments' : 'named comments', () {
      testWidgets('a sticker is sent alone', (tester) async {
        await open(tester, anonymous: anonymous);
        final before = sent.evaluate().length;
        await openTray(tester);
        expect(find.byType(StickerTray), findsOneWidget);
        await tap(tester, inTray('hello'));
        expect(chosen, findsOneWidget);
        await send(tester);
        expect(sent, findsNWidgets(before + 1));
        expect(
          find.bySemanticsLabel('${l.sticker}: ${l.stickerHello}'),
          findsOneWidget,
        );
        expect(chosen, findsNothing);
        expect(find.byType(StickerTray), findsNothing, reason: 'closed');
      });

      testWidgets('a sticker goes with words, and answers a comment', (
        tester,
      ) async {
        await open(tester, anonymous: anonymous);
        await tester.enterText(find.byType(TextField), 'The first');
        await send(tester);
        await tap(
          tester,
          anonymous
              ? find.byIcon(Icons.reply).last
              : find.byType(ReplyButton).last,
        );
        await openTray(tester);
        await tap(tester, inTray('thanks'));
        await tester.enterText(find.byType(TextField), 'So kind');
        await send(tester);
        expect(find.text('So kind'), findsOneWidget);
        expect(sent, findsOneWidget);
        expect(find.textContaining('The first'), findsNWidgets(2));
      });

      testWidgets('an answer to a sticker says it was one', (tester) async {
        await open(tester, anonymous: anonymous);
        await openTray(tester);
        await tap(tester, inTray('wow'));
        await send(tester);
        await tap(
          tester,
          anonymous
              ? find.byIcon(Icons.reply).last
              : find.byType(ReplyButton).last,
        );
        await tester.enterText(find.byType(TextField), 'Right?');
        await send(tester);
        expect(find.textContaining('[${l.sticker}]'), findsOneWidget);
      });

      testWidgets('a chosen sticker can be taken off, and nothing is empty', (
        tester,
      ) async {
        await open(tester, anonymous: anonymous);
        IconButton button() => tester.widget<IconButton>(
          find.ancestor(
            of: find.byIcon(Icons.send),
            matching: find.byType(IconButton),
          ),
        );
        expect(button().onPressed, isNull);
        await openTray(tester);
        await tap(tester, inTray('tea'));
        expect(button().onPressed, isNotNull);
        await openTray(tester);
        await tap(tester, inTray('cry'));
        expect(chosen, findsOneWidget, reason: 'replaced');
        await tap(tester, find.byTooltip(l.stickerTakeOff));
        expect(chosen, findsNothing);
        expect(button().onPressed, isNull);
      });

      testWidgets('only an own sticker warns, and only when anonymous', (
        tester,
      ) async {
        final store = _store();
        await store.stickers.add(_picture);
        await open(tester, anonymous: anonymous, store: store);
        await openTray(tester);
        await tap(tester, inTray('love'));
        expect(find.text(l.stickerNoticeAnonymous), findsNothing);
        await openTray(tester);
        await tap(tester, find.text(l.stickersMine));
        await tap(tester, own);
        expect(
          find.text(l.stickerNoticeAnonymous),
          anonymous ? findsOneWidget : findsNothing,
        );
        await send(tester);
        final shown = tester.widget<StickerView>(sent).sticker;
        // The comment, never the picture in the collection.
        expect(
          shown.file?.comment,
          anonymous ? ContentType.anonymousComment : ContentType.comment,
        );
        final mine = await store.stickers.fetchMine();
        expect(shown.file?.id, isNot(mine.single.sendAs));
      });

      testWidgets('its own menu has no text to copy or edit', (tester) async {
        await open(tester, anonymous: anonymous);
        await openTray(tester);
        await tap(tester, inTray('shy'));
        await send(tester);
        await tap(tester, find.byIcon(Icons.more_horiz).last);
        expect(find.text(l.delete), findsOneWidget);
        expect(find.text(l.edit), findsNothing);
        expect(find.text(l.copyText), findsNothing);
        await tap(tester, find.text(l.delete));
        await tap(tester, find.widgetWithText(FilledButton, l.delete));
        expect(sent, findsNothing);
      });

      for (final language in AppLanguage.values) {
        testWidgets('fits a small phone in ${language.tag}', (tester) async {
          final words = strings(language);
          final store = _store();
          for (var i = 0; i < 9; i++) {
            await store.stickers.add(_picture);
          }
          await open(
            tester,
            anonymous: anonymous,
            store: store,
            language: language,
            size: const Size(320, 568),
          );
          addTearDown(tester.platformDispatcher.clearAllTestValues);
          for (final scale in [1.0, 2.0]) {
            tester.platformDispatcher.textScaleFactorTestValue = scale;
            await tester.pumpAndSettle();
            await tap(tester, find.byTooltip(words.stickers));
            await tap(tester, find.text(words.stickersMine));
            await tap(tester, find.text(words.stickersEdit));
            expect(tester.takeException(), isNull, reason: 'editing x$scale');
            await tap(tester, find.text(words.stickersDone));
            await tap(tester, own.first);
            expect(tester.takeException(), isNull, reason: 'x$scale');
            final send = tester.getRect(find.byTooltip(words.send));
            expect(send.bottom, lessThanOrEqualTo(568));
            expect(send.top, greaterThan(0));
          }
        });
      }
    });
  }

  testWidgets('posts, new discussions and messages have no stickers', (
    tester,
  ) async {
    await pumpCampusConnect(tester, stickerDevice: _Pictures());
    expect(find.byType(TextField), findsOneWidget);
    expect(find.byTooltip(l.stickers), findsNothing);
    await tap(tester, tab(l.navAnonymous));
    await tap(tester, find.byType(WriteButton));
    expect(find.byType(TextField), findsOneWidget);
    expect(find.byTooltip(l.stickers), findsNothing);
    await tap(
      tester,
      find.byTooltip(const DefaultMaterialLocalizations().closeButtonTooltip),
    );
    await tap(tester, tab(l.navMessages));
    await tap(
      tester,
      find.byWidgetPredicate(
        (w) => w is ChatTile && w.title == 'João (fixture)',
      ),
    );
    expect(find.byType(ChatView), findsOneWidget);
    expect(find.byTooltip(l.stickers), findsNothing);
  });

  testWidgets('the tray and the keyboard take turns', (tester) async {
    await open(tester);
    await tester.showKeyboard(find.byType(TextField));
    await openTray(tester);
    expect(tester.testTextInput.isVisible, isFalse);
    expect(find.byType(StickerTray), findsOneWidget);
    await tap(tester, find.byType(TextField));
    expect(find.byType(StickerTray), findsNothing);
    await openTray(tester);
    await openTray(tester);
    expect(find.byType(StickerTray), findsNothing);
    expect(tester.testTextInput.isVisible, isTrue);
  });

  group('my stickers', () {
    testWidgets('add one after a look at it, use it, remove it', (
      tester,
    ) async {
      final store = await open(tester, device: _Pictures([_picture]));
      await openTray(tester);
      await tap(tester, find.text(l.stickersMine));
      expect(find.text(l.stickersEmpty), findsOneWidget);
      await tap(tester, find.text(l.stickerAdd));
      expect(find.text(l.stickerAddTitle), findsOneWidget);
      await tap(tester, find.text(l.cancel));
      expect(own, findsNothing);
      await tap(tester, find.text(l.stickerAdd));
      await tap(
        tester,
        find.descendant(
          of: find.byType(AlertDialog),
          matching: find.text(l.stickerAdd),
        ),
      );
      expect(own, findsOneWidget);
      await tap(tester, own);
      await send(tester);
      expect(sent, findsOneWidget);

      await openTray(tester);
      await tap(tester, find.text(l.stickersMine));
      await tap(tester, find.text(l.stickersEdit));
      await tap(tester, own);
      expect(find.text(l.stickerRemoveNote), findsOneWidget);
      await tap(tester, find.widgetWithText(FilledButton, l.stickerRemove));
      expect(own, findsNothing);
      expect(await store.stickers.fetchMine(), isEmpty);
      await toEnd(tester);
      expect(sent, findsOneWidget, reason: 'the comment keeps it');
    });

    testWidgets('a failed upload says so and can be tried again', (
      tester,
    ) async {
      final store = _store();
      store.stickers.refuses = const AppFailure(FailureCode.network);
      await open(tester, store: store, device: _Pictures([_picture]));
      await openTray(tester);
      await tap(tester, find.text(l.stickersMine));
      await tap(tester, find.text(l.stickerAdd));
      await tap(
        tester,
        find.descendant(
          of: find.byType(AlertDialog),
          matching: find.text(l.stickerAdd),
        ),
      );
      expect(find.text(l.errorNetwork), findsOneWidget);
      store.stickers.refuses = null;
      await tap(tester, find.text(l.retry));
      expect(find.byType(AlertDialog), findsNothing);
      expect(own, findsOneWidget);
    });

    testWidgets('a picture that cannot be opened is explained', (tester) async {
      await open(tester, device: _Pictures([null]));
      await openTray(tester);
      await tap(tester, find.text(l.stickersMine));
      await tap(tester, find.text(l.stickerAdd));
      expect(find.byType(AlertDialog), findsNothing);
      expect(find.text(l.errorPhotoUnreadable), findsOneWidget);
    });

    testWidgets('a sticker that cannot be sent stays ready with the words', (
      tester,
    ) async {
      final store = _store();
      await store.stickers.add(_picture);
      await open(tester, store: store);
      await openTray(tester);
      await tap(tester, find.text(l.stickersMine));
      await tap(tester, own);
      await tester.enterText(find.byType(TextField), 'Keep me');
      // Removed meanwhile on another device.
      await store.stickers.remove(
        (await store.stickers.fetchMine()).single.sendAs,
      );
      await send(tester);
      expect(find.text(l.errorStickerGone), findsOneWidget);
      expect(chosen, findsOneWidget);
      expect(find.text('Keep me'), findsOneWidget);
    });
  });

  testWidgets('the tray is spoken and says which part is open', (tester) async {
    final semantics = tester.ensureSemantics();
    await open(tester);
    await openTray(tester);
    expect(
      find.bySemanticsLabel('${l.sticker}: ${l.stickerNoodles}'),
      findsOneWidget,
    );
    expect(
      tester.getSemantics(find.text(l.stickersPack)).flagsCollection.isSelected,
      Tristate.isTrue,
    );
    semantics.dispose();
  });

  test('every sticker of the pack has its picture and a name of its own', () {
    for (final key in packStickers) {
      expect(
        File('assets/stickers/$key.png').existsSync(),
        isTrue,
        reason: key,
      );
    }
    for (final language in AppLanguage.values) {
      final names = {
        for (final key in packStickers)
          stickerName(strings(language), Sticker.pack(key)),
      };
      expect(names, hasLength(packStickers.length), reason: language.tag);
      expect(names, isNot(contains(strings(language).sticker)));
    }
    final database = File('supabase/migrations/20261230000018_stickers.sql')
        .readAsStringSync();
    final list = database.split('insert into private.pack_stickers values')[1];
    expect(
      RegExp(r"\('([a-z]+)'\)")
          .allMatches(list.substring(0, list.indexOf(';')))
          .map((m) => m[1]),
      packStickers,
    );
  });
}
