import 'dart:js_interop';

const translatorSupported = true;

/// Defined in web/translator/translator.js.
@JS('campusConnectTranslate')
external JSPromise<JSString> _translate(String text, String from, String to);

Future<String> runTranslator(String text, String from, String to) async =>
    (await _translate(text, from, to).toDart).toDart;
