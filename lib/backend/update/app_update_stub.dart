import '../../shared/live/app_update.dart';

AppUpdateSource createAppUpdateSource() => const _NoUpdates();

/// Installed apps are updated by their store.
class _NoUpdates implements AppUpdateSource {
  const _NoUpdates();
  @override
  Future<bool> available() async => false;
  @override
  Future<void> restart() async {}
}
