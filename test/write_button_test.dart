import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:campus_connect/backend/fixtures/fixture_backend.dart';
import 'package:campus_connect/core/errors/app_failure.dart';
import 'package:campus_connect/core/localization/app_language.dart';
import 'package:campus_connect/features/anonymous/domain/anonymous_repository.dart';
import 'package:campus_connect/shared/widgets/write_sheet.dart';
import 'package:campus_connect/features/home/presentation/section_tab.dart';
import 'package:campus_connect/features/photos/domain/photos.dart';
import 'package:campus_connect/shared/widgets/post_surface.dart';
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
  Future<List<Uint8List?>> pickAvatar() async => const [];
  @override
  Future<List<Uint8List?>> pick({
    required bool camera,
    required int max,
  }) async => [_picture];
}

/// The feed as usual, but nothing can be published.
class _Refusing extends Fake implements AnonymousRepository {
  _Refusing(this._feed);
  final AnonymousRepository _feed;

  @override
  Future<List<AnonymousThread>> fetchThreads() => _feed.fetchThreads();
  @override
  Future<void> createThread(
    String body, {
    List<String> photos = const [],
  }) async => throw const AppFailure(FailureCode.rateLimited);
}

class _Server extends FixtureBackend {
  _Server() : super(latency: Duration.zero, signedInAs: FixtureBackend.me);
  Completer<void>? uploading;

  @override
  Future<String> upload(Uint8List jpeg) async {
    await uploading?.future;
    return super.upload(jpeg);
  }
}

final _button = find.byType(WriteButton);
final _field = find.byType(TextField);

Future<_Server> _open(
  WidgetTester tester, {
  AppLanguage language = AppLanguage.en,
  Size size = const Size(390, 844),
  bool home = false,
  int entries = 0,
  bool refuses = false,
}) async {
  final server = _Server();
  for (var i = 0; i < entries; i++) {
    home
        ? await server.createPost('Entry $i')
        : await server.asBackend().anonymous.createThread('Entry $i');
  }
  await pumpCampusConnect(
    tester,
    language: language,
    size: size,
    backend: server,
    anonymous: refuses ? _Refusing(server.asBackend().anonymous) : null,
    camera: _Gallery(),
  );
  if (!home) {
    await tester.tap(tab(strings(language).navAnonymous));
    await tester.pumpAndSettle();
  }
  return server;
}

Future<void> _tap(WidgetTester tester, Finder finder) async {
  await tester.tap(finder);
  await tester.pumpAndSettle();
}

