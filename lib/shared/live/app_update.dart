import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../backend/update/app_update_stub.dart'
    if (dart.library.js_interop) '../../backend/update/app_update_web.dart';
import 'live_updates.dart';

abstract interface class AppUpdateSource {
  /// Whether a newer version than the running one has been published.
  Future<bool> available();

  /// Loads the newest version. Anything typed but not sent is lost, so this
  /// only follows a tap.
  Future<void> restart();
}

final appUpdateSourceProvider = Provider<AppUpdateSource>(
  (ref) => createAppUpdateSource(),
);

/// Whether to offer the new version. Looks when the app opens, when the reader
/// comes back to it, and now and then while it stays open.
final appUpdateProvider = NotifierProvider<AppUpdate, bool>(AppUpdate.new);

class AppUpdate extends Notifier<bool> {
  static const interval = Duration(minutes: 10);
  bool _found = false;

  @override
  bool build() {
    ref.watch(resumeProvider);
    if (_found) return true;
    final timer = Timer.periodic(interval, (_) => _look());
    ref.onDispose(timer.cancel);
    unawaited(_look());
    return false;
  }

  Future<void> _look() async {
    try {
      if (await ref.read(appUpdateSourceProvider).available() && ref.mounted) {
        state = _found = true;
      }
    } catch (error) {
      // Offline, for example. The next look will tell.
      debugPrint('update check: ${error.runtimeType}');
    }
  }
}
