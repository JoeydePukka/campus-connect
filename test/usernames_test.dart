import 'dart:async';
import 'dart:convert';

import 'package:campus_connect/backend/fixtures/fixture_backend.dart';
import 'package:campus_connect/core/errors/app_failure.dart';
import 'package:campus_connect/core/localization/app_language.dart';
import 'package:campus_connect/features/authentication/domain/auth_repository.dart';
import 'package:campus_connect/features/authentication/presentation/check_email.dart';
import 'package:campus_connect/features/authentication/presentation/choose_username_screen.dart';
import 'package:campus_connect/features/authentication/presentation/username_field.dart';
import 'package:campus_connect/features/home/presentation/section_tab.dart';
import 'package:campus_connect/features/photos/domain/photos.dart';
import 'package:campus_connect/features/profile/presentation/person_picture.dart';
import 'package:campus_connect/shared/models/person.dart';
import 'package:campus_connect/shared/widgets/common.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import 'support.dart';

final _picture = base64Decode(
  'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mNk+M9QDwADhgGAWjR9awAAAABJRU5ErkJggg==',
);

class _Gallery implements PhotoDevice {
  List<Uint8List?> next = [_picture];

  @override
  bool get isSupported => true;
  @override
  Future<List<Uint8List?>> pickAvatar() async => next;
  @override
  Future<List<Uint8List?>> pick({
    required bool camera,
    required int max,
  }) async => const [];
}

/// Counts the checks, and can hold the answer back.
class _Server extends FixtureBackend {
  _Server({super.signedInAs}) : super(latency: Duration.zero);
  final checked = <String>[];
  Completer<void>? waits;

  @override
  Future<UsernameStatus> checkUsername(String username) async {
    checked.add(username);
    await waits?.future;
    return super.checkUsername(username);
  }
}