void main() {
  final l = strings(AppLanguage.en);
  // Home stays behind Anonymous, but is not on stage.
  final screen = find.byType(WithWriteButton);
  final scrolling = find.descendant(
    of: screen,
    matching: find.byType(Scrollable),
  );
  ScrollPosition position(WidgetTester tester) =>
      tester.state<ScrollableState>(scrolling.first).position;

  for (final (place, home, label) in [
    ('Home', true, l.newPost),
    ('Anonymous', false, l.newDiscussion),
  ]) {
    testWidgets('$place: stays in reach far down, and publishing returns to '
        'the top', (tester) async {
      await _open(tester, home: home, entries: 30);
      final before = tester.getCenter(_button);
      expect(find.text(label), findsOneWidget);

      await tester.drag(scrolling.first, const Offset(0, -3000));
      await tester.pumpAndSettle();
      expect(position(tester).pixels, greaterThan(1000));
      expect(tester.getCenter(_button), before);
      // Only the plus while reading on; the words return on the way back up.
      expect(find.text(label), findsNothing);
      await tester.drag(scrolling.first, const Offset(0, 200));
      await tester.pumpAndSettle();
      expect(find.text(label), findsOneWidget);

      await _tap(tester, _button);
      expect(tester.widget<TextField>(_field).focusNode!.hasFocus, isTrue);
      await tester.enterText(_field, 'Written from down here');
      await tester.pump();
      await _tap(tester, find.byTooltip(l.publish));
      expect(_field, findsNothing);
      expect(position(tester).pixels, 0);
      expect(find.text('Written from down here'), findsOneWidget);
    });
  }

  testWidgets('closing keeps the words and a photo still being uploaded', (
    tester,
  ) async {
    final server = await _open(tester);
    server.uploading = Completer();
    await _tap(tester, _button);
    await tester.enterText(_field, 'Half a thought');
    // Not settled: the upload spinner never stops by itself.
    await tester.tap(find.byTooltip(l.addPhotos(maxPhotos)));
    await tester.pumpAndSettle();
    if (find.text(l.choosePhotos).evaluate().isNotEmpty) {
      await tester.tap(find.text(l.choosePhotos));
      await tester.pump(const Duration(milliseconds: 500));
      await tester.pump(const Duration(milliseconds: 500));
    }
    await tester.tapAt(const Offset(195, 60));
    await tester.pump(const Duration(milliseconds: 500));
    await tester.pump(const Duration(milliseconds: 500));
    expect(_field, findsNothing);

    server.uploading!.complete();
    await tester.pumpAndSettle();
    await _tap(tester, _button);
    expect(find.text('Half a thought'), findsOneWidget);
    expect(find.byTooltip(l.removePhoto), findsOneWidget);
    await _tap(tester, find.byTooltip(l.publish));
    expect(find.text('Half a thought'), findsOneWidget);

    // Published, so nothing is left for the next one.
    await _tap(tester, _button);
    expect(tester.widget<TextField>(_field).controller!.text, isEmpty);
    expect(find.byTooltip(l.removePhoto), findsNothing);
  });

  testWidgets('a refusal is explained above the sheet, which stays open', (
    tester,
  ) async {
    await _open(tester, refuses: true);
    await _tap(tester, _button);
    await tester.enterText(_field, 'Too soon');
    await tester.pump();
    await _tap(tester, find.byTooltip(l.publish));
    final message = find.text(
      const AppFailure(FailureCode.rateLimited).message(l),
    );
    expect(message, findsOneWidget);
    expect(
      tester.getBottomLeft(message).dy,
      lessThan(tester.getTopLeft(_field).dy),
    );
    expect(find.text('Too soon'), findsOneWidget);
  });

  testWidgets('is one labelled button for screen readers', (tester) async {
    final semantics = tester.ensureSemantics();
    await _open(tester);
    expect(
      tester.getSemantics(find.bySemanticsLabel(l.anonymousHint)),
      matchesSemantics(
        label: l.anonymousHint,
        isButton: true,
        hasTapAction: true,
      ),
    );
    semantics.dispose();
  });

  for (final (name, size, scale) in [
    ('narrow phone', const Size(320, 568), 1.0),
    ('narrow phone, large text', const Size(320, 568), 2.0),
    ('tablet', const Size(800, 1100), 1.0),
    ('desktop', const Size(1440, 900), 1.0),
  ]) {
    for (final home in [true, false]) {
      testWidgets(
        'fits a $name in every language, ${home ? 'Home' : 'Anonymous'}',
        (tester) async {
          tester.platformDispatcher.textScaleFactorTestValue = scale;
          addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
          tester.view.padding = const FakeViewPadding(bottom: 34);
          for (final language in AppLanguage.values) {
            await _open(tester, home: home, language: language, size: size);
            final button = tester.getRect(_button);
            final feed = tester.getRect(screen);
            expect(
              button.center.dx,
              moreOrLessEquals(feed.center.dx, epsilon: 1),
            );
            expect(button.height, greaterThanOrEqualTo(48));
            expect(button.bottom, lessThanOrEqualTo(size.height - 34));
            if (size.width < 600) {
              for (final tab in find.byType(SectionTab).evaluate()) {
                final box = tab.renderObject! as RenderBox;
                expect(
                  button.bottom,
                  lessThan(box.localToGlobal(Offset.zero).dy),
                  reason: 'covers the tab bar',
                );
              }
            }

            // The last discussion can be scrolled clear of the button.
            // The end is an estimate until the last one has been laid out.
            while (position(tester).pixels < position(tester).maxScrollExtent) {
              position(tester).jumpTo(position(tester).maxScrollExtent);
              await tester.pumpAndSettle();
            }
            final last = tester.getRect(find.byType(PostSurface).last);
            expect(last.bottom, lessThanOrEqualTo(tester.getRect(_button).top));

            // The writing field stays above the keyboard.
            await _tap(tester, _button);
            tester.view.viewInsets = const FakeViewPadding(bottom: 260);
            await tester.pumpAndSettle();
            expect(
              tester.getRect(_field).bottom,
              lessThanOrEqualTo(size.height - 260),
            );
            expect(tester.takeException(), isNull);
            tester.view.resetViewInsets();
          }
        },
      );
    }
  }
}
