import 'package:campus_connect/app.dart';
import 'package:campus_connect/backend/backend_providers.dart';
import 'package:campus_connect/backend/fixtures/fixture_backend.dart';
import 'package:campus_connect/core/localization/app_language.dart';
import 'package:campus_connect/core/localization/preferences_controller.dart';
import 'package:campus_connect/features/authentication/presentation/auth_screen.dart';
import 'package:campus_connect/features/authentication/presentation/new_password_screen.dart';
import 'package:campus_connect/features/push/domain/push.dart';
import 'package:campus_connect/features/push/presentation/push_card.dart';
import 'package:campus_connect/features/push/presentation/push_controller.dart';
import 'package:campus_connect/l10n/generated/app_localizations.dart';
import 'package:campus_connect/shared/models/person.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'support.dart';

class _Phone implements PushDevice {
  _Phone({this.current = PushStatus.off});
  PushStatus current;
  bool allows = true;
  bool serviceBlocked = false;
  final calls = <String>[];

  static const _address = (endpoint: 'here', p256dh: 'p', auth: 'a');

  @override
  Future<PushStatus> status() async => current;
  @override
  Future<bool> allowed() async => allows;
  @override
  Future<bool> ask() async {
    calls.add('ask');
    if (!allows) current = PushStatus.blocked;
    return allows;
  }

  @override
  Future<PushSubscription> subscribe(String publicKey) async {
    calls.add('subscribe');
    if (serviceBlocked) throw Exception('push service error');
    current = PushStatus.on;
    return _address;
  }

  @override
  Future<PushSubscription?> existing() async =>
      current == PushStatus.on ? _address : null;
  @override
  Future<void> unsubscribe() async => current = PushStatus.off;
}

