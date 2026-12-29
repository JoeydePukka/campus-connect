import 'dart:js_interop';

import '../../shared/live/app_update.dart';

/// Defined in web/update/update.js.
@JS('campusConnectUpdate')
external _Update get _update;

extension type _Update(JSObject _) implements JSObject {
  external JSPromise<JSBoolean> available();
  external JSPromise<JSAny?> restart();
}

AppUpdateSource createAppUpdateSource() => const _BrowserUpdates();

class _BrowserUpdates implements AppUpdateSource {
  const _BrowserUpdates();
  @override
  Future<bool> available() async => (await _update.available().toDart).toDart;
  @override
  Future<void> restart() => _update.restart().toDart;
}
