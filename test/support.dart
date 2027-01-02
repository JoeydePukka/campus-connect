import 'package:campus_connect/app.dart';
import 'package:campus_connect/backend/backend_providers.dart';
import 'package:campus_connect/backend/fixtures/fixture_backend.dart';
import 'package:campus_connect/core/config/app_config.dart';
import 'package:campus_connect/core/localization/app_language.dart';
import 'package:campus_connect/core/localization/preferences_controller.dart';
import 'package:campus_connect/features/anonymous/domain/anonymous_repository.dart';
import 'package:campus_connect/features/groups/domain/qr.dart';
import 'package:campus_connect/features/groups/presentation/groups_providers.dart';
import 'package:campus_connect/features/home/presentation/section_tab.dart';
import 'package:campus_connect/features/notifications/domain/notifications_repository.dart';
import 'package:campus_connect/features/photos/domain/photos.dart';
import 'package:campus_connect/features/photos/presentation/photo_providers.dart';
import 'package:campus_connect/features/push/domain/push.dart';
import 'package:campus_connect/features/stickers/domain/stickers.dart';
import 'package:campus_connect/features/stickers/presentation/sticker_view.dart';
import 'package:campus_connect/features/push/presentation/push_controller.dart';
import 'package:campus_connect/features/voice/domain/voice.dart';
import 'package:campus_connect/features/voice/presentation/voice_player.dart';
import 'package:campus_connect/l10n/generated/app_localizations.dart';
import 'package:campus_connect/shared/live/app_update.dart';
import 'package:campus_connect/shared/models/person.dart';
import 'package:campus_connect/shared/widgets/post_surface.dart';
import 'package:campus_connect/shared/widgets/write_sheet.dart';
import 'package:material_ui/material_ui.dart' show Icons, Material;
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Starts the whole app on fixtures, signed in unless told otherwise.
Future<FixtureBackend> pumpCampusConnect(
  WidgetTester tester, {
  AppLanguage? language = AppLanguage.en,
  Size size = const Size(390, 844),
  SessionUser? user = FixtureBackend.me,
  bool keepStorage = false,
  FixtureBackend? backend,
  AnonymousRepository? anonymous,
  NotificationsRepository? notifications,
  PhotoDevice? camera,
  StickerDevice? stickerDevice,
  VoiceDevice? microphone,
  QrDevice? qrDevice,
  AppUpdateSource? updates,
  PushDevice? pushDevice,
  bool developmentBanner = true,
}) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  if (!keepStorage) {
    SharedPreferences.setMockInitialValues({
      'interface_language': ?language?.tag,
    });
  }
  backend ??= FixtureBackend(latency: Duration.zero, signedInAs: user);
  await tester.pumpWidget(
    ProviderScope(
      key: UniqueKey(),
      retry: (_, _) => null,
      overrides: [
        appConfigProvider.overrideWithValue(
          developmentBanner
              ? const AppConfig(useFixtures: true)
              : const AppConfig(supabaseUrl: 'test', supabaseKey: 'test'),
        ),
        backendProvider.overrideWithValue(
          backend.asBackend(anonymous: anonymous, notifications: notifications),
        ),
        if (updates != null) appUpdateSourceProvider.overrideWithValue(updates),
        if (qrDevice != null) qrDeviceProvider.overrideWithValue(qrDevice),
        if (camera != null) photoDeviceProvider.overrideWithValue(camera),
        if (microphone != null)
          voiceDeviceProvider.overrideWithValue(microphone),
        if (stickerDevice != null)
          stickerDeviceProvider.overrideWithValue(stickerDevice),
        if (pushDevice != null)
          pushDeviceProvider.overrideWithValue(pushDevice),
        systemLocaleProvider.overrideWithValue(const Locale('en')),
        sharedPreferencesProvider.overrideWithValue(
          await SharedPreferences.getInstance(),
        ),
      ],
      child: const CampusConnectApp(),
    ),
  );
  await tester.pumpAndSettle();
  return backend;
}

AppLocalizations strings(AppLanguage language) =>
    lookupAppLocalizations(language.locale);

/// A small button on a coloured post, by what it says in full.
Finder postButton(String description) => find.byWidgetPredicate(
  (w) => w is PostButton && w.description == description,
);

/// A section in the bar, rail or sidebar. The bar shows only the chosen name.
Finder tab(String label) =>
    find.byWidgetPredicate((w) => w is SectionTab && w.label == label);

/// Opens the writing sheet on Home or Anonymous.
Future<void> openWriteSheet(WidgetTester tester) async {
  await tester.tap(find.byType(WriteButton));
  await tester.pumpAndSettle();
}

/// The bubble of the first comment that shows [text].
Finder bubbleOf(String text) => find
    .ancestor(of: find.text(text).first, matching: find.byType(Material))
    .first;

/// Reply, on posts and on comments.
final replyButtons = find.byIcon(Icons.reply);
