import 'package:campus_connect/core/localization/app_language.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support.dart';

final _l = strings(AppLanguage.en);

void main() {
  testWidgets('a new post appears by itself, once', (tester) async {
    final store = await pumpCampusConnect(tester);
    store.receivePost('Free pizza at the gate');
    store.receivePost('Second post');
    await tester.pump(const Duration(milliseconds: 600));
    await tester.pumpAndSettle();
    expect(find.textContaining('Free pizza'), findsOneWidget);
    expect(find.text('Second post'), findsOneWidget);
  });

  testWidgets('a draft survives new posts', (tester) async {
    final store = await pumpCampusConnect(tester);
    await openWriteSheet(tester);
    await tester.enterText(find.byType(EditableText), 'my draft');
    store.receivePost('Interrupting');
    await tester.pump(const Duration(milliseconds: 600));
    await tester.pumpAndSettle();
    expect(find.text('Interrupting'), findsOneWidget);
    expect(find.text('my draft'), findsOneWidget);
  });

  testWidgets('an anonymous comment appears in the open discussion', (
    tester,
  ) async {
    final store = await pumpCampusConnect(tester);
    await tester.tap(tab(_l.navAnonymous));
    await tester.pumpAndSettle();
    await tester.tap(postButton(_l.commentCount(1)));
    await tester.pumpAndSettle();
    store.receiveAnonymousComment('Me too');
    await tester.pump(const Duration(milliseconds: 600));
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(
      find.text('Me too'),
      100,
      scrollable: find.byType(Scrollable).last,
    );
    expect(find.text('Me too'), findsOneWidget);
  });

  testWidgets('coming back to the app shows what was missed', (tester) async {
    final store = await pumpCampusConnect(tester);
    store.receivePost('While you were away', announced: false);
    await tester.pump(const Duration(seconds: 1));
    expect(find.text('While you were away'), findsNothing);
    for (final state in [
      AppLifecycleState.inactive,
      AppLifecycleState.hidden,
      AppLifecycleState.inactive,
      AppLifecycleState.resumed,
    ]) {
      tester.binding.handleAppLifecycleStateChanged(state);
    }
    await tester.pumpAndSettle();
    expect(find.text('While you were away'), findsOneWidget);
  });
}
