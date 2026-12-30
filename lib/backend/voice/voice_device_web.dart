import 'dart:js_interop';
import 'dart:typed_data';

import '../../features/voice/domain/voice.dart';

/// Defined in web/voice/voice.js.
@JS('campusConnectVoice')
external _Voice get _voice;

extension type _Voice(JSObject _) implements JSObject {
  external bool get supported;
  external JSPromise<JSBoolean> start();
  external JSPromise<JSUint8Array?> stop();
  external void cancel();
  external void prepare();
  external JSPromise<JSBoolean> play(
    JSUint8Array file,
    double from,
    JSFunction onReport,
  );
  external void pause();
}

VoiceDevice createVoiceDevice() => const _BrowserVoice();

class _BrowserVoice implements VoiceDevice {
  const _BrowserVoice();

  @override
  bool get isSupported => _voice.supported;

  @override
  Future<bool> start() async => (await _voice.start().toDart).toDart;

  @override
  Future<Uint8List?> stop() async => (await _voice.stop().toDart)?.toDart;

  @override
  void cancel() => _voice.cancel();

  @override
  void prepare() => _voice.prepare();

  @override
  Future<bool> play(
    Uint8List voice, {
    required Duration from,
    required void Function(Duration position, {required bool ended}) onProgress,
  }) async =>
      (await _voice
              .play(
                voice.toJS,
                from.inMilliseconds.toDouble(),
                ((double at, bool ended) => onProgress(
                  Duration(milliseconds: at.round()),
                  ended: ended,
                )).toJS,
              )
              .toDart)
          .toDart;

  @override
  void pause() => _voice.pause();
}
