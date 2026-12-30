import 'dart:typed_data';

import '../../features/voice/domain/voice.dart';

VoiceDevice createVoiceDevice() => const _NoVoice();

/// The Android and iOS apps have no voice messages yet.
class _NoVoice implements VoiceDevice {
  const _NoVoice();
  @override
  bool get isSupported => false;
  @override
  Future<bool> start() async => false;
  @override
  Future<Uint8List?> stop() async => null;
  @override
  void cancel() {}
  @override
  void prepare() {}
  @override
  Future<bool> play(
    Uint8List voice, {
    required Duration from,
    required void Function(Duration position, {required bool ended}) onProgress,
  }) async => false;
  @override
  void pause() {}
}
