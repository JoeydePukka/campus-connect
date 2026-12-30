import 'package:campus_connect/core/localization/app_language.dart';
import 'package:campus_connect/core/routing/app_router.dart';
import 'package:campus_connect/features/authentication/presentation/auth_screen.dart';
import 'package:campus_connect/features/authentication/presentation/new_password_screen.dart';
import 'package:campus_connect/features/campus_feed/presentation/feed_screen.dart';
import 'package:campus_connect/features/messaging/presentation/messages_screen.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import 'support.dart';

GoRouter router(WidgetTester tester) =>
    ProviderScope.containerOf(tester.element(find.byType(Navigator).first))
        .read(routerProvider);

void main() {
  final l = strings(AppLanguage.en);

  Future<void> tap(WidgetTester tester, String text) async {
    await tester.ensureVisible(find.text(text));
    await tester.tap(find.text(text));
    await tester.pumpAndSettle();
  }

  testWidgets('asks for a link without saying whether the account exists', (
    tester,
  ) async {
    await pumpCampusConnect(tester, user: null);
    await tap(tester, l.forgotPassword);
    expect(find.text(l.password), findsNothing);
    await tap(tester, l.sendResetLink);
    expect(find.text(l.invalidEmail), findsOneWidget);
    await tester.enterText(find.byType(TextFormField), 'a@example.invalid');
    await tap(tester, l.sendResetLink);
    expect(find.text(l.resetLinkSent), findsOneWidget);
    await tap(tester, l.backToSignIn);
    expect(find.text(l.resetLinkSent), findsNothing);
    expect(find.text(l.password), findsOneWidget);
  });

  testWidgets('a reset link leads only to choosing a new password', (
    tester,
  ) async {
    final backend = await pumpCampusConnect(tester, user: null);
    backend.openResetLink();
    await tester.pumpAndSettle();
    expect(find.byType(NewPasswordScreen), findsOneWidget);

    router(tester).go('/messages');
    await tester.pumpAndSettle();
    expect(find.byType(NewPasswordScreen), findsOneWidget);

    final fields = find.byType(TextFormField);
    await tester.enterText(fields.first, 'long enough 1');
    await tester.enterText(fields.last, 'something else');
    await tap(tester, l.savePassword);
    expect(find.text(l.passwordsDiffer), findsOneWidget);

    await tester.enterText(fields.last, 'long enough 1');
    await tap(tester, l.savePassword);
    // The page asked for meanwhile.
    expect(find.byType(MessagesScreen), findsOneWidget);
  });

  testWidgets('can leave the reset page by signing out', (tester) async {
    final backend = await pumpCampusConnect(tester, user: null);
    backend.openResetLink();
    await tester.pumpAndSettle();
    await tap(tester, l.signOut);
    expect(find.byType(AuthScreen), findsOneWidget);
  });

  testWidgets('what emailed links leave in the address is never a page', (
    tester,
  ) async {
    await pumpCampusConnect(tester);
    for (final left in [
      '/access_token=x&type=signup',
      '/error=access_denied&error_code=otp_expired',
    ]) {
      router(tester).go(left);
      await tester.pumpAndSettle();
      expect(find.byType(FeedScreen), findsOneWidget, reason: left);
    }
  });

  for (final language in AppLanguage.values) {
    testWidgets('both pages fit a 320px phone in ${language.tag}', (
      tester,
    ) async {
      final t = strings(language);
      final backend = await pumpCampusConnect(
        tester,
        user: null,
        language: language,
        size: const Size(320, 568),
      );
      await tap(tester, t.forgotPassword);
      expect(find.text(t.forgotPasswordHelp), findsOneWidget);
      backend.openResetLink();
      await tester.pumpAndSettle();
      expect(find.text(t.newPasswordTitle), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets('says so when an emailed link has expired', (tester) async {
    final backend = await pumpCampusConnect(tester);
    backend.openedExpiredLink = true;
    await backend.signOut();
    await tester.pumpAndSettle();
    expect(find.text(l.linkExpired), findsOneWidget);
    await tap(tester, l.forgotPassword);
    expect(find.text(l.linkExpired), findsNothing);
  });
}
