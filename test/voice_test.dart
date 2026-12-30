import 'dart:typed_data';

import 'package:campus_connect/backend/fixtures/fixture_backend.dart';
import 'package:campus_connect/core/errors/app_failure.dart';
import 'package:campus_connect/core/localization/app_language.dart';
import 'package:campus_connect/features/messaging/domain/messaging_repository.dart';
import 'package:campus_connect/features/voice/domain/voice.dart';
import 'package:campus_connect/features/voice/presentation/voice_recorder.dart';
import 'package:campus_connect/features/voice/presentation/voice_tile.dart';
import 'package:campus_connect/shared/widgets/chat_view.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'support.dart';

class _Microphone implements VoiceDevice {
  bool allowed = true;
  bool recording = false;
  Uint8List? result = Uint8List(4 + 8000 * 5);
  final played = <Uint8List>[];
  Duration? playedFrom;
  bool playing = false;
  void Function(Duration, {required bool ended})? report;

  @override
  bool get isSupported => true;
  @override
  Future<bool> start() async => recording = allowed;
  @override
  Future<Uint8List?> stop() async {
    recording = false;
    return result;
  }

  @override
  void cancel() => recording = false;
  @override
  void prepare() => playing = false;
  @override
  Future<bool> play(
    Uint8List voice, {
    required Duration from,
    required void Function(Duration position, {required bool ended}) onProgress,
  }) async {
    played.add(voice);
    playedFrom = from;
    report = onProgress;
    return playing = true;
  }

  @override
  void pause() => playing = false;
}

class _Store extends FixtureBackend {
  _Store() : super(latency: Duration.zero, signedInAs: FixtureBackend.me);
  AppFailure? refuse;
  int uploads = 0;

  @override
  Future<String> uploadVoice(Uint8List recording) {
    uploads++;
    return super.uploadVoice(recording);
  }

  @override
  Future<void> sendMessage(
    String conversationId,
    String body, {
    String? replyTo,
    List<String> photos = const [],
    String? voice,
  }) {
    if (refuse case final failure?) throw failure;
    return super.sendMessage(
      conversationId,
      body,
      replyTo: replyTo,
      photos: photos,
      voice: voice,
    );
  }
}

