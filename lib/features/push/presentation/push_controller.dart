import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../backend/backend_providers.dart';
import '../../../backend/push/push_device_stub.dart'
    if (dart.library.js_interop) '../../../backend/push/push_device_web.dart';
import '../../../core/errors/app_failure.dart';
import '../../../core/localization/preferences_controller.dart';
import '../../../shared/live/live_updates.dart';
import '../domain/push.dart';

final pushDeviceProvider = Provider<PushDevice>((ref) => createPushDevice());

final pushProvider = AsyncNotifierProvider<PushController, PushStatus>(
  PushController.new,
);

class PushController extends AsyncNotifier<PushStatus> {
  /// Who turned notifications on here. Signing out keeps it, so that the same
  /// student gets them back after signing in. Another student does not.
  static const _key = 'push_wanted_by';

  PushDevice get _device => ref.read(pushDeviceProvider);
  PushRepository get _server => ref.read(backendProvider).push;

  @override
  Future<PushStatus> build() async {
    final user = ref.watch(currentUserIdProvider);
    // The reader may have changed it in the browser's settings meanwhile.
    ref.watch(resumeProvider);
    // Not while the session is still loading, or could not be loaded.
    final signedOut = ref.watch(
      sessionProvider.select((s) => s is AsyncData && s.value == null),
    );
    if (signedOut) await _forgetDevice();
    if (user == null) return PushStatus.unsupported;
    var status = await _device.status();
    final prefs = ref.read(sharedPreferencesProvider);
    if (status == PushStatus.off && prefs.getString(_key) == user) {
      try {
        if (await _device.allowed()) {
          await _subscribe();
          return await _device.status();
        }
      } catch (error) {
        debugPrint('push restore: ${error.runtimeType}');
        status = await _device.status();
      }
    }
    if (status == PushStatus.on) {
      await prefs.setString(_key, user);
      // Browsers replace addresses now and then, so tell the server again.
      try {
        if (await _device.existing() case final current?) {
          await _server.save(current);
        }
      } catch (error) {
        debugPrint('push refresh: ${error.runtimeType}');
      }
    }
    return status;
  }

  Future<void> turnOn() async {
    final allowed = await _device.ask();
    if (allowed) {
      await _subscribe();
      if (ref.read(currentUserIdProvider) case final user?) {
        await ref.read(sharedPreferencesProvider).setString(_key, user);
      }
    }
    state = AsyncData(await _device.status());
  }

  Future<void> _subscribe() async {
    final key = await _server.publicKey();
    if (key == null) throw const AppFailure(FailureCode.pushUnavailable);
    final PushSubscription subscription;
    try {
      subscription = await _device.subscribe(key);
    } catch (error) {
      throw AppFailure(FailureCode.pushUnavailable, '${error.runtimeType}');
    }
    await _server.save(subscription);
  }

  Future<void> turnOff() async {
    await ref.read(sharedPreferencesProvider).remove(_key);
    await _stop();
  }

  Future<void> _stop() async {
    final current = await _device.existing();
    await _device.unsubscribe();
    if (current != null) await _server.remove(current.endpoint);
    state = AsyncData(await _device.status());
  }

  /// However the session ended: here, in another tab, or by expiring. The server
  /// ignores the device from then on too, because it follows the session.
  Future<void> _forgetDevice() async {
    try {
      if (await _device.existing() != null) await _device.unsubscribe();
    } catch (error) {
      debugPrint('push forget: ${error.runtimeType}');
    }
  }

  /// The way to sign out, wherever the button is.
  /// A shared computer must not go on notifying the student who left it.
  Future<void> signOut() async {
    try {
      await _stop().timeout(const Duration(seconds: 5));
    } catch (error) {
      // Signing out matters more. Without the browser's side nothing arrives.
      debugPrint('push sign-out: ${error.runtimeType}');
    }
    await ref.read(authRepositoryProvider).signOut();
  }
}
