import '../../features/push/domain/push.dart';

PushDevice createPushDevice() => const _NoPush();

/// The Android and iOS apps have no push yet.
class _NoPush implements PushDevice {
  const _NoPush();
  @override
  Future<PushStatus> status() async => PushStatus.unsupported;
  @override
  Future<bool> allowed() async => false;
  @override
  Future<bool> ask() async => false;
  @override
  Future<PushSubscription> subscribe(String publicKey) =>
      throw UnsupportedError('No push on this platform');
  @override
  Future<PushSubscription?> existing() async => null;
  @override
  Future<void> unsubscribe() async {}
}
