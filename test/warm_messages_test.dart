import 'package:campus_connect/backend/fixtures/fixture_backend.dart';
import 'package:campus_connect/core/localization/app_language.dart';
import 'package:campus_connect/core/theme/app_theme.dart';
import 'package:campus_connect/features/messaging/domain/messaging_repository.dart';
import 'package:campus_connect/shared/widgets/chat_tile.dart';
import 'package:campus_connect/shared/widgets/chat_view.dart';
import 'package:campus_connect/shared/widgets/warm.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'support.dart';

/// No chats yet, as for a new student.
class _Quiet extends FixtureBackend {
  _Quiet() : super(latency: Duration.zero, signedInAs: FixtureBackend.me);

  @override
  Future<List<Conversation>> fetchConversations() async => [];
}

double _contrast(Color a, Color b) {
  final (x, y) = (a.computeLuminance(), b.computeLuminance());
  return ((x > y ? x : y) + 0.05) / ((x > y ? y : x) + 0.05);
}

void main() {
  final l = strings(AppLanguage.en);

  Future<void> openMessages(WidgetTester tester, AppLanguage language) async {
    await tester.tap(tab(strings(language).navMessages));
    await tester.pumpAndSettle();
  }

  for (final (name, theme) in [
    ('light', AppTheme.light()),
    ('dark', AppTheme.dark()),
  ]) {
    testWidgets('words are readable on the $name tinted page', (tester) async {
      final scheme = theme.colorScheme;
      for (final section in AppSection.values) {
        await tester.pumpWidget(
          MaterialApp(
            theme: theme,
            home: WarmGround(section, child: const SizedBox.expand()),
          ),
        );
        await tester.pumpAndSettle();
        final context = tester.element(find.byType(WarmGround));
        final tint = CampusColors.of(context).section(section).accent.tint;
        // The circles lie between the page and the full tint.
        for (final ground in [WarmGround.page(context, section), tint]) {
          for (final ink in [scheme.onSurface, scheme.onSurfaceVariant]) {
            expect(_contrast(ink, ground), greaterThanOrEqualTo(4.5));
          }
        }
      }
    });
  }

  testWidgets('a request to answer stands out and says so', (tester) async {
    final semantics = tester.ensureSemantics();
    final backend = FixtureBackend(
      latency: Duration.zero,
      signedInAs: FixtureBackend.me,
    );
    await pumpCampusConnect(tester, backend: backend);
    await openMessages(tester, AppLanguage.en);
    final chats = await backend.fetchConversations();
    final tiles = tester.widgetList<ChatTile>(find.byType(ChatTile)).toList();
    final groups = await backend.groups.mine();
    final invitations = await backend.groups.invitations();
    expect(tiles, hasLength(chats.length + groups.length + invitations.length));
    for (final group in [...groups, ...invitations]) {
      final tile = tiles.singleWhere((t) => t.title == group.name);
      expect(tile.waitingForMe, invitations.contains(group));
    }
    for (final c in chats) {
      final tile = tiles.singleWhere((t) => t.title == c.other.name);
      final waiting =
          c.status == ConversationStatus.pending && !c.requestedByMe;
      expect(tile.waitingForMe, waiting);
      // Never by colour alone.
      if (waiting) {
        expect(find.text(l.conversationRequest(c.other.name)), findsOneWidget);
      }
      expect(
        find.bySemanticsLabel(RegExp(RegExp.escape(c.other.name))),
        findsWidgets,
      );
    }
    expect(tiles.where((t) => t.waitingForMe), isNotEmpty);
    semantics.dispose();
  });

  testWidgets('with no chats, says how to start one', (tester) async {
    final backend = _Quiet();
    for (final group in await backend.groups.mine()) {
      await backend.groups.delete(group.id);
    }
    for (final group in await backend.groups.invitations()) {
      await backend.groups.declineInvitation(group.id);
    }
    await pumpCampusConnect(tester, backend: backend);
    await openMessages(tester, AppLanguage.en);
    expect(find.byType(WarmEmpty), findsOneWidget);
    expect(find.text(l.emptyConversations), findsOneWidget);
  });

  for (final (name, size, scale) in [
    ('small phone', const Size(320, 568), 1.0),
    ('small phone, large text', const Size(320, 568), 2.0),
    ('tablet', const Size(800, 1100), 1.0),
    ('desktop', const Size(1440, 900), 1.0),
  ]) {
    testWidgets('list, chat and requests fit a $name', (tester) async {
      tester.platformDispatcher.textScaleFactorTestValue = scale;
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      for (final language in AppLanguage.values) {
        for (final backend in [
          _Quiet(),
          FixtureBackend(latency: Duration.zero, signedInAs: FixtureBackend.me),
        ]) {
          await pumpCampusConnect(
            tester,
            language: language,
            size: size,
            backend: backend,
          );
          await openMessages(tester, language);
          for (final chat in await backend.fetchConversations()) {
            final tile = find.widgetWithText(ChatTile, chat.other.name);
            await tester.scrollUntilVisible(
              tile,
              120,
              scrollable: find.byType(Scrollable).first,
            );
            // To the top, clear of the floating tab bar.
            await Scrollable.ensureVisible(tester.element(tile));
            await tester.pumpAndSettle();
            await tester.tap(tile);
            await tester.pumpAndSettle();
            expect(find.byType(ChatHeader), findsOneWidget);
            if (find.byType(ChatTile).evaluate().isEmpty) {
              await tester.tap(find.byType(BackButton));
              await tester.pumpAndSettle();
            }
          }
          expect(tester.takeException(), isNull);
        }
      }
    });
  }
}
