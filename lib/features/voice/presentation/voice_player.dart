import 'dart:typed_data';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../backend/backend_providers.dart';
import '../../../backend/voice/voice_device_stub.dart'
    if (dart.library.js_interop) '../../../backend/voice/voice_device_web.dart';
import '../../../core/errors/app_failure.dart';
import '../domain/voice.dart';

final voiceDeviceProvider = Provider<VoiceDevice>((ref) => createVoiceDevice());

/// Kept while the app is open, so playing again does not download again.
final _voiceBytesProvider = FutureProvider.family<Uint8List, String>((ref, id) {
  ref.watch(currentUserIdProvider);
  return ref.watch(backendProvider).voice.downloadVoice(id);
});

enum VoiceState { loading, playing, paused }

/// The message being listened to, and how far. Null when there is none.
typedef Listening = ({String id, VoiceState state, Duration position});

final voicePlayerProvider = NotifierProvider<VoicePlayer, Listening?>(
  VoicePlayer.new,
);

/// Plays one voice message at a time.
class VoicePlayer extends Notifier<Listening?> {
  VoiceDevice get _device => ref.read(voiceDeviceProvider);

  @override
  Listening? build() {
    ref.watch(currentUserIdProvider);
    return null;
  }

  /// Plays, pauses or goes on. [recording] is one that has not been sent yet.
  Future<void> toggle(String id, {Uint8List? recording}) async {
    final now = state;
    if (now?.id == id && now!.state != VoiceState.paused) return pause();
    // Before anything is awaited: see VoiceDevice.prepare.
    _device.prepare();
    final from = now?.id == id ? now!.position : Duration.zero;
    final mine = (id: id, state: VoiceState.loading, position: from);
    state = mine;
    // False once something else was chosen while waiting.
    bool current() => ref.mounted && identical(state, mine);
    try {
      final Uint8List bytes =
          recording ?? await ref.read(_voiceBytesProvider(id).future);
      if (!current()) return;
      final plays = await _device.play(
        bytes,
        from: from,
        onProgress: (position, {required ended}) {
          if (!ref.mounted || state?.id != id) return;
          if (state!.state == VoiceState.paused) return;
          state = ended
              ? null
              : (id: id, state: VoiceState.playing, position: position);
        },
      );
      if (!current()) return;
      if (!plays) throw const AppFailure(FailureCode.voiceUnplayable);
      state = (id: id, state: VoiceState.playing, position: from);
    } catch (_) {
      ref.invalidate(_voiceBytesProvider(id));
      if (!current()) return;
      state = null;
      rethrow;
    }
  }

  void pause() {
    final now = state;
    if (now == null) return;
    _device.pause();
    state = (id: now.id, state: VoiceState.paused, position: now.position);
  }

  void stop() {
    if (!ref.mounted || state == null) return;
    _device.pause();
    state = null;
  }
}
