import 'dart:typed_data';

import '../../features/groups/domain/qr.dart';

QrDevice createQrDevice() => const _NoQr();

/// The Android and iOS apps cannot scan yet. The phone's camera can.
class _NoQr implements QrDevice {
  const _NoQr();
  @override
  bool get isSupported => false;
  @override
  Future<String?> scan(ScannerWords words) async => null;
  @override
  Future<void> share(Uint8List picture, String fileName) async {}
}
