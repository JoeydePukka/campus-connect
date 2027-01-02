// The design with sample data only, for reviewing colours. Not part of the app.
//
//   flutter run -d chrome -t tool/design_preview.dart
//
// Add ?board to the address for the colour board, or ?photos for posts with
// drawn sample photos, or ?stickers for comments with stickers,
// or ?photoonly for photos without words, or ?avatar for a drawn profile picture, ?new to start signed out, or ?claim without a username. Appearance and language are
// changed in Settings, as in the app.
import 'dart:async';
import 'dart:ui' as ui;

import 'package:campus_connect/features/profile/domain/interest.dart';
import 'package:campus_connect/features/messaging/domain/chat_theme.dart';
import 'package:campus_connect/app.dart';
import 'package:campus_connect/backend/backend_providers.dart';
import 'package:campus_connect/backend/fixtures/fixture_backend.dart';
import 'package:campus_connect/core/config/app_config.dart';
import 'package:campus_connect/core/localization/preferences_controller.dart';
import 'package:campus_connect/core/theme/app_theme.dart';
import 'package:campus_connect/shared/models/person.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  if (Uri.base.queryParameters.containsKey('board')) {
    return runApp(const _Board());
  }
  final claim = Uri.base.queryParameters.containsKey('claim');
  // Discussions by someone else, so that they show the flag.
  final store = FixtureBackend(
    signedInAs: SessionUser(
      id: 'dev-lin',
      name: 'Lin',
      username: claim ? null : 'lin_92',
      mustChooseUsername: claim,
    ),
  );
  final backend = store.asBackend();
  for (final text in [
    'Has anyone read "Little Beginnings"? I just finished it.',
    'Night noodles or barbecue after exams?',
    'Where do you go when the library is full?',
  ]) {
    await backend.anonymous.createThread(text);
  }
  if (!claim) await backend.auth.signIn(email: '', password: '');
  if (Uri.base.queryParameters.containsKey('new')) {
    await backend.auth.signOut();
  }
  if (Uri.base.queryParameters.containsKey('avatar')) {
    await backend.profiles.uploadAvatar(await _samplePhoto((1, 1)));
  }
  store.admin.isAdmin = Uri.base.queryParameters.containsKey('admin');
  if (Uri.base.queryParameters.containsKey('interests')) {
    store.interests = const [
      Interest.football,
      Interest.cooking,
      Interest.photography,
      Interest.music,
      Interest.boardGames,
    ];
  }
  if (Uri.base.queryParameters.containsKey('chats')) {
    store
      ..receiveAliasRequest()
      ..receiveMessage('Shall we meet at the library at six?')
      ..receiveMessage('I can bring the notes from Tuesday.');
    await backend.messaging.sendMessage('dev-chat-1', 'Yes, see you there!');
    store.otherReads('dev-chat-1');
    await backend.messaging.sendMessage('dev-chat-1', 'I will bring coffee.');
    store.otherReceives('dev-chat-1');
    await backend.messaging.sendMessage('dev-chat-1', 'And cake.');
    for (final (shape, text, mine) in [
      ((4, 3), '', false),
      ((3, 4), 'Our table is by the window', true),
    ]) {
      store.photoShape = shape;
      final photo = await backend.photos.upload(await _samplePhoto(shape));
      if (mine) {
        await backend.messaging.sendMessage(
          'dev-chat-1',
          text,
          photos: [photo],
        );
      } else {
        store.receiveMessage(text, photos: [photo]);
      }
    }
    if (Uri.base.queryParameters.containsKey('voice')) {
      final voice = await backend.voice.uploadVoice(Uint8List(4 + 8000 * 14));
      store.receiveMessage('', voice: voice);
      await backend.messaging.sendMessage('dev-chat-1', '', voice: voice);
    }
    if (Uri.base.queryParameters.containsKey('typing')) {
      Timer.periodic(
        const Duration(seconds: 3),
        (_) => store.otherTypes('dev-chat-1'),
      );
    }
    final look = Uri.base.queryParameters['look'];
    if (look != null) store.themes['dev-chat-1'] = ChatTheme.named(look);
    // A second chat, open, with something new in it.
    final thread = (await backend.anonymous.fetchThreads()).last;
    await backend.anonymous.addComment(thread.id, 'Me too!');
    store
      ..acceptMyAliasRequest()
      ..receiveAliasMessage('I loved that book too.')
      ..receiveAliasMessage('Which chapter are you on?');
  }
  if (Uri.base.queryParameters.containsKey('photos')) {
    Future<void> post(String text, [List<(int, int)> shapes = const []]) async {
      final ids = <String>[];
      for (final shape in shapes) {
        store.photoShape = shape;
        ids.add(await backend.photos.upload(await _samplePhoto(shape)));
      }
      await backend.feed.createPost(text, photos: ids);
    }

    await post('Two pictures', [(1, 1), (1, 1)]);
    await post(
      'A long post without a photo. ${'The words go on for a while, so the '
              'votes should sit in the middle of them. ' * 4}',
    );
    await post('Short post');
    await post('A wide photo', [(16, 9)]);
    await post('A poster', [(4, 5)]);
  }
  if (Uri.base.queryParameters.containsKey('photoonly')) {
    Future<List<String>> photo((int, int) shape) async {
      store.photoShape = shape;
      return [await backend.photos.upload(await _samplePhoto(shape))];
    }

    await backend.feed.createPost('', photos: await photo((4, 3)));
    await backend.anonymous.createThread('', photos: await photo((4, 3)));
    final post = (await backend.feed.fetchPosts()).first.id;
    final thread = (await backend.anonymous.fetchThreads()).first.id;
    for (final text in ['', 'With words']) {
      final [p] = await photo((3, 2));
      await backend.feed.addComment(post, text, photos: [p]);
      final [a] = await photo((3, 2));
      await backend.anonymous.addComment(thread, text, photos: [a]);
    }
  }
  if (Uri.base.queryParameters.containsKey('stickers')) {
    for (final shape in [(1, 1), (4, 3)]) {
      await backend.stickers.add(await _samplePhoto(shape));
    }
    final own = (await backend.stickers.fetchMine()).last.sendAs;
    final post = (await backend.feed.fetchPosts()).first.id;
    final thread = (await backend.anonymous.fetchThreads()).first.id;
    for (final (text, sticker) in [
      ('Good luck everyone!', 'study'),
      ('', 'cheer'),
      ('', own),
    ]) {
      await backend.feed.addComment(post, text, sticker: sticker);
      await backend.anonymous.addComment(thread, text, sticker: sticker);
    }
  }
  runApp(
    ProviderScope(
      retry: (_, _) => null,
      overrides: [
        appConfigProvider.overrideWithValue(const AppConfig(useFixtures: true)),
        backendProvider.overrideWithValue(backend),
        sharedPreferencesProvider.overrideWithValue(
          await SharedPreferences.getInstance(),
        ),
      ],
      child: const CampusConnectApp(),
    ),
  );
}