void main() {
  final l = strings(AppLanguage.en);
  final field = find.byType(UsernameField);

  Future<void> tap(WidgetTester tester, Finder what) async {
    await tester.ensureVisible(what);
    await tester.pumpAndSettle();
    await tester.tap(what);
    await tester.pumpAndSettle();
  }

  Future<void> type(WidgetTester tester, String username) async {
    await tester.enterText(field, username);
    await tester.pump(const Duration(milliseconds: 600));
    await tester.pumpAndSettle();
  }

  Future<_Server> openSignUp(WidgetTester tester) async {
    final server = _Server();
    await pumpCampusConnect(tester, user: null, backend: server);
    await tap(tester, find.text(l.needAccount));
    final fields = find.byType(TextFormField);
    await tester.enterText(fields.at(0), 'Dee');
    await tester.enterText(fields.at(2), 'dee@example.invalid');
    await tester.enterText(fields.at(3), 'long enough 1');
    return server;
  }

  group('signing up', () {
    testWidgets('checks once after typing stops, and shows it is checking', (
      tester,
    ) async {
      final server = await openSignUp(tester);
      expect(find.text(l.usernameHelp), findsOneWidget);
      server.waits = Completer();
      for (final part in ['de', 'dee', 'dee_', 'Dee_1']) {
        await tester.enterText(field, part);
        await tester.pump(const Duration(milliseconds: 100));
      }
      expect(server.checked, isEmpty);
      await tester.pump(const Duration(milliseconds: 500));
      expect(server.checked, ['dee_1'], reason: 'in lowercase');
      expect(find.text(l.usernameChecking), findsOneWidget);
      server.waits!.complete();
      await tester.pumpAndSettle();
      expect(find.text(l.usernameAvailable), findsOneWidget);
    });

    testWidgets('an old answer never describes a newer username', (
      tester,
    ) async {
      final server = await openSignUp(tester);
      final slow = server.waits = Completer();
      await tester.enterText(field, 'amina');
      await tester.pump(const Duration(milliseconds: 600));
      server.waits = null;
      await type(tester, 'amina_2');
      expect(find.text(l.usernameAvailable), findsOneWidget);
      slow.complete();
      await tester.pumpAndSettle();
      expect(find.text(l.usernameAvailable), findsOneWidget);
      expect(find.text(l.usernameTaken), findsNothing);
    });

    testWidgets('does not continue with a taken or impossible username', (
      tester,
    ) async {
      final server = await openSignUp(tester);
      for (final (name, message) in [
        ('', l.fieldRequired),
        ('ab', l.usernameHelp),
        ('1abc', l.usernameHelp),
        ('lín', l.usernameHelp),
        ('AMINA', l.usernameTaken),
        ('usx3', l.usernameNotAllowed),
      ]) {
        await type(tester, name);
        await tap(tester, find.text(l.signUp));
        expect(find.text(message), findsWidgets, reason: name);
        expect(find.text(l.signUp), findsOneWidget);
      }
      expect(server.checked, ['amina', 'usx3'], reason: 'not the impossible');
    });

    testWidgets('taken at the last moment: says so and keeps the form', (
      tester,
    ) async {
      final server = await openSignUp(tester);
      await type(tester, 'dee_1');
      expect(find.text(l.usernameAvailable), findsOneWidget);
      server.takenUsernames.add('dee_1');
      await tap(tester, find.text(l.signUp));
      expect(find.text(l.usernameTaken), findsWidgets);
      for (final kept in ['Dee', 'dee_1', 'dee@example.invalid']) {
        expect(find.widgetWithText(TextFormField, kept), findsOneWidget);
      }
      await type(tester, 'dee_2');
      await tap(tester, find.text(l.signUp));
      await tap(tester, tab(l.navProfile));
      expect(find.text(atUsername('dee_2')), findsOneWidget);
      expect(find.text('Dee'), findsWidgets);
    });

    testWidgets('a check that fails does not block, and email still follows', (
      tester,
    ) async {
      final server = await openSignUp(tester);
      server
        ..usernameCheckFails = true
        ..requiresEmailConfirmation = true;
      await type(tester, 'dee_1');
      expect(find.text(l.usernameUnchecked), findsOneWidget);
      await tap(tester, find.text(l.signUp));
      expect(find.byType(CheckEmail), findsWidgets);
    });
  });

  group('an account without a username', () {
    _Server old() => _Server(
      signedInAs: const SessionUser(
        id: 'dev-me',
        name: 'Old Student',
        mustChooseUsername: true,
      ),
    );

    testWidgets('gets no further by address, back button or restart', (
      tester,
    ) async {
      final server = old();
      await pumpCampusConnect(tester, backend: server);
      void locked() {
        expect(find.byType(ChooseUsernameScreen), findsOneWidget);
        expect(find.byType(SectionTab), findsNothing);
      }

      locked();
      final router = GoRouter.of(
        tester.element(find.byType(ChooseUsernameScreen)),
      );
      for (final path in [
        '/home',
        '/anonymous',
        '/messages/dev-chat-1',
        '/profile/settings',
        '/sign-in',
        '/welcome',
        '/loading?from=/home',
        '/new-password',
        '/nowhere',
      ]) {
        router.go(path);
        await tester.pumpAndSettle();
        locked();
      }
      await tester.binding.handlePopRoute();
      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await tester.pumpAndSettle();
      locked();
      for (final text in [l.cancel, l.backToSignIn]) {
        expect(find.text(text), findsNothing);
      }
      await pumpCampusConnect(tester, backend: server, keepStorage: true);
      locked();
    });

    testWidgets('stays until the server confirms, then goes on', (
      tester,
    ) async {
      final server = old();
      await pumpCampusConnect(tester, backend: server);
      final gate = find.byType(ChooseUsernameScreen);
      await tap(tester, find.text(l.continueLabel));
      expect(find.text(l.fieldRequired), findsOneWidget);
      await type(tester, 'usx1');
      await tap(tester, find.text(l.continueLabel));
      expect(gate, findsOneWidget);

      // Taken after the check said it was free.
      await type(tester, 'old_one');
      server.takenUsernames.add('old_one');
      await tap(tester, find.text(l.continueLabel));
      expect(find.text(l.usernameTaken), findsWidgets);
      expect(gate, findsOneWidget);

      // Not checked and not reached: still no way past, but trying again works.
      server
        ..usernameCheckFails = true
        ..profileFailure = const AppFailure(FailureCode.network);
      await type(tester, 'old_two');
      expect(find.text(l.usernameUnchecked), findsOneWidget);
      await tap(tester, find.text(l.continueLabel));
      expect(gate, findsOneWidget);
      expect(find.text(l.errorNetwork), findsOneWidget);
      await tap(tester, find.text(l.retry));
      expect(gate, findsNothing);
      await tap(tester, tab(l.navProfile));
      expect(find.text(atUsername('old_two')), findsOneWidget);
      await pumpCampusConnect(tester, backend: server, keepStorage: true);
      expect(gate, findsNothing);
    });
  });

  group('editing the profile', () {
    Future<(FixtureBackend, _Gallery)> open(WidgetTester tester) async {
      final gallery = _Gallery();
      final backend = await pumpCampusConnect(tester, camera: gallery);
      await tap(tester, tab(l.navProfile));
      await tap(tester, find.text(l.editProfile));
      return (backend, gallery);
    }

    Finder inDialog(Finder what) =>
        find.descendant(of: find.byType(AlertDialog), matching: what);

    testWidgets('changes the name, and shows the username locked', (
      tester,
    ) async {
      await open(tester);
      expect(inDialog(find.text(l.usernameLocked)), findsOneWidget);
      expect(inDialog(find.byType(TextFormField)), findsOneWidget);
      await tester.enterText(inDialog(find.byType(TextFormField)), '  ');
      await tap(tester, find.text(l.save));
      expect(find.text(l.fieldRequired), findsOneWidget);
      await tester.enterText(inDialog(find.byType(TextFormField)), 'New Name');
      await tap(tester, find.text(l.save));
      expect(find.byType(AlertDialog), findsNothing);
      expect(find.text('New Name'), findsOneWidget);
      expect(find.text(atUsername('dev_student')), findsOneWidget);
    });

    testWidgets('adds, replaces and removes a picture, with a preview', (
      tester,
    ) async {
      final (_, gallery) = await open(tester);
      final round = find.byType(RoundPicture);
      expect(find.text(l.avatarRemove), findsNothing);
      await tap(tester, find.text(l.avatarChoose));
      expect(inDialog(round), findsOneWidget, reason: 'preview');
      await tap(tester, find.text(l.cancel));
      expect(round, findsNothing, reason: 'cancelled');

      await tap(tester, find.text(l.editProfile));
      await tap(tester, find.text(l.avatarChoose));
      await tap(tester, find.text(l.save));
      expect(round, findsOneWidget);
      final first = tester.widget<PersonPicture>(find.byType(PersonPicture));

      await tap(tester, find.text(l.editProfile));
      gallery.next = [Uint8List.fromList(_picture)];
      await tap(tester, find.text(l.avatarChoose));
      await tap(tester, find.text(l.save));
      final second = tester.widget<PersonPicture>(find.byType(PersonPicture));
      expect(second.person.avatar, isNot(first.person.avatar));

      await tap(tester, find.text(l.editProfile));
      await tap(tester, find.text(l.avatarRemove));
      await tap(tester, find.text(l.save));
      expect(round, findsNothing);
    });

    testWidgets('a failed upload keeps the choice, and trying again works', (
      tester,
    ) async {
      final (backend, gallery) = await open(tester);
      gallery.next = [null];
      await tap(tester, find.text(l.avatarChoose));
      expect(find.text(l.errorPhotoUnreadable), findsOneWidget);
      gallery.next = [_picture];
      await tap(tester, find.text(l.avatarChoose));
      expect(find.text(l.errorPhotoUnreadable), findsNothing);

      for (final code in [FailureCode.network, FailureCode.permission]) {
        backend.profileFailure = AppFailure(code);
        await tap(tester, find.text(l.save));
        expect(find.text(AppFailure(code).message(l)), findsOneWidget);
        expect(inDialog(find.byType(RoundPicture)), findsOneWidget);
      }
      await tap(tester, find.text(l.save));
      expect(find.byType(AlertDialog), findsNothing);
      expect(find.byType(RoundPicture), findsOneWidget);
    });
  });

  testWidgets('posts, comments, people and friends show name and username', (
    tester,
  ) async {
    await pumpCampusConnect(tester, size: const Size(390, 1600));
    final post = find.textContaining(atUsername('lin_92'));
    expect(post, findsWidgets);
    expect(find.text('Lin (fixture)'), findsWidgets);
    await tap(tester, find.text('Lin (fixture)').first);
    expect(
      find.descendant(
        of: find.byType(BottomSheet),
        matching: find.text(atUsername('lin_92')),
      ),
      findsOneWidget,
    );
  });

  testWidgets('anonymous pages show no username, name or picture', (
    tester,
  ) async {
    final backend = FixtureBackend(
      latency: Duration.zero,
      signedInAs: FixtureBackend.me,
    );
    await backend.uploadAvatar(_picture);
    await backend.updateDisplayName('My Real Name');
    await pumpCampusConnect(
      tester,
      backend: backend,
      size: const Size(390, 1600),
    );
    final thread = (await backend.asBackend().anonymous.fetchThreads()).first;
    await backend.asBackend().anonymous.addComment(thread.id, 'mine');
    await tap(tester, tab(l.navAnonymous));
    void nobody() {
      expect(find.byType(PersonPicture), findsNothing);
      expect(find.byType(RoundPicture), findsNothing);
      expect(find.textContaining('\u2066@'), findsNothing);
      expect(find.textContaining('My Real Name'), findsNothing);
      expect(find.textContaining('(fixture)'), findsNothing);
    }

    nobody();
    await tap(
      tester,
      postButton(l.commentCount(thread.commentCount + 1)).first,
    );
    expect(find.textContaining('mine'), findsWidgets);
    nobody();
  });

  testWidgets('fits a small phone with large text in every language', (
    tester,
  ) async {
    tester.platformDispatcher.textScaleFactorTestValue = 1.6;
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    for (final language in AppLanguage.values) {
      final l = strings(language);
      const size = Size(320, 568);
      await pumpCampusConnect(
        tester,
        user: null,
        language: language,
        size: size,
      );
      await tap(tester, find.text(l.needAccount));
      await type(tester, 'amina');
      expect(find.text(l.usernameTaken), findsOneWidget);
      await pumpCampusConnect(
        tester,
        language: language,
        size: size,
        camera: _Gallery(),
      );
      await tap(tester, tab(l.navProfile));
      await tap(tester, find.text(l.editProfile));
      await tester.ensureVisible(find.text(l.usernameLocked));
      await tap(tester, find.text(l.cancel));
    }
  });
}
