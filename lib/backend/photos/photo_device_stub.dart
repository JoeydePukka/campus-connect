import 'dart:typed_data';

import '../../features/photos/domain/photos.dart';
import '../../features/stickers/domain/stickers.dart';

PhotoDevice createPhotoDevice() => const _NoPhotos();
StickerDevice createStickerDevice() => const _NoPhotos();

/// The Android and iOS apps show photos but cannot add them yet.
class _NoPhotos implements PhotoDevice, StickerDevice {
  const _NoPhotos();
  @override
  bool get isSupported => false;
  @override
  Future<List<Uint8List?>> pick({
    required bool camera,
    required int max,
  }) async => const [];
  @override
  Future<List<Uint8List?>> pickAvatar() async => const [];
  @override
  Future<List<Uint8List?>> pickSticker() async => const [];
}
