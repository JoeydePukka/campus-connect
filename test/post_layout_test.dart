import 'dart:convert';

import 'package:campus_connect/backend/fixtures/fixture_backend.dart';
import 'package:campus_connect/core/localization/app_language.dart';
import 'package:campus_connect/features/photos/presentation/photo_grid.dart';
import 'package:campus_connect/features/translation/presentation/translatable_text.dart';
import 'package:campus_connect/features/voting/presentation/vote_bar.dart';
import 'package:campus_connect/shared/widgets/post_surface.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'support.dart';

final _picture = base64Decode(
  'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mNk+M9QDwADhgGAWjR9awAAAABJRU5ErkJggg==',
);

void main() {
  Future<void> show(
    WidgetTester tester,
    String text, {
    (int, int)? photo,
    Size size = const Size(390, 1600),
    AppLanguage language = AppLanguage.en,
  }) async {
    final store = FixtureBackend(
      latency: Duration.zero,
      signedInAs: FixtureBackend.me,
    );
    final backend = store.asBackend();
    if (photo != null) store.photoShape = photo;
    await backend.feed.createPost(
      text,
      photos: [if (photo != null) await backend.photos.upload(_picture)],
    );
    await pumpCampusConnect(
      tester,
      backend: store,
      size: size,
      language: language,
    );
  }

  final post = find.byType(PostSurface).first;
  Rect part(WidgetTester tester, Type type) => tester.getRect(
    find.descendant(of: post, matching: find.byType(type)).first,
  );

  /// The words and photos, without the author above or the buttons below.
  Rect content(WidgetTester tester) =>
      part(tester, TranslatableText).expandToInclude(part(tester, PhotoGrid));

  Rect photo(WidgetTester tester, AppLanguage language) => tester.getRect(
    find
        .descendant(
          of: post,
          matching: find.bySemanticsLabel(strings(language).photoNumber(1, 1)),
        )
        .first,
  );

  final long = 'Words that go on for quite a while. ' * 20;

  for (final language in [AppLanguage.en, AppLanguage.ar]) {
    for (final (name, text, shape) in [
      ('long text', long, null),
      ('a tall photo', 'Photo', (3, 4)),
      ('a long text and a wide photo', long, (16, 9)),
    ]) {
      testWidgets('votes are centred beside $name, ${language.name}', (
        tester,
      ) async {
        await show(tester, text, photo: shape, language: language);
        final votes = part(tester, VoteBar);
        final body = content(tester);
        // The small gap under the author counts as content.
        expect(votes.center.dy, closeTo(body.center.dy, 4));
        expect(votes.overlaps(body), isFalse);
        expect(
          votes.center.dx > body.center.dx,
          language != AppLanguage.ar,
          reason: 'side',
        );
      });
    }

    for (final width in [320.0, 390.0, 1200.0]) {
      testWidgets('a photo fills the post at $width, ${language.name}', (
        tester,
      ) async {
        await show(
          tester,
          'Photo',
          photo: (4, 5),
          size: Size(width, 1600),
          language: language,
        );
        final picture = photo(tester, language);
        final text = part(tester, TranslatableText);
        expect(picture.width, closeTo(text.width, 1));
        expect(picture.width / picture.height, closeTo(4 / 5, 0.01));
        expect(picture.overlaps(part(tester, VoteBar)), isFalse);
      });
    }
  }

  testWidgets('votes in a short post stay inside a card that does not grow', (
    tester,
  ) async {
    await show(tester, 'Hi');
    final card = tester.getRect(post);
    final votes = part(tester, VoteBar);
    final menu = tester.getRect(
      find.descendant(of: post, matching: find.byType(IconButton)).last,
    );
    expect(votes.bottom, lessThanOrEqualTo(card.bottom));
    expect(votes.top, greaterThan(card.top + 44), reason: 'below the menu');
    expect(menu.isEmpty, isFalse);
    // Test letters are as wide as they are high, so the username and the time
    // take two lines here. In the real font they fit on one.
    expect(card.height, lessThan(195));
  });

  testWidgets('a tall photo still fits on a low, wide screen', (tester) async {
    await show(tester, 'Photo', photo: (3, 4), size: const Size(1200, 700));
    final picture = photo(tester, AppLanguage.en);
    expect(picture.height, lessThanOrEqualTo(700 * 0.75 + 1));
    expect(picture.width / picture.height, closeTo(3 / 4, 0.01));
  });
}
