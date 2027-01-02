import 'dart:typed_data';

/// What the scanner shows, in the reader's language.
typedef ScannerWords = ({
  String title,
  String hint,
  String close,
  String album,
  String nothing,
  String noCamera,
  bool rtl,
});

/// Reading QR codes and handing out pictures of them, where the device can.
abstract interface class QrDevice {
  bool get isSupported;

  /// What the code says, or null when the scanner was closed. Call it directly
  /// after a tap, or the browser may refuse the camera.
  Future<String?> scan(ScannerWords words);

  /// Lets the reader save a PNG or send it on.
  Future<void> share(Uint8List picture, String fileName);
}

final _code = RegExp(r'^[0-9a-f]{32}$');

/// The address behind a group's QR code. It opens in any camera app, also for
/// someone who does not have Campus Connect yet.
Uri groupCodeLink(String code, {Uri? app}) {
  final here = app ?? Uri.base;
  final page = here.isScheme('https') || here.isScheme('http')
      ? here.origin + here.path
      : 'https://www.mycampusconnect.app/';
  return Uri.parse('$page#/join/$code');
}

/// The group code in something scanned, or null for anything else. Only the code
/// is used: a scanned address is never opened.
String? groupCodeIn(String scanned) {
  final fragment = Uri.tryParse(scanned.trim())?.fragment ?? '';
  const start = '/join/';
  if (!fragment.startsWith(start)) return null;
  final code = fragment.substring(start.length);
  return _code.hasMatch(code) ? code : null;
}
