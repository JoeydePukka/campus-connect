import 'package:campus_connect/core/localization/app_language.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'support.dart';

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
    await tester.enterText(fields.at(1), 'dee@example.invalid');
    await tester.enterText(fields.at(2), 'long enough 1');
    await tap(l.signUp);

    expect(find.text(l.confirmEmail), findsOneWidget);
    // Nothing left to tap a second time, and the address is kept.
    expect(find.text(l.signUp), findsNothing);
    expect(find.text(l.signIn), findsOneWidget);
    expect(find.text('dee@example.invalid'), findsOneWidget);
  });
}
