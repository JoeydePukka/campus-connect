import 'package:campus_connect/backend/backend_providers.dart';
import 'package:campus_connect/backend/fixtures/fixture_backend.dart';
import 'package:campus_connect/core/errors/app_failure.dart';
import 'package:campus_connect/core/localization/app_language.dart';
import 'package:campus_connect/features/voting/domain/votes.dart';
import 'package:campus_connect/features/voting/presentation/vote_bar.dart';
import 'package:campus_connect/l10n/generated/app_localizations.dart';
import 'package:campus_connect/shared/models/content.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'support.dart';

class _Refusing implements VotesRepository {
  @override
  Future<void> cast(ContentRef item, Vote? vote) async =>
      throw const AppFailure(FailureCode.permission);
}

void main() {
  final l = strings(AppLanguage.en);

  Votes shown(WidgetTester tester, [int at = 0]) =>
      tester.widget<VoteBar>(find.byType(VoteBar).at(at)).votes;

  Future<void> tap(WidgetTester tester, String label, {int at = 0}) async {
    final button = find.descendant(
      of: find.byType(VoteBar).at(at),
      matching: find.byTooltip(label),
    );
    await tester.ensureVisible(button);
    await tester.pumpAndSettle();
    await tester.tap(button);
    await tester.pumpAndSettle();
  }

  test('switching moves the score by two; taking back undoes it', () {
    const none = Votes(score: 3);
    final up = none.after(Vote.up);
    expect(up, const Votes(score: 4, mine: Vote.up));
    expect(up.after(Vote.down), const Votes(score: 2, mine: Vote.down));
    expect(up.after(null), none);
    expect(up.after(Vote.up), up);
  });

  testWidgets('up, switch to down, then take back on a post', (tester) async {
    await pumpCampusConnect(tester);
    final start = shown(tester).score;
    await tap(tester, l.upvote);
    expect(shown(tester), Votes(score: start + 1, mine: Vote.up));
    await tap(tester, l.downvote);
    expect(shown(tester), Votes(score: start - 1, mine: Vote.down));
    await tap(tester, l.downvote);
    expect(shown(tester), Votes(score: start));
  });

  testWidgets('comments and nested replies have their own votes', (
    tester,
  ) async {
    await pumpCampusConnect(tester);
    await tester.tap(find.byIcon(Icons.chat_bubble_outline).first);
    await tester.pumpAndSettle();
    // The post, a comment and its reply.
    expect(find.byType(VoteBar, skipOffstage: false), findsAtLeastNWidgets(3));
    final refs = {
      for (final bar in tester.widgetList<VoteBar>(
        find.byType(VoteBar, skipOffstage: false),
      ))
        bar.item.id,
    };
    expect(refs.length, greaterThanOrEqualTo(3));
    await tap(tester, l.downvote, at: 1);
    expect(shown(tester, 1), const Votes(score: -1, mine: Vote.down));
    expect(shown(tester).mine, isNull);
  });

  testWidgets('anonymous discussions and comments can be voted on', (
    tester,
  ) async {
    await pumpCampusConnect(tester);
    await tester.tap(tab(l.navAnonymous));
    await tester.pumpAndSettle();
    await tap(tester, l.upvote);
    expect(shown(tester), const Votes(score: 1, mine: Vote.up));
  });

  testWidgets('a refused vote goes back to what it was', (tester) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          backendProvider.overrideWith((ref) {
            final b = FixtureBackend(latency: Duration.zero).asBackend();
            return Backend(
              auth: b.auth,
              feed: b.feed,
              anonymous: b.anonymous,
              votes: _Refusing(),
              authoring: b.authoring,
              photos: b.photos,
              voice: b.voice,
              stickers: b.stickers,
              aliasChats: b.aliasChats,
              messaging: b.messaging,
              receipts: b.receipts,
              friends: b.friends,
              groups: b.groups,
              groupChats: b.groupChats,
              notifications: b.notifications,
              live: b.live,
              push: b.push,
              profiles: b.profiles,
              safety: b.safety,
              translation: b.translation,
              admin: b.admin,
            );
          }),
        ],
        child: MaterialApp(
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          home: Scaffold(
            body: VoteBar(
              item: const ContentRef(ContentType.post, 'x'),
              votes: const Votes(score: 7),
              onVoted: () => fail('nothing was saved'),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip(l.upvote));
    await tester.pumpAndSettle();
    expect(find.text('7'), findsOneWidget);
    expect(find.text(l.errorPermission), findsOneWidget);
  });

  testWidgets('votes fit a small phone and are read aloud in every language', (
    tester,
  ) async {
    for (final language in AppLanguage.values) {
      final words = strings(language);
      await pumpCampusConnect(
        tester,
        language: language,
        size: const Size(320, 568),
      );
      expect(find.byTooltip(words.upvote), findsWidgets, reason: language.name);
      expect(find.byTooltip(words.downvote), findsWidgets);
    }
  });
}
