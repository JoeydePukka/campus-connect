import 'dart:convert';
import 'dart:io';

import 'package:campus_connect/backend/supabase/supabase_backend.dart';
import 'package:campus_connect/core/errors/app_failure.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// The real client against a stand-in for the sign-in server. No account is
/// made and no email is sent.
void main() {
  test('asks for the confirmation again and reports a refusal', () async {
    TestWidgetsFlutterBinding.ensureInitialized();
    HttpOverrides.global = null; // Allows the local connection below.
    SharedPreferences.setMockInitialValues({});

    var answer = (200, <String, Object>{});
    final asked = <(String, Object?)>[];
    final server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    addTearDown(() => server.close(force: true));
    server.listen((request) async {
      final body = await utf8.decodeStream(request);
      asked.add((
        '${request.method} ${request.uri.path}',
        body.isEmpty ? null : jsonDecode(body),
      ));
      request.response
        ..statusCode = answer.$1
        ..headers.contentType = ContentType.json
        ..headers.set('x-supabase-api-version', '2024-01-01')
        ..write(jsonEncode(answer.$2));
      await request.response.close();
    });

    final backend = await connectSupabase(
      url: 'http://127.0.0.1:${server.port}',
      publishableKey: 'test',
    );
    Future<void> resend() =>
        backend.auth.resendConfirmation('dee@example.invalid');

    await resend();
    final (path, body) = asked.single;
    expect(path, 'POST /auth/v1/resend');
    expect(body, containsPair('type', 'signup'));
    expect(body, containsPair('email', 'dee@example.invalid'));

    // The code goes to the same server.
    answer = (403, {'code': 'otp_expired', 'message': 'expired or invalid'});
    await expectLater(
      backend.auth.confirmEmail(email: 'dee@example.invalid', code: '123456'),
      throwsA(
        isA<AppFailure>().having((f) => f.code, 'code', FailureCode.codeWrong),
      ),
    );
    final (verify, sent) = asked.last;
    expect(verify, 'POST /auth/v1/verify');
    expect(sent, containsPair('type', 'signup'));
    expect(sent, containsPair('email', 'dee@example.invalid'));
    expect(sent, containsPair('token', '123456'));

    Matcher failsWith(FailureCode code) =>
        throwsA(isA<AppFailure>().having((f) => f.code, 'code', code));
    answer = (429, {'code': 'over_email_send_rate_limit', 'message': 'wait'});
    await expectLater(resend(), failsWith(FailureCode.rateLimited));
    // What Supabase answers when the mail provider refuses.
    answer = (500, {'code': 'unexpected_failure', 'message': 'mail'});
    await expectLater(resend(), failsWith(FailureCode.unknown));
  });
}
