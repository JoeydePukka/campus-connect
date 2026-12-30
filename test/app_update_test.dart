import 'package:campus_connect/core/localization/app_language.dart';
import 'package:campus_connect/shared/live/app_update.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart' show TextField;

import 'support.dart';

class _Updates implements AppUpdateSource {
  bool ready = false;
  bool broken = false;
  int restarts = 0;

  @override
  Future<bool> available() async =>
      broken ? throw StateError('offline') : ready;

  @override
  Future<void> restart() async => restarts++;
}

void main() {
  final l = strings(AppLanguage.en);

  testWidgets('a new version is offered without disturbing what is typed', (
    tester,
  ) async {
    final updates = _Updates();
    await pumpCampusConnect(tester, updates: updates);
    await openWriteSheet(tester);
    await tester.enterText(find.byType(TextField), 'half a thought');
    expect(find.text(l.updateReady), findsNothing);

    updates.ready = true;
    await tester.pump(AppUpdate.interval);
    await tester.pumpAndSettle();
    expect(find.text(l.updateReady), findsOneWidget);
    expect(find.text('half a thought'), findsOneWidget);
    Navigator.of(tester.element(find.byType(TextField))).pop();
    await tester.pumpAndSettle();
    expect(updates.restarts, 0, reason: 'only after a tap');
    await tester.tap(find.text(l.updateNow));
    expect(updates.restarts, 1);
  });

  testWidgets('coming back to the app looks again; being offline is harmless', (
    tester,
  ) async {
    final updates = _Updates()..broken = true;
    await pumpCampusConnect(tester, updates: updates);
    expect(find.text(l.updateReady), findsNothing);
    updates
      ..broken = false
      ..ready = true;
    for (final state in [
      AppLifecycleState.inactive,
      AppLifecycleState.hidden,
      AppLifecycleState.inactive,
      AppLifecycleState.resumed,
    ]) {
      tester.binding.handleAppLifecycleStateChanged(state);
    }
    await tester.pumpAndSettle();
    expect(find.text(l.updateReady), findsOneWidget);
  });

  testWidgets('fits a small phone in every language', (tester) async {
    for (final language in AppLanguage.values) {
      await pumpCampusConnect(
        tester,
        language: language,
        size: const Size(320, 568),
        updates: _Updates()..ready = true,
      );
      expect(find.text(strings(language).updateReady), findsOneWidget);
    }
  });
}
