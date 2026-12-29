import 'dart:js_interop';
import 'dart:typed_data';

import '../../features/photos/domain/photos.dart';

/// Defined in web/photos/photos.js.
@JS('campusConnectPhotos')
external _Photos get _photos;

extension type _Photos(JSObject _) implements JSObject {
  external JSPromise<JSArray<JSUint8Array?>> pick(bool camera, int max);
}

PhotoDevice createPhotoDevice() => const _BrowserPhotos();

class _BrowserPhotos implements PhotoDevice {
  const _BrowserPhotos();

  @override
  bool get isSupported => true;

  @override
  Future<List<Uint8List?>> pick({
    required bool camera,
    required int max,
  }) async => [
    for (final photo in (await _photos.pick(camera, max).toDart).toDart)
      photo?.toDart,
  ];
}
