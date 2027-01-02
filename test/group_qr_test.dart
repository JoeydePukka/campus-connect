import 'dart:typed_data';

import 'package:campus_connect/app.dart';
import 'package:campus_connect/backend/fixtures/fixture_backend.dart';
import 'package:campus_connect/core/localization/app_language.dart';
import 'package:campus_connect/core/routing/app_router.dart';
import 'package:campus_connect/features/authentication/presentation/choose_username_screen.dart';
import 'package:campus_connect/features/groups/domain/groups_repository.dart';
import 'package:campus_connect/features/groups/domain/qr.dart';
import 'package:campus_connect/features/groups/presentation/group_qr_screens.dart';
import 'package:campus_connect/shared/models/person.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'support.dart';

class _Scanner implements QrDevice {
  String? sees;
  final shared = <Uint8List>[];
  @override
  bool get isSupported => true;
  @override
  Future<String?> scan(ScannerWords words) async => sees;
  @override
  Future<void> share(Uint8List picture, String fileName) async =>
      shared.add(picture);
}

void main() {
  final l = strings(AppLanguage.en);
  const film = 'Film club (fixture)';
  const running = 'Running (fixture)';
  const closed = 'Class of 2027 (fixture)';
  final wrong = 'f' * 32;

  Future<FixtureBackend> openGroups(WidgetTester tester, _Scanner qr) async {
    final backend = await pumpCampusConnect(tester, qrDevice: qr);
    await tester.tap(tab(l.navGroups));
    await tester.pumpAndSettle();
    return backend;
  }

  Future<void> press(WidgetTester tester, Finder what) async {
    await tester.ensureVisible(what.last);
    await tester.pumpAndSettle();
    await tester.tap(what.last);
    await tester.pumpAndSettle();
  }

  void go(WidgetTester tester, String page) =>
      ProviderScope.containerOf(tester.element(find.byType(CampusConnectApp)))
          .read(routerProvider)
          .go(page);

  test('the address in a code is the app itself, with nothing else', () {
    final code = '0a' * 16;
    String link(String app) => '${groupCodeLink(code, app: Uri.parse(app))}';
    expect(
      link('https://www.mycampusconnect.app/?x=1#/groups/g/qr'),
      'https://www.mycampusconnect.app/#/join/$code',
    );
    expect(
      link('https://example.github.io/campus-connect/#/groups'),
      'https://example.github.io/campus-connect/#/join/$code',
    );
    expect(
      link('file:///data/app/'),
      'https://mycampusconnect.app/#/join/$code',
    );
  });

  test('only a group code is taken from what was scanned', () {
    final code = '0a' * 16;
    expect(groupCodeIn(' https://any.example/#/join/$code\n'), code);
    for (final other in [
      '',
      code,
      'https://www.mycampusconnect.app/',
      'https://www.mycampusconnect.app/#/join/',
      'https://www.mycampusconnect.app/#/join/$code/../../admin',
      'https://www.mycampusconnect.app/#/join/${code.toUpperCase()}',
      'https://www.mycampusconnect.app/#/admin',
      'https://u.wechat.com/abc',
      'WIFI:S:campus;T:WPA;P:secret;;',
      '::not an address::',
    ]) {
      expect(groupCodeIn(other), isNull, reason: other);
    }
  });

  testWidgets('scan a code, see the group, join', (tester) async {
    final qr = _Scanner();
    final backend = await openGroups(tester, qr);
    final code = backend.groups.codeFor(running);
    qr.sees = '${groupCodeLink(code)}';
    await press(tester, find.text(l.groupScan));
    expect(find.byType(JoinGroupScreen), findsOneWidget);
    expect(find.text(running), findsOneWidget);
    expect(await backend.groups.mine(), hasLength(1), reason: 'not yet in');
    await press(tester, find.text(l.groupJoin));
    expect(find.byType(JoinGroupScreen), findsNothing);
    expect(find.text(l.groupOfficialNotice), findsOneWidget);
    expect((await backend.groups.mine()).last.role, GroupRole.member);
  });

  testWidgets('a member who scans goes straight in', (tester) async {
    final qr = _Scanner();
    final backend = await openGroups(tester, qr);
    qr.sees = '${groupCodeLink(backend.groups.codeFor(film))}';
    await press(tester, find.text(l.groupScan));
    expect(find.text('Film on Friday at 7'), findsOneWidget);
    expect((await backend.groups.mine()).single.role, GroupRole.owner);
  });

  testWidgets('other codes, a closed scanner and codes that ended', (
    tester,
  ) async {
    final qr = _Scanner();
    await openGroups(tester, qr);
    await press(tester, find.text(l.groupScan));
    expect(find.byType(SnackBar), findsNothing);
    qr.sees = 'https://u.wechat.com/abc';
    await press(tester, find.text(l.groupScan));
    expect(find.text(l.groupScanOther), findsOneWidget);
    expect(find.byType(JoinGroupScreen), findsNothing);
    qr.sees = '${groupCodeLink(wrong)}';
    await press(tester, find.text(l.groupScan));
    expect(find.text(l.groupQrDead), findsOneWidget);
    expect(find.text(l.groupJoin), findsNothing);
  });

  testWidgets('a code that is reset while the page is open', (tester) async {
    final qr = _Scanner();
    final backend = await openGroups(tester, qr);
    final code = backend.groups.codeFor(closed);
    go(tester, '/join/$code');
    await tester.pumpAndSettle();
    expect(find.text(closed), findsOneWidget);
    backend.groups.endCode(closed);
    await press(tester, find.byType(FilledButton));
    expect(find.text(l.groupQrDead), findsOneWidget);
  });

  testWidgets('show, send and reset the code of a group', (tester) async {
    final qr = _Scanner();
    final backend = await openGroups(tester, qr);
    await press(tester, find.text(film));
    await press(tester, find.byTooltip(l.groupQr));
    final painted = find.byWidgetPredicate(
      (w) => w is CustomPaint && w.painter is QrPainter,
    );
    String shown() =>
        (tester.widget<CustomPaint>(painted).painter! as QrPainter).text;
    final first = shown();
    expect(groupCodeIn(first), backend.groups.codeFor(film));
    expect(find.text(film), findsOneWidget);

    await tester.ensureVisible(find.text(l.groupQrShare));
    await tester.runAsync(() async {
      await tester.tap(find.text(l.groupQrShare));
      await Future<void>.delayed(const Duration(milliseconds: 500));
    });
    await tester.pumpAndSettle();
    expect(qr.shared.single.take(4), [0x89, 0x50, 0x4E, 0x47], reason: 'PNG');

    await press(tester, find.text(l.groupQrReset));
    await press(tester, find.widgetWithText(FilledButton, l.groupQrReset));
    expect(shown(), isNot(first));
  });

  testWidgets('ordinary members share public groups only', (tester) async {
    final backend = await openGroups(tester, _Scanner());
    Future<void> open(String name) async {
      final id = await backend.groups.joinByCode(backend.groups.codeFor(name));
      go(tester, '/groups/$id');
      await tester.pumpAndSettle();
    }

    await open(closed);
    expect(find.byTooltip(l.groupMembers), findsOneWidget);
    expect(find.byTooltip(l.groupQr), findsNothing);
    await open(running);
    await press(tester, find.byTooltip(l.groupQr));
    expect(find.text(l.groupQrCopy), findsOneWidget);
    expect(find.text(l.groupQrReset), findsNothing);
  });

  testWidgets('someone who is signed out signs in and then sees the group', (
    tester,
  ) async {
    final backend = await pumpCampusConnect(tester, user: null);
    go(tester, '/join/${backend.groups.codeFor(running)}');
    await tester.pumpAndSettle();
    expect(find.byType(JoinGroupScreen), findsNothing);
    await backend.signIn(email: 'a@b.c', password: 'x');
    await tester.pumpAndSettle();
    expect(find.byType(JoinGroupScreen), findsOneWidget);
    expect(find.text(running), findsOneWidget);
  });

  testWidgets('someone new: language, sign-up, email code, then the group', (
    tester,
  ) async {
    final backend = await pumpCampusConnect(tester, language: null, user: null);
    backend.requiresEmailConfirmation = true;
    go(tester, '/join/${backend.groups.codeFor(running)}');
    await tester.pumpAndSettle();
    expect(find.text(l.chooseLanguage), findsOneWidget);
    await press(tester, find.text(l.continueLabel));
    await press(tester, find.text(l.needAccount));
    final fields = find.byType(TextFormField);
    for (final (i, text) in [
      'Dee',
      'dee_01',
      'dee@example.invalid',
      'long enough 1',
    ].indexed) {
      await tester.enterText(fields.at(i), text);
    }
    await press(tester, find.text(l.signUp));
    await tester.enterText(
      find.descendant(
        of: find.byType(AlertDialog),
        matching: find.byType(TextField),
      ),
      FixtureBackend.confirmationCode,
    );
    await press(tester, find.text(l.checkEmailConfirm));
    expect(find.byType(AlertDialog), findsNothing);
    expect(find.byType(JoinGroupScreen), findsOneWidget);
    expect(find.text(running), findsOneWidget);
    await press(tester, find.text(l.groupJoin));
    expect(find.text(l.groupOfficialNotice), findsOneWidget);
  });

  testWidgets('choosing a username comes first, and then the group', (
    tester,
  ) async {
    final backend = FixtureBackend(
      latency: Duration.zero,
      signedInAs: const SessionUser(
        id: 'dev-me',
        name: 'Old Student',
        mustChooseUsername: true,
      ),
    );
    await pumpCampusConnect(tester, backend: backend);
    go(tester, '/join/${backend.groups.codeFor(running)}');
    await tester.pumpAndSettle();
    expect(find.byType(ChooseUsernameScreen), findsOneWidget);
    await backend.chooseUsername('old_student');
    await tester.pumpAndSettle();
    expect(find.byType(JoinGroupScreen), findsOneWidget);
  });

  for (final language in [AppLanguage.ar, AppLanguage.fr]) {
    testWidgets('fits a small phone with large text, $language', (
      tester,
    ) async {
      tester.platformDispatcher.textScaleFactorTestValue = 1.6;
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      final backend = await pumpCampusConnect(
        tester,
        language: language,
        size: const Size(320, 568),
        qrDevice: _Scanner(),
      );
      final id = (await backend.groups.mine()).single.id;
      for (final page in [
        '/groups',
        '/groups/$id',
        '/groups/$id/qr',
        '/join/${backend.groups.codeFor(running)}',
        '/join/$wrong',
      ]) {
        go(tester, page);
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull, reason: page);
      }
    });
  }
}
