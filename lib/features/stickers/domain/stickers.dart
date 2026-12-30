import 'dart:typed_data';

import '../../../shared/models/content.dart';

/// Pictures in assets/stickers, in the order of the tray. Keep in step with
/// private.pack_stickers in the database.
const packStickers = [
  'hello',
  'thanks',
  'haha',
  'love',
  'cry',
  'wow',
  'cheer',
  'shy',
  'sleepy',
  'study',
  'noodles',
  'tea',
];

/// Where the picture of someone's own sticker is opened: in the reader's own
/// collection ([comment] is null) or in a comment. A comment never says which
/// picture it is, because the same id under a name and under an alias would
/// tell who the alias is.
typedef StickerFile = ({ContentType? comment, String id});

/// Either from the app's own pack or a picture a student added.
class Sticker {
  const Sticker.pack(String this.pack) : file = null, width = 1, height = 1;
  const Sticker.picture(
    StickerFile this.file, {
    required this.width,
    required this.height,
  }) : pack = null;

  final String? pack;
  final StickerFile? file;
  final int width;
  final int height;

  /// What to send it with. Only for the pack and the reader's own.
  String get sendAs => pack ?? file!.id;
}

/// The device's pictures.
abstract interface class StickerDevice {
  bool get isSupported;

  /// One small picture without location or camera details; empty when
  /// cancelled. Null stands for one this device cannot open. Call it first
  /// thing after a tap: browsers ignore it otherwise.
  Future<List<Uint8List?>> pickSticker();
}

abstract interface class StickersRepository {
  /// The signed-in student's own, the one used last first. Nobody else can
  /// list, open or send them.
  Future<List<Sticker>> fetchMine();
  Future<void> add(Uint8List picture);

  /// Comments that already show it keep it.
  Future<void> remove(String id);
  Future<Uint8List> open(StickerFile file);
}
