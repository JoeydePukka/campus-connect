import 'dart:typed_data';

import '../../features/photos/domain/photos.dart';

PhotoDevice createPhotoDevice() => const _NoPhotos();

/// The Android and iOS apps show photos but cannot add them yet.
class _NoPhotos implements PhotoDevice {
  const _NoPhotos();
  @override
  bool get isSupported => false;
  @override
  Future<List<Uint8List?>> pick({
    required bool camera,
    required int max,
  }) async => const [];
}
