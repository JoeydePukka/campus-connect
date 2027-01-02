import 'dart:js_interop';
import 'dart:typed_data';

import '../../features/groups/domain/qr.dart';

/// Defined in web/qr/qr.js.
@JS('campusConnectQr')
external _Qr get _qr;

extension type _Qr(JSObject _) implements JSObject {
  external JSPromise<JSString?> scan(_Words words);
  external JSPromise<JSBoolean> share(JSUint8Array picture, String fileName);
}

extension type _Words._(JSObject _) implements JSObject {
  external factory _Words({
    String title,
    String hint,
    String close,
    String album,
    String nothing,
    String noCamera,
    bool rtl,
  });
}

QrDevice createQrDevice() => const _BrowserQr();

class _BrowserQr implements QrDevice {
  const _BrowserQr();

  @override
  bool get isSupported => true;

  @override
  Future<String?> scan(ScannerWords words) async =>
      (await _qr
              .scan(
                _Words(
                  title: words.title,
                  hint: words.hint,
                  close: words.close,
                  album: words.album,
                  nothing: words.nothing,
                  noCamera: words.noCamera,
                  rtl: words.rtl,
                ),
              )
              .toDart)
          ?.toDart;

  @override
  Future<void> share(Uint8List picture, String fileName) async {
    await _qr.share(picture.toJS, fileName).toDart;
  }
}
