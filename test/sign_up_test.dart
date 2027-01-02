import 'package:campus_connect/backend/fixtures/fixture_backend.dart';
import 'package:campus_connect/core/errors/app_failure.dart';
import 'package:campus_connect/core/localization/app_language.dart';
import 'package:campus_connect/features/authentication/presentation/check_email.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'support.dart';

class _Refusing extends FixtureBackend {
  _Refusing() : super(latency: Duration.zero);

  @override
  Future<void> resendConfirmation(String email) async =>
      throw const AppFailure(FailureCode.rateLimited);
}

class _Unconfirmed extends FixtureBackend {
  _Unconfirmed() : super(latency: Duration.zero);

  @override
  Future<void> signIn({
    required String email,
    required String password,
  }) async => throw const AppFailure(FailureCode.confirmEmail);
}

void main() {
  testWidgets('after signing up, says to check the email and offers sign-in', (
    tester,
  ) async {
    final l = strings(AppLanguage.en);
    final backend = await pumpCampusConnect(tester, user: null);
    backend.requiresEmailConfirmation = true;
    Future<void> tap(String text) async {
      await tester.ensureVisible(find.text(text));
      await tester.tap(find.text(text));
      await tester.pumpAndSettle();
    }

    await tap(l.needAccount);
    final fields = find.byType(TextFormField);
    await tester.enterText(fields.at(0), 'Dee');
    await tester.enterText(fields.at(1), 'dee_01');
    await tester.enterText(fields.at(2), 'dee@example.invalid');
    await tester.enterText(fields.at(3), 'long enough 1');
    await tap(l.signUp);

    final popup = find.byType(AlertDialog);
    Finder inPopup(String text) =>
        find.descendant(of: popup, matching: find.text(text));
    expect(inPopup(l.checkEmailTitle), findsOneWidget);
    expect(inPopup(l.checkEmailSpam), findsOneWidget);
    expect(inPopup('dee@example.invalid'), findsOneWidget);
    await tester.ensureVisible(inPopup(l.checkEmailAgain));
    await tester.tap(inPopup(l.checkEmailAgain));
    await tester.pumpAndSettle();
    expect(backend.confirmationsResent, ['dee@example.invalid']);
    expect(inPopup(l.checkEmailSent), findsOneWidget);
    await tester.tap(inPopup(l.checkEmailDone));
    await tester.pumpAndSettle();

    // It stays on the sign-in page after the pop-up is closed.
    expect(popup, findsNothing);
    expect(find.byType(CheckEmail), findsOneWidget);
    // Nothing left to tap a second time, and the address is kept.
    expect(find.text(l.signUp), findsNothing);
    expect(find.text(l.signIn), findsOneWidget);
    expect(
      find.widgetWithText(TextFormField, 'dee@example.invalid'),
      findsOneWidget,
    );
  });

  testWidgets('the code from the email confirms and signs in', (tester) async {
    final l = strings(AppLanguage.en);
    final backend = await pumpCampusConnect(tester, user: null);
    backend.requiresEmailConfirmation = true;
    await tester.ensureVisible(find.text(l.needAccount));
    await tester.tap(find.text(l.needAccount));
    await tester.pumpAndSettle();
    final fields = find.byType(TextFormField);
    await tester.enterText(fields.at(0), 'Dee');
    await tester.enterText(fields.at(1), 'dee_01');
    await tester.enterText(fields.at(2), 'dee@example.invalid');
    await tester.enterText(fields.at(3), 'long enough 1');
    await tester.ensureVisible(find.text(l.signUp));
    await tester.tap(find.text(l.signUp));
    await tester.pumpAndSettle();

    final popup = find.byType(AlertDialog);
    final code = find.descendant(of: popup, matching: find.byType(TextField));
    Future<void> confirm(String text) async {
      await tester.enterText(code, text);
      final button = find.descendant(
        of: popup,
        matching: find.text(l.checkEmailConfirm),
      );
      await tester.ensureVisible(button);
      await tester.tap(button);
      await tester.pumpAndSettle();
    }

    await confirm('12');
    expect(find.text(l.codeWrong), findsOneWidget);
    await confirm('654321');
    expect(find.text(l.codeWrong), findsOneWidget);
    // Pasted with spaces, in Arabic digits.
    await confirm(' ١٢٣ ٤٥٦ ');
    expect(popup, findsNothing);
    expect(find.byType(CheckEmail), findsNothing);
    expect(find.text(l.signIn), findsNothing);
  });

  testWidgets('signing in before confirming sends a new code by itself', (
    tester,
  ) async {
    final l = strings(AppLanguage.en);
    final backend = _Unconfirmed();
    await pumpCampusConnect(tester, user: null, backend: backend);
    final fields = find.byType(TextFormField);
    await tester.enterText(fields.at(0), 'dee@example.invalid');
    await tester.enterText(fields.at(1), 'long enough 1');
    await tester.ensureVisible(find.text(l.signIn));
    await tester.tap(find.text(l.signIn));
    await tester.pumpAndSettle();

    expect(find.byType(AlertDialog), findsOneWidget);
    expect(backend.confirmationsResent, ['dee@example.invalid']);
    expect(find.text(l.checkEmailSent), findsOneWidget);
  });

  testWidgets('a refused resend is shown as an error, not as sent', (
    tester,
  ) async {
    final l = strings(AppLanguage.en);
    final backend = _Refusing()..requiresEmailConfirmation = true;
    await pumpCampusConnect(tester, user: null, backend: backend);
    await tester.ensureVisible(find.text(l.needAccount));
    await tester.pumpAndSettle();
    await tester.tap(find.text(l.needAccount));
    await tester.pumpAndSettle();
    final fields = find.byType(TextFormField);
    await tester.enterText(fields.at(0), 'Dee');
    await tester.enterText(fields.at(1), 'dee_01');
    await tester.enterText(fields.at(2), 'dee@example.invalid');
    await tester.enterText(fields.at(3), 'long enough 1');
    await tester.ensureVisible(find.text(l.signUp));
    await tester.tap(find.text(l.signUp));
    await tester.pumpAndSettle();

    final again = find.descendant(
      of: find.byType(AlertDialog),
      matching: find.text(l.checkEmailAgain),
    );
    await tester.ensureVisible(again);
    await tester.tap(again);
    await tester.pumpAndSettle();
    expect(find.text(l.checkEmailSent), findsNothing);
    expect(
      find.text(const AppFailure(FailureCode.rateLimited).message(l)),
      findsOneWidget,
    );
  });

  testWidgets('the pop-up fits a small phone in every language', (
    tester,
  ) async {
    tester.platformDispatcher.textScaleFactorTestValue = 1.6;
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    for (final language in AppLanguage.values) {
      await pumpCampusConnect(
        tester,
        user: null,
        language: language,
        size: const Size(320, 568),
      );
      showCheckEmail(
        tester.element(find.byType(Scaffold).first),
        'a.rather.long.address@example.invalid',
      );
      await tester.pumpAndSettle();
      final l = strings(language);
      expect(find.text(l.checkEmailTitle), findsOneWidget);
      await tester.tap(find.text(l.checkEmailDone));
      await tester.pumpAndSettle();
    }
  });
}
