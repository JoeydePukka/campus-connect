import 'dart:async';

import 'package:campus_connect/backend/fixtures/fixture_backend.dart';
import 'package:campus_connect/backend/fixtures/fixture_texts.dart';
import 'package:campus_connect/backend/supabase/supabase_backend.dart';
import 'package:campus_connect/core/errors/app_failure.dart';
import 'package:campus_connect/core/localization/app_language.dart';
import 'package:campus_connect/core/text/text_language.dart';
import 'package:campus_connect/features/translation/data/caching_translation_repository.dart';
import 'package:campus_connect/features/translation/domain/translation_provider.dart';
import 'package:campus_connect/features/translation/models/translation.dart';
import 'package:campus_connect/features/translation/services/translation_service.dart';
import 'package:campus_connect/shared/models/content.dart';
import 'package:flutter/widgets.dart';
import 'package:campus_connect/features/translation/presentation/translatable_text.dart';
import 'package:campus_connect/shared/widgets/post_surface.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support.dart';

class _StubProvider implements TranslationProvider {
  int calls = 0;
  Object? failure;
  Completer<void>? gate;

  @override
  Future<Translation> translate(TranslationRequest request) async {
    calls++;
    await gate?.future;
    if (failure case final f?) throw f;
    return Translation(
      text: 'translated ${request.content.version}',
      source: AppLanguage.en,
      target: request.target,
      engine: 'stub/1',
    );
  }
}

UserContent content(String text, {int version = 1, AppLanguage? language}) =>
    UserContent(
      ref: ContentRef(ContentType.post, 'p1', version: version),
      text: text,
      language: language,
    );

Matcher failsWith(FailureCode code) =>
    throwsA(isA<AppFailure>().having((f) => f.code, 'code', code));