void main() {
  final l = strings(AppLanguage.en);
  late _Microphone mic;
  late _Store store;
  setUp(() {
    mic = _Microphone();
    store = _Store();
  });

  Future<void> open(
    WidgetTester tester, {
    AppLanguage language = AppLanguage.en,
    Size size = const Size(390, 844),
  }) async {
    await pumpCampusConnect(
      tester,
      backend: store,
      microphone: mic,
      language: language,
      size: size,
    );
    await tester.tap(tab(strings(language).navMessages));
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(
      find.text('João (fixture)').hitTestable(),
      80,
      scrollable: find.byType(Scrollable).hitTestable().first,
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('João (fixture)').first);
    await tester.pumpAndSettle();
  }

  Future<void> tap(WidgetTester tester, String tooltip) async {
    // In large text on a small phone, the composer scrolls.
    await tester.ensureVisible(find.byTooltip(tooltip).last);
    await tester.pump();
    await tester.tap(find.byTooltip(tooltip).last);
    await tester.pumpAndSettle();
  }

  Future<List<ChatMessage>> sent() => store.watchMessages('dev-chat-1').first;
  final inChat = find.descendant(
    of: find.byType(ChatView),
    matching: find.byType(VoiceTile),
  );

  testWidgets('record, listen, send, then play it in the chat', (tester) async {
    await open(tester);
    final before = (await sent()).length;
    await tester.tap(find.byTooltip(l.voiceRecord));
    await tester.pump();
    await tester.pump();
    expect(mic.recording, isTrue);
    await tester.pump(const Duration(seconds: 3));
    expect(find.text(formatLength(3)), findsOneWidget);
    await tap(tester, l.voiceStop);
    expect(mic.recording, isFalse);

    // Nothing has left the device yet.
    expect((store.uploads, (await sent()).length), (0, before));
    await tap(tester, l.voicePlay);
    expect(mic.played.single, mic.result);
    await tap(tester, l.send);
    expect(mic.playing, isFalse);
    final message = (await sent()).last;
    expect((message.voice?.seconds, message.content.text), (5, ''));
    expect(find.byType(VoiceRecorder), findsNothing);
    expect(inChat, findsOneWidget);

    await tap(tester, l.voicePlay);
    mic.report!(const Duration(seconds: 2), ended: false);
    await tester.pump();
    expect(find.text(formatLength(2)), findsOneWidget);
    await tap(tester, l.voicePause);
    expect(mic.playing, isFalse);
    await tap(tester, l.voicePlay);
    expect(mic.playedFrom, const Duration(seconds: 2));
    mic.report!(const Duration(seconds: 5), ended: true);
    await tester.pump();
    expect(find.text(formatLength(5)), findsOneWidget);
    expect(find.byTooltip(l.voicePlay), findsOneWidget);

    // Leaving the chat ends the sound.
    await tap(tester, l.voicePlay);
    expect(mic.playing, isTrue);
    await tester.pageBack();
    await tester.pumpAndSettle();
    expect(mic.playing, isFalse);
    expect(find.text('[${l.voiceMessage}]'), findsOneWidget);
  });

  testWidgets('a refused microphone and an empty recording say so', (
    tester,
  ) async {
    await open(tester);
    mic.allowed = false;
    await tap(tester, l.voiceRecord);
    expect(find.text(l.errorMicrophone), findsOneWidget);
    expect(find.byType(TextField), findsOneWidget);
    await tester.pump(const Duration(seconds: 5));
    await tester.pumpAndSettle();

    mic
      ..allowed = true
      ..result = null;
    await tester.tap(find.byTooltip(l.voiceRecord));
    await tester.pump();
    await tester.pump();
    await tap(tester, l.voiceStop);
    expect(find.text(l.errorVoiceEmpty), findsOneWidget);
    expect(store.uploads, 0);
  });

  testWidgets('it can be thrown away, and stops by itself', (tester) async {
    await open(tester);
    await tester.tap(find.byTooltip(l.voiceRecord));
    await tester.pump();
    await tester.pump();
    await tap(tester, l.voiceDelete);
    expect(
      (mic.recording, find.byType(TextField).evaluate().length),
      (false, 1),
    );

    await tester.tap(find.byTooltip(l.voiceRecord));
    await tester.pump();
    await tester.pump(maxVoice);
    await tester.pump(const Duration(seconds: 1));
    expect(mic.recording, isFalse);
    expect(find.byTooltip(l.send), findsOneWidget);
  });

  testWidgets('never records while the chat is out of sight', (tester) async {
    await open(tester);
    await tester.tap(find.byTooltip(l.voiceRecord));
    await tester.pump();
    await tester.pump();
    expect(mic.recording, isTrue);
    await tester.tap(tab(l.navHome));
    await tester.pumpAndSettle();
    expect(mic.recording, isFalse);
  });

  testWidgets('a failure keeps the recording without uploading twice', (
    tester,
  ) async {
    await open(tester);
    store.refuse = const AppFailure(FailureCode.network);
    await tester.tap(find.byTooltip(l.voiceRecord));
    await tester.pump();
    await tester.pump();
    await tap(tester, l.voiceStop);
    await tap(tester, l.send);
    expect(find.text(l.errorNetwork), findsOneWidget);
    store.refuse = null;
    await tester.pump(const Duration(seconds: 5));
    await tester.pumpAndSettle();
    await tap(tester, l.send);
    expect((store.uploads, inChat.evaluate().length), (1, 1));
  });

  testWidgets('typing brings the send button back; aliases are warned', (
    tester,
  ) async {
    store
      ..receiveAliasRequest()
      ..acceptMyAliasRequest();
    await pumpCampusConnect(tester, backend: store, microphone: mic);
    await tester.tap(tab(l.navMessages));
    await tester.pumpAndSettle();
    await tester.tap(find.text('USX1').first);
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), 'hi');
    await tester.pump();
    expect(find.byTooltip(l.voiceRecord), findsNothing);
    expect(find.byTooltip(l.send), findsOneWidget);
    await tester.enterText(find.byType(TextField), '');
    await tester.pump();
    await tester.tap(find.byTooltip(l.voiceRecord));
    await tester.pump();
    await tester.pump();
    expect(find.text(l.voiceNoticeAnonymous), findsOneWidget);
    await tap(tester, l.voiceStop);
    expect(find.text(l.voiceNoticeAnonymous), findsOneWidget);
    await tap(tester, l.send);
    expect(inChat, findsOneWidget);
  });

  for (final language in AppLanguage.values) {
    for (final scale in [1.0, 2.0]) {
      testWidgets('fits a small phone: ${language.name}, x$scale', (
        tester,
      ) async {
        tester.platformDispatcher.textScaleFactorTestValue = scale;
        addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
        store.receiveMessage('', voice: await store.uploadVoice(mic.result!));
        await open(tester, language: language, size: const Size(320, 568));
        final s = strings(language);
        await tester.tap(find.byTooltip(s.voiceRecord));
        await tester.pump();
        await tester.pump();
        expect(tester.takeException(), isNull);
        await tap(tester, s.voiceStop);
        expect(tester.takeException(), isNull);
      });
    }
  }
}
