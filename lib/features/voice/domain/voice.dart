import 'dart:typed_data';

/// The longest voice message. The server checks it too.
const maxVoice = Duration(minutes: 2);

/// A voice message in a chat. It says nothing about who recorded it.
class VoiceNote {
  const VoiceNote({required this.id, required this.seconds});

  final String id;
  final int seconds;
}

/// The length of a recording from [VoiceDevice.stop], at 8000 bytes a second.
int voiceSeconds(Uint8List recording) =>
    ((recording.length - 4) / 8000).round().clamp(1, maxVoice.inSeconds);

/// This device's microphone and speaker. One recording and one message at a time.
abstract interface class VoiceDevice {
  bool get isSupported;

  /// Asks for the microphone if needed. False when it is missing or refused, or
  /// after [cancel].
  Future<bool> start();

  /// The recording in the format all devices play, without details about this
  /// one. Null when there is nothing worth sending. Turns the microphone off.
  Future<Uint8List?> stop();

  /// Throws the recording away and turns the microphone off.
  void cancel();

  /// Call it first thing after a tap, before downloading what [play] is given:
  /// phones only play what a tap asked for.
  void prepare();

  /// Returns once it plays; false if it cannot. [onProgress] stops with [pause].
  Future<bool> play(
    Uint8List voice, {
    required Duration from,
    required void Function(Duration position, {required bool ended}) onProgress,
  });

  void pause();
}

abstract interface class VoiceRepository {
  /// Returns the id to send. Unsent uploads are deleted by the server.
  Future<String> uploadVoice(Uint8List recording);
  Future<Uint8List> downloadVoice(String id);
}