void main() {
  group('service and cache', () {
    late _StubProvider provider;
    late TranslationService service;
    var now = DateTime(2027);

    setUp(() {
      provider = _StubProvider();
      service = TranslationService(
        CachingTranslationRepository(provider),
        maxPerMinute: 3,
        clock: () => now,
      );
    });

    test('caches per version and per target language', () async {
      await service.translate(content('Hello'), AppLanguage.fr);
      await service.translate(content('Hello'), AppLanguage.fr);
      expect(provider.calls, 1);
      await service.translate(content('Edited', version: 2), AppLanguage.fr);
      expect(provider.calls, 2);
      now = now.add(const Duration(minutes: 2));
      await service.translate(content('Hello'), AppLanguage.ar);
      expect(provider.calls, 3);
    });

    test('identical simultaneous requests share one call', () async {
      provider.gate = Completer();
      final both = [
        service.translate(content('Hello'), AppLanguage.fr),
        service.translate(content('Hello'), AppLanguage.fr),
      ];
      provider.gate!.complete();
      await Future.wait(both);
      expect(provider.calls, 1);
    });

    test('failures are not cached, so Retry can succeed', () async {
      provider.failure = const AppFailure(FailureCode.translationUnavailable);
      await expectLater(
        service.translate(content('Hello'), AppLanguage.fr),
        failsWith(FailureCode.translationUnavailable),
      );
      provider.failure = null;
      await service.translate(content('Hello'), AppLanguage.fr);
    });

    test('limits requests and rejects very long text', () async {
      for (var v = 1; v <= 3; v++) {
        await service.translate(content('Hi', version: v), AppLanguage.fr);
      }
      await expectLater(
        service.translate(content('Hi', version: 4), AppLanguage.fr),
        failsWith(FailureCode.rateLimited),
      );
      await expectLater(
        service.translate(content('a' * 2001), AppLanguage.fr),
        failsWith(FailureCode.tooLong),
      );
    });

    test('is not offered when it would be pointless', () {
      expect(service.canOffer(content('你好,大家好'), AppLanguage.zh), isFalse);
      expect(service.canOffer(content('👍 100'), AppLanguage.fr), isFalse);
      expect(
        service.canOffer(
          content('Hi', language: AppLanguage.en),
          AppLanguage.en,
        ),
        isFalse,
      );
      expect(service.canOffer(content('Hi'), AppLanguage.fr), isTrue);
    });
  });

  test('script detection and direction handle mixed text', () {
    expect(detectByScript('هل يعرف أحد WiFi جيد؟'), AppLanguage.ar);
    expect(detectByScript('今天去KTV吗'), AppLanguage.zh);
    expect(detectByScript('Bonjour tout le monde'), isNull);
    expect(detectByScript('ありがとう日本'), isNull);
    expect(contentDirection('مرحبا John'), TextDirection.rtl);
    expect(contentDirection('Hello'), TextDirection.ltr);
  });

  test('server responses and errors are mapped safely', () {
    final t = parseTranslation({
      'text': 'Bonjour',
      'source': 'en',
      'engine': 'libretranslate/1',
    }, AppLanguage.fr);
    expect(t.source, AppLanguage.en);
    expect(
      () => parseTranslation({'oops': 1}, AppLanguage.fr),
      failsWith(FailureCode.translationUnavailable),
    );
    expect(translationFailureFor(429), FailureCode.rateLimited);
    expect(translationFailureFor(404), FailureCode.permission);
    expect(translationFailureFor(503), FailureCode.translationUnavailable);
  });

  group('in the app', () {
    Future<void> tapTranslate(
      WidgetTester tester,
      AppLanguage reader,
      FixtureText text,
    ) async {
      final original = find.text(text.original);
      await tester.scrollUntilVisible(
        original,
        200,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.ensureVisible(original);
      await tester.pumpAndSettle();
      final l = strings(reader);
      final block = find.ancestor(
        of: original,
        matching: find.byWidgetPredicate(
          (w) => w is TranslatableText || w is PostSurface,
        ),
      );
      final button = find.descendant(
        of: block,
        matching: find.byWidgetPredicate(
          (w) =>
              w is Text &&
              (w.semanticsLabel ?? w.data) == l.translateTo(reader.nameIn(l)),
        ),
      );
      await tester.ensureVisible(button);
      await tester.pumpAndSettle();
      await tester.tap(button);
      await tester.pumpAndSettle();
    }

    // Acceptance criteria 1 to 5: reader language and post.
    for (final (reader, post) in [
      (AppLanguage.fr, FixtureTexts.restaurant),
      (AppLanguage.en, FixtureTexts.football),
      (AppLanguage.zh, FixtureTexts.library),
      (AppLanguage.en, FixtureTexts.exchange),
      (AppLanguage.pt, FixtureTexts.music),
    ]) {
      testWidgets('${post.source.name} post to ${reader.name}, and back', (
        tester,
      ) async {
        final backend = await pumpCampusConnect(tester, language: reader);
        final l = strings(reader);
        expect(backend.translationCalls, 0, reason: 'never automatic');
        await tapTranslate(tester, reader, post);
        expect(find.text(post.into(reader)), findsOneWidget);
        expect(find.text(post.original), findsNothing);
        expect(
          find.text(l.translatedFrom(post.source.nameIn(l))),
          findsOneWidget,
        );

        await tester.ensureVisible(find.text(l.showOriginal));
        await tester.pumpAndSettle();
        await tester.tap(find.text(l.showOriginal));
        await tester.pumpAndSettle();
        expect(find.text(post.original), findsOneWidget);
        expect(find.text(l.originalLabel), findsOneWidget);

        await tester.ensureVisible(find.text(l.seeTranslation));
        await tester.pumpAndSettle();
        await tester.tap(find.text(l.seeTranslation));
        await tester.pumpAndSettle();
        expect(find.text(post.into(reader)), findsOneWidget);
        expect(backend.translationCalls, 1);
      });
    }

    // Comments keep it in their menu.
    Future<void> translateComment(
      WidgetTester tester,
      AppLanguage to,
      FixtureText text,
    ) async {
      final l = strings(to);
      await tester.ensureVisible(find.text(text.original).first);
      await tester.pumpAndSettle();
      await tester.longPress(find.text(text.original).first);
      await tester.pumpAndSettle();
      await tester.tap(find.text(l.translateTo(to.nameIn(l))).last);
      await tester.pumpAndSettle();
    }

    testWidgets('comments and replies', (tester) async {
      await pumpCampusConnect(tester);
      final l = strings(AppLanguage.en);
      await tester.tap(postButton(l.commentCount(2)));
      await tester.pumpAndSettle();
      await translateComment(tester, AppLanguage.en, FixtureTexts.noodles);
      expect(find.text(FixtureTexts.noodles.en), findsOneWidget);
    });

    testWidgets('a reply in another language', (tester) async {
      await pumpCampusConnect(tester, language: AppLanguage.es);
      final l = strings(AppLanguage.es);
      await tester.tap(postButton(l.commentCount(2)));
      await tester.pumpAndSettle();
      await translateComment(tester, AppLanguage.es, FixtureTexts.thanks);
      expect(find.text(FixtureTexts.thanks.es), findsOneWidget);
    });

    testWidgets('a Portuguese private message to English', (tester) async {
      await pumpCampusConnect(tester);
      await tester.tap(tab(strings(AppLanguage.en).navMessages));
      await tester.pumpAndSettle();
      await tester.tap(find.text('João (fixture)'));
      await tester.pumpAndSettle();
      final l = strings(AppLanguage.en);
      await tester.longPress(find.text(FixtureTexts.study.original));
      await tester.pumpAndSettle();
      await tester.tap(find.text(l.translateTo(AppLanguage.en.nameIn(l))));
      await tester.pumpAndSettle();
      expect(find.text(FixtureTexts.study.en), findsOneWidget);
    });

    testWidgets('an anonymous discussion and its comments', (tester) async {
      final store = await pumpCampusConnect(tester);
      final l = strings(AppLanguage.en);
      await tester.tap(tab(l.navAnonymous));
      await tester.pumpAndSettle();
      await tester.tap(postButton(l.commentCount(1)));
      await tester.pumpAndSettle();
      await tapTranslate(tester, AppLanguage.en, FixtureTexts.homesick);
      // Comments keep it in their menu.
      Future<void> choose(String text, String action) async {
        await tester.longPress(find.text(text));
        await tester.pumpAndSettle();
        await tester.tap(find.text(action).last);
        await tester.pumpAndSettle();
      }

      final translate = l.translateTo(AppLanguage.en.nameIn(l));
      await choose(FixtureTexts.normal.original, translate);
      expect(find.text(FixtureTexts.normal.en), findsOneWidget);
      await choose(FixtureTexts.normal.en, l.showOriginal);
      expect(find.text(FixtureTexts.normal.original), findsOneWidget);
      await choose(FixtureTexts.normal.original, l.seeTranslation);

      store.receiveAnonymousComment('没有翻译的评论');
      await tester.pumpAndSettle(const Duration(seconds: 1));
      await choose('没有翻译的评论', translate);
      expect(find.text(l.errorTranslation), findsOneWidget);
      expect(find.text(l.retry), findsOneWidget);
      expect(find.text('没有翻译的评论'), findsOneWidget);

      expect(find.text(FixtureTexts.homesick.en), findsOneWidget);
      expect(find.text(FixtureTexts.normal.en), findsOneWidget);
      expect(find.text('USX1'), findsNWidgets(2));
    });

    testWidgets('failure shows Retry and leaves the original readable', (
      tester,
    ) async {
      await pumpCampusConnect(tester);
      final l = strings(AppLanguage.en);
      await openWriteSheet(tester);
      await tester.enterText(find.byType(EditableText), '没有翻译的帖子');
      await tester.pump();
      await tester.tap(find.byTooltip(l.publish));
      await tester.pumpAndSettle();
      await tester.tap(
        postButton(l.translateTo(AppLanguage.en.nameIn(l))).first,
      );
      await tester.pumpAndSettle();
      expect(find.text(l.errorTranslation), findsOneWidget);
      expect(find.text(l.retry), findsOneWidget);
      expect(find.text('没有翻译的帖子'), findsOneWidget);
    });
  });

  test('anonymous aliases restart in each discussion', () async {
    final backend = FixtureBackend.create(
      latency: Duration.zero,
      signedInAs: FixtureBackend.me,
    ).anonymous;
    final existing = (await backend.fetchThreads()).single.id;
    await backend.addComment(existing, 'one');
    await backend.addComment(existing, 'two');
    await backend.createThread('mine');
    final mine = (await backend.fetchThreads()).first.id;
    await backend.addComment(mine, 'reply');
    final aliases = [
      for (final c in await backend.fetchComments(existing)) c.alias,
    ];
    expect(aliases, ['USX1', 'USX2', 'USX2']);
    expect((await backend.fetchComments(mine)).single.alias, 'USX0');
  });
}
