import 'package:campus_connect/backend/fixtures/fixture_backend.dart';
import 'package:campus_connect/core/errors/app_failure.dart';
import 'package:campus_connect/core/localization/app_language.dart';
import 'package:campus_connect/features/admin/presentation/presence.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import 'support.dart';

void main() {
  final l = strings(AppLanguage.en);
  late FixtureBackend store;
  setUp(
    () => store = FixtureBackend(
      latency: Duration.zero,
      signedInAs: FixtureBackend.me,
    ),
  );

  Future<void> open(
    WidgetTester tester,
    String page, {
    AppLanguage language = AppLanguage.en,
    Size size = const Size(390, 844),
  }) async {
    await pumpCampusConnect(
      tester,
      backend: store,
      language: language,
      size: size,
    );
    GoRouter.of(tester.element(find.byType(Scaffold).first)).go(page);
    await tester.pumpAndSettle();
  }

  // Not the search field, which scrolls too.
  Finder list() => find
      .descendant(
        of: find.byType(ListView).hitTestable(),
        matching: find.byType(Scrollable),
      )
      .first;

  Future<void> show(
    WidgetTester tester,
    Finder target, {
    double by = 200,
  }) async {
    await tester.scrollUntilVisible(target, by, scrollable: list());
    await tester.pumpAndSettle();
  }

  testWidgets('a student is told what is seen, and finds no page', (
    tester,
  ) async {
    await open(tester, '/profile/settings');
    await show(tester, find.text(l.adminDisclosure));
    expect(find.text(l.adminTitle), findsNothing);
    GoRouter.of(tester.element(find.byType(Scaffold).first)).go('/admin');
    await tester.pumpAndSettle();
    expect(find.text(l.notFound), findsOneWidget);
    expect(find.byType(TabBar), findsNothing);
    expect(find.textContaining('example.test'), findsNothing);
  });

  testWidgets('signed out, the address leads to sign in', (tester) async {
    await pumpCampusConnect(tester, user: null);
    GoRouter.of(tester.element(find.byType(Scaffold).first)).go('/admin');
    await tester.pumpAndSettle();
    expect(find.byType(TabBar), findsNothing);
    expect(find.text(l.adminTitle), findsNothing);
  });

  testWidgets('an admin comes from Settings; numbers follow the period', (
    tester,
  ) async {
    store.admin.isAdmin = true;
    await open(tester, '/profile/settings');
    await show(tester, find.text(l.adminTitle));
    await tester.tap(find.text(l.adminTitle));
    await tester.pumpAndSettle();
    expect(find.text('62'), findsOneWidget);
    expect(find.text('7'), findsOneWidget);
    await tester.tap(find.widgetWithText(ChoiceChip, l.adminPeriod(30)));
    await tester.pumpAndSettle();
    expect(find.text('30'), findsOneWidget);
    expect(find.text('5'), findsOneWidget);
    expect(find.text('12'), findsOneWidget);
    store.admin.online = 9;
    await tester.tap(find.byTooltip(l.adminRefresh));
    await tester.pumpAndSettle();
    expect(find.text('9'), findsOneWidget);
  });

  testWidgets('the app says that it is open, only while it is in sight', (
    tester,
  ) async {
    addTearDown(
      () => tester.binding.handleAppLifecycleStateChanged(
        AppLifecycleState.resumed,
      ),
    );
    void become(List<AppLifecycleState> states) =>
        states.forEach(tester.binding.handleAppLifecycleStateChanged);
    await pumpCampusConnect(tester, backend: store);
    expect(store.admin.signals, 1);
    await tester.pump(presenceInterval);
    expect(store.admin.signals, 2);
    become([AppLifecycleState.inactive, AppLifecycleState.hidden]);
    await tester.pump(presenceInterval * 3);
    expect(store.admin.signals, 2);
    become([AppLifecycleState.inactive, AppLifecycleState.resumed]);
    await tester.pump();
    expect(store.admin.signals, 3);
  });

  testWidgets('signed out, it says nothing', (tester) async {
    final out = await pumpCampusConnect(tester, user: null);
    await tester.pump(presenceInterval);
    expect(out.admin.signals, 0);
  });

  testWidgets('accounts: unknown values, search, order and pages', (
    tester,
  ) async {
    store.admin.isAdmin = true;
    await open(tester, '/admin', size: const Size(1200, 900));
    await tester.tap(find.text(l.adminUsers));
    await tester.pumpAndSettle();
    expect(find.textContaining('student0@'), findsOneWidget);
    expect(find.text('${l.username}: ${l.adminUnknown}'), findsOneWidget);
    expect(find.text(l.adminUnknown), findsOneWidget);
    await tester.tap(find.byTooltip(l.adminReverse));
    await tester.pumpAndSettle();
    expect(find.textContaining('student61@'), findsOneWidget);
    await show(tester, find.text(l.adminRange('1', '50', '62')));
    await tester.tap(find.byTooltip(l.adminNext));
    await tester.pumpAndSettle();
    await show(tester, find.text(l.adminRange('51', '62', '62')));
    await show(tester, find.byType(TextField), by: -300);
    await tester.enterText(find.byType(TextField), 'student7@');
    await tester.pump(const Duration(milliseconds: 500));
    await tester.pumpAndSettle();
    expect(find.text(l.adminRange('1', '1', '1')), findsOneWidget);
    await tester.enterText(find.byType(TextField), 'nobody');
    await tester.testTextInput.receiveAction(TextInputAction.search);
    await tester.pumpAndSettle();
    expect(find.text(l.adminNone), findsOneWidget);
  });

  testWidgets('sign-ins say what is incomplete; a failure can be retried', (
    tester,
  ) async {
    store.admin.isAdmin = true;
    await open(tester, '/admin');
    store.admin.failure = const AppFailure(FailureCode.network);
    await tester.tap(find.text(l.adminSignIns));
    await tester.pumpAndSettle();
    await tester.tap(find.text(l.retry));
    await tester.pumpAndSettle();
    expect(find.text(l.adminSucceeded), findsWidgets);
    expect(find.textContaining('Complete since'), findsOneWidget);
    await show(tester, find.text(l.adminEarlier).first);
  });

  for (final language in AppLanguage.values) {
    for (final (size, scale) in [
      (const Size(320, 568), 2.0),
      (const Size(1280, 800), 1.0),
    ]) {
      testWidgets('fits: ${language.name}, ${size.width.toInt()}, x$scale', (
        tester,
      ) async {
        tester.platformDispatcher.textScaleFactorTestValue = scale;
        addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
        store.admin.isAdmin = true;
        await open(tester, '/admin', language: language, size: size);
        expect(tester.takeException(), isNull);
        final l = strings(language);
        for (final page in [l.adminUsers, l.adminSignIns]) {
          final tab = find.widgetWithText(Tab, page);
          await tester.ensureVisible(tab);
          await tester.pumpAndSettle();
          await tester.tap(tab);
          await tester.pumpAndSettle();
          expect(tester.takeException(), isNull);
          await show(tester, find.textContaining('student0@'));
          expect(tester.takeException(), isNull);
        }
      });
    }
  }
}