/// A drawing with a border and a cross, so that cropping can be seen.
Future<Uint8List> _samplePhoto((int, int) shape) async {
  final size = Size(shape.$1 * 90, shape.$2 * 90);
  final recorder = ui.PictureRecorder();
  final line = Paint()
    ..color = const Color(0xFFFFC93C)
    ..style = PaintingStyle.stroke
    ..strokeWidth = 12;
  Canvas(recorder)
    ..drawRect(Offset.zero & size, Paint()..color = const Color(0xFF5B34E6))
    ..drawRect((Offset.zero & size).deflate(6), line)
    ..drawCircle(size.center(Offset.zero), size.shortestSide / 4, line);
  final image = await recorder.endRecording().toImage(
    size.width.round(),
    size.height.round(),
  );
  final data = await image.toByteData(format: ui.ImageByteFormat.png);
  return data!.buffer.asUint8List();
}

double _contrast(Color a, Color b) {
  final (x, y) = (a.computeLuminance(), b.computeLuminance());
  return ((x > y ? x : y) + 0.05) / ((x > y ? y : x) + 0.05);
}

/// Drawn from the theme itself, so it cannot show other colours than the app.
class _Board extends StatelessWidget {
  const _Board();

  @override
  Widget build(BuildContext context) => MaterialApp(
    debugShowCheckedModeBanner: false,
    home: SingleChildScrollView(
      child: Column(
        children: [
          for (final theme in [AppTheme.light(), AppTheme.dark()])
            Theme(
              data: theme,
              child: Material(
                color: theme.colorScheme.surface,
                child: Padding(
                  padding: const EdgeInsets.all(AppSpacing.lg),
                  child: Builder(builder: _side),
                ),
              ),
            ),
        ],
      ),
    ),
  );

  Widget _side(BuildContext context) {
    final theme = Theme.of(context);
    final s = theme.colorScheme;
    final campus = CampusColors.of(context);
    final dark = theme.brightness == Brightness.dark;

    Widget swatch(String name, Color background, Color ink) => Expanded(
      child: Container(
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: background,
          borderRadius: AppShapes.speech(18),
          border: Border.all(color: s.outlineVariant),
        ),
        child: Text(
          '$name\n#${background.toARGB32().toRadixString(16).substring(2).toUpperCase()}'
          '\n${_contrast(ink, background).toStringAsFixed(1)}:1',
          style: theme.textTheme.bodySmall?.copyWith(
            color: ink,
            fontWeight: FontWeight.w600,
          ),
        ),
      ),
    );
    Widget section(String title, List<Widget> swatches) => Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: AppSpacing.sm,
      children: [
        Text(title, style: theme.textTheme.titleLarge),
        Row(spacing: AppSpacing.sm, children: swatches),
      ],
    );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: AppSpacing.md,
      children: [
        Text(
          dark ? 'Dark theme' : 'Light theme',
          style: theme.textTheme.headlineMedium,
        ),
        for (final (name, set) in [
          if (dark)
            ('Posts, Home and Anonymous', campus.home)
          else ...[
            ('Posts on Home', campus.home),
            ('Posts in Anonymous', campus.anonymous),
          ],
        ])
          section(name, [
            for (final hue in PostHue.values)
              swatch(
                hue.name,
                set[hue.index].background,
                set[hue.index].foreground,
              ),
          ]),
        section('Accents on their tints', [
          for (final (name, a) in [
            ('persimmon', campus.persimmon),
            ('violet', campus.violet),
            ('blue', campus.blue),
            ('jade', campus.jade),
            ('lamplight', campus.lamplight),
            ('plum', campus.plum),
          ])
            swatch(name, a.tint, a.color),
        ]),
        section('Neutrals', [
          swatch('page', s.surface, s.onSurface),
          swatch('card', s.surfaceContainerLow, s.onSurface),
          swatch('raised', s.surfaceContainerHigh, s.onSurface),
          swatch('quiet words', s.surface, s.onSurfaceVariant),
          swatch('main button', s.primary, s.onPrimary),
        ]),
      ],
    );
  }
}
