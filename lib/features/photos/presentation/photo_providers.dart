import 'dart:typed_data';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../backend/backend_providers.dart';
import '../../../backend/photos/photo_device_stub.dart'
    if (dart.library.js_interop) '../../../backend/photos/photo_device_web.dart';
import '../domain/photos.dart';

final photoDeviceProvider = Provider<PhotoDevice>((ref) => createPhotoDevice());

/// Kept while the app is open, so scrolling back does not download again.
final photoBytesProvider = FutureProvider.family<Uint8List, String>((ref, id) {
  ref.watch(currentUserIdProvider);
  return ref.watch(backendProvider).photos.download(id);
});
