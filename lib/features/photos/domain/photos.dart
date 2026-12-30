import 'dart:typed_data';

/// The most photos one post or comment can have. The database checks it too.
const maxPhotos = 4;

/// A photo that belongs to a post, comment or anonymous discussion. It says
/// nothing about who uploaded it.
class Photo {
  const Photo({required this.id, required this.width, required this.height});

  final String id;
  final int width;
  final int height;
}

/// The phone's or computer's camera and pictures.
abstract interface class PhotoDevice {
  bool get isSupported;

  /// Small JPEGs without location or camera details; empty when cancelled. Null
  /// stands for a picture this device cannot open. Call it first thing after a
  /// tap: browsers ignore it otherwise.
  Future<List<Uint8List?>> pick({required bool camera, required int max});

  /// As [pick], but one picture, cut to its middle square for a profile.
  Future<List<Uint8List?>> pickAvatar();
}

abstract interface class PhotosRepository {
  /// Returns the id to publish with. Unused uploads are deleted by the server.
  Future<String> upload(Uint8List jpeg);
  Future<Uint8List> download(String id);
}