void main() {
  Future<FixtureBackend> pump(
    WidgetTester tester,
    _Phone phone, {
    AppLanguage language = AppLanguage.en,
    bool invitation = false,
  }) async {
    tester.view.physicalSize = const Size(320, 640);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final backend = FixtureBackend(
      latency: Duration.zero,
      signedInAs: FixtureBackend.me,
    );
    SharedPreferences.setMockInitialValues({});
    final storage = await SharedPreferences.getInstance();
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          sharedPreferencesProvider.overrideWithValue(storage),
          backendProvider.overrideWithValue(backend.asBackend()),
          pushDeviceProvider.overrideWithValue(phone),
        ],
        child: MaterialApp(
          locale: language.locale,
          supportedLocales: AppLocalizations.supportedLocales,
          localizationsDelegates: const [
            AppLocalizations.delegate,
            ...GlobalMaterialLocalizations.delegates,
          ],
          home: Scaffold(
            body: SingleChildScrollView(
              child: PushCard(asInvitation: invitation),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    return backend;
  }

  final l = strings(AppLanguage.en);

  testWidgets('turns on and off', (tester) async {
    final phone = _Phone();
    final backend = await pump(tester, phone);
    await tester.tap(find.text(l.pushTurnOn));
    await tester.pumpAndSettle();
    expect(phone.calls, ['ask', 'subscribe']);
    expect(find.text(l.pushOn), findsOneWidget);
    expect(backend.pushDevices, {'here'});

    await tester.tap(find.text(l.pushTurnOff));
    await tester.pumpAndSettle();
    expect(find.text(l.pushOff), findsOneWidget);
    expect(backend.pushDevices, isEmpty);
  });

  testWidgets('a refusal is explained and nothing is saved', (tester) async {
    final phone = _Phone()..allows = false;
    final backend = await pump(tester, phone);
    await tester.tap(find.text(l.pushTurnOn));
    await tester.pumpAndSettle();
    expect(find.text(l.pushBlocked), findsOneWidget);
    expect(phone.calls, ['ask']);
    expect(backend.pushDevices, isEmpty);
  });

  testWidgets('a blocked service is explained and can be retried', (
    tester,
  ) async {
    final phone = _Phone()..serviceBlocked = true;
    await pump(tester, phone);
    await tester.tap(find.text(l.pushTurnOn));
    await tester.pumpAndSettle();
    expect(find.text(l.errorPushUnavailable), findsOneWidget);
    expect(find.text(l.pushTurnOn), findsOneWidget);
  });

  testWidgets('a device that is on tells the server its address again', (
    tester,
  ) async {
    final backend = await pump(tester, _Phone(current: PushStatus.on));
    expect(backend.pushDevices, {'here'});
  });

  testWidgets('signing out stops notifications on this device', (tester) async {
    final phone = _Phone(current: PushStatus.on);
    final backend = await pump(tester, phone);
    await ProviderScope.containerOf(tester.element(find.byType(PushCard)))
        .read(pushProvider.notifier)
        .signOut();
    await tester.pumpAndSettle();
    expect(phone.current, PushStatus.off);
    expect(backend.pushDevices, isEmpty);
  });

  group('after signing out and in again', () {
    Future<(FixtureBackend, _Phone)> signOut(
      WidgetTester tester, {
      bool turnedOff = false,
    }) async {
      final phone = _Phone(current: PushStatus.on);
      final backend = await pumpCampusConnect(tester, pushDevice: phone);
      final push = ProviderScope.containerOf(
        tester.element(find.byType(CampusConnectApp)),
      ).read(pushProvider.notifier);
      if (turnedOff) await push.turnOff();
      await push.signOut();
      await tester.pumpAndSettle();
      expect(phone.current, PushStatus.off);
      expect(backend.pushDevices, isEmpty);
      return (backend, phone);
    }

    Future<void> signIn(WidgetTester tester, _Phone phone, SessionUser user) =>
        pumpCampusConnect(
          tester,
          user: user,
          pushDevice: phone,
          keepStorage: true,
        );

    testWidgets('the same student gets them back without being asked', (
      tester,
    ) async {
      final (_, phone) = await signOut(tester);
      await signIn(tester, phone, FixtureBackend.me);
      expect(phone.current, PushStatus.on);
      expect(phone.calls, ['subscribe']);
    });

    testWidgets('another student does not', (tester) async {
      final (_, phone) = await signOut(tester);
      const other = SessionUser(id: 'someone-else', name: 'Other');
      await signIn(tester, phone, other);
      expect(phone.current, PushStatus.off);
      expect(phone.calls, isEmpty);
    });

    testWidgets('nor someone who turned them off', (tester) async {
      final (_, phone) = await signOut(tester, turnedOff: true);
      await signIn(tester, phone, FixtureBackend.me);
      expect(phone.calls, isEmpty);
    });

    testWidgets('nor where permission was taken away', (tester) async {
      final (_, phone) = await signOut(tester);
      phone.allows = false;
      await signIn(tester, phone, FixtureBackend.me);
      expect(phone.calls, isEmpty);
    });

    testWidgets('a blocked service leaves the button to try again', (
      tester,
    ) async {
      final (_, phone) = await signOut(tester);
      phone.serviceBlocked = true;
      await signIn(tester, phone, FixtureBackend.me);
      expect(phone.current, PushStatus.off);
      expect(tester.takeException(), isNull);
    });
  });

  group('in the whole app, notifications stop when', () {
    testWidgets('signing out on the new-password page', (tester) async {
      final phone = _Phone(current: PushStatus.on);
      final backend = await pumpCampusConnect(tester, pushDevice: phone);
      expect(backend.pushDevices, {'here'});
      backend.openResetLink();
      await tester.pumpAndSettle();
      expect(find.byType(NewPasswordScreen), findsOneWidget);
      await tester.ensureVisible(find.text(l.signOut));
      await tester.tap(find.text(l.signOut));
      await tester.pumpAndSettle();
      expect(find.byType(AuthScreen), findsOneWidget);
      expect(phone.current, PushStatus.off);
      expect(backend.pushDevices, isEmpty);
    });

    testWidgets('the session ends without anyone signing out', (tester) async {
      final phone = _Phone(current: PushStatus.on);
      final backend = await pumpCampusConnect(tester, pushDevice: phone);
      await backend.asBackend().auth.signOut();
      await tester.pumpAndSettle();
      expect(find.byType(AuthScreen), findsOneWidget);
      expect(phone.current, PushStatus.off);
    });

    testWidgets('the app opens after the session has ended', (tester) async {
      final phone = _Phone(current: PushStatus.on);
      await pumpCampusConnect(tester, user: null, pushDevice: phone);
      expect(phone.current, PushStatus.off);
    });
  });

  for (final session in [
    const Stream<SessionUser?>.empty(),
    Stream<SessionUser?>.error('offline'),
  ]) {
    test('an unknown session is not a sign-out', () async {
      final phone = _Phone(current: PushStatus.on);
      final container = ProviderContainer(
        retry: (_, _) => null,
        overrides: [
          sessionProvider.overrideWith((_) => session),
          pushDeviceProvider.overrideWithValue(phone),
        ],
      );
      addTearDown(container.dispose);
      container.listen(pushProvider, (_, _) {});
      await pumpEventQueue();
      expect(phone.current, PushStatus.on);
    });
  }

  testWidgets('the invitation shows only when there is something to do', (
    tester,
  ) async {
    for (final status in PushStatus.values) {
      await tester.pumpWidget(const SizedBox());
      await pump(tester, _Phone(current: status), invitation: true);
      final useful = status == PushStatus.off || status == PushStatus.install;
      expect(find.text(l.pushTitle), useful ? findsOneWidget : findsNothing);
    }
  });

  for (final language in AppLanguage.values) {
    testWidgets('every state fits a small phone in ${language.tag}', (
      tester,
    ) async {
      for (final status in PushStatus.values) {
        await tester.pumpWidget(const SizedBox());
        await pump(tester, _Phone(current: status), language: language);
        expect(find.text(strings(language).pushTitle), findsOneWidget);
        expect(tester.takeException(), isNull);
      }
    });
  }
}
