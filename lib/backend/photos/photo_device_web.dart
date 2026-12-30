import 'dart:js_interop';
import 'dart:typed_data';

import '../../features/photos/domain/photos.dart';
import '../../features/stickers/domain/stickers.dart';

/// Defined in web/photos/photos.js.
@JS('campusConnectPhotos')
external _Photos get _photos;

extension type _Photos(JSObject _) implements JSObject {
  external JSPromise<JSArray<JSUint8Array?>> pick(bool camera, int max);
  external JSPromise<JSArray<JSUint8Array?>> pickAvatar();
  external JSPromise<JSArray<JSUint8Array?>> pickSticker();
}

PhotoDevice createPhotoDevice() => const _BrowserPhotos();
StickerDevice createStickerDevice() => const _BrowserPhotos();

class _BrowserPhotos implements PhotoDevice, StickerDevice {
  const _BrowserPhotos();

  @override
  bool get isSupported => true;

  @override
  Future<List<Uint8List?>> pick({required bool camera, required int max}) =>
      _read(_photos.pick(camera, max));

  @override
  Future<List<Uint8List?>> pickAvatar() => _read(_photos.pickAvatar());

  @override
  Future<List<Uint8List?>> pickSticker() => _read(_photos.pickSticker());

  Future<List<Uint8List?>> _read(
    JSPromise<JSArray<JSUint8Array?>> picked,
  ) async => [
    for (final picture in (await picked.toDart).toDart) picture?.toDart,
  ];
}
