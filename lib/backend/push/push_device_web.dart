import 'dart:convert';
import 'dart:js_interop';

import '../../features/push/domain/push.dart';

/// Defined in web/push/push.js.
@JS('campusConnectPush')
external _Push get _push;

extension type _Push(JSObject _) implements JSObject {
  external JSPromise<JSString> status();
  external JSPromise<JSBoolean> allowed();
  external JSPromise<JSBoolean> ask();
  external JSPromise<JSString> subscribe(String key);
  external JSPromise<JSString> existing();
  external JSPromise<JSAny?> unsubscribe();
}

PushDevice createPushDevice() => const _BrowserPush();

class _BrowserPush implements PushDevice {
  const _BrowserPush();

  static PushSubscription _parse(String json) {
    final data = jsonDecode(json) as Map<String, dynamic>;
    return (
      endpoint: data['endpoint'] as String,
      p256dh: data['p256dh'] as String,
      auth: data['auth'] as String,
    );
  }

  @override
  Future<PushStatus> status() async =>
      PushStatus.values.byName((await _push.status().toDart).toDart);

  @override
  Future<bool> allowed() async => (await _push.allowed().toDart).toDart;

  @override
  Future<bool> ask() async => (await _push.ask().toDart).toDart;

  @override
  Future<PushSubscription> subscribe(String publicKey) async =>
      _parse((await _push.subscribe(publicKey).toDart).toDart);

  @override
  Future<PushSubscription?> existing() async {
    final json = (await _push.existing().toDart).toDart;
    return json.isEmpty ? null : _parse(json);
  }

  @override
  Future<void> unsubscribe() => _push.unsubscribe().toDart;
}
