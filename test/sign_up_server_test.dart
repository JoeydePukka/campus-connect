import 'dart:convert';
import 'dart:io';

import 'package:campus_connect/backend/supabase/supabase_backend.dart';
import 'package:campus_connect/core/errors/app_failure.dart';
import 'package:campus_connect/core/localization/app_language.dart';
import 'package:campus_connect/features/authentication/domain/auth_repository.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// The real client against a stand-in for the server. No account is made.
void main() {
  test('says when a username was taken while the account was made', () async {
    TestWidgetsFlutterBinding.ensureInitialized();
    HttpOverrides.global = null; // Allows the local connection below.
    SharedPreferences.setMockInitialValues({});

    // What the sign-in service answers when the database refuses an account.
    var signUpAnswer = (
      500,
      <String, Object>{
        'code': 'unexpected_failure',
        'message': 'Database error saving new user',
      },
    );
    var status = 'taken';
    final asked = <String, Object?>{};
    final server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    addTearDown(() => server.close(force: true));
    server.listen((request) async {
      final body = await utf8.decodeStream(request);
      asked[request.uri.path] = jsonDecode(body);
      final (code, answer) = request.uri.path == '/auth/v1/signup'
          ? signUpAnswer
          : (200, status);
      request.response
        ..statusCode = code
        ..headers.contentType = ContentType.json
        ..headers.set('x-supabase-api-version', '2024-01-01')
        ..write(jsonEncode(answer));
      await request.response.close();
    });

    final auth = (await connectSupabase(
      url: 'http://127.0.0.1:${server.port}',
      publishableKey: 'test',
    )).auth;
    Future<void> signUp() => auth.signUp(
      email: 'dee@example.invalid',
      password: 'long enough 1',
      displayName: 'Dee',
      username: 'dee_1',
      language: AppLanguage.fr,
    );
    Matcher failsWith(FailureCode code) =>
        throwsA(isA<AppFailure>().having((f) => f.code, 'code', code));

    await expectLater(signUp(), failsWith(FailureCode.usernameTaken));
    expect((asked['/auth/v1/signup']! as Map)['data'], {
      'display_name': 'Dee',
      'username': 'dee_1',
      'preferred_language': 'fr',
    });
    expect(asked['/rest/v1/rpc/username_status'], {'p_username': 'dee_1'});

    status = 'invalid';
    await expectLater(signUp(), failsWith(FailureCode.usernameNotAllowed));
    // Refused for another reason, such as the mail provider.
    status = 'available';
    await expectLater(signUp(), failsWith(FailureCode.unknown));
    expect(await auth.checkUsername('x'), UsernameStatus.available);

    // Without a session the address must be confirmed first.
    signUpAnswer = (
      200,
      {
        'id': '00000000-0000-4000-8000-000000000001',
        'aud': 'authenticated',
        'email': 'dee@example.invalid',
        'app_metadata': <String, Object>{},
        'user_metadata': <String, Object>{},
        'created_at': '2026-12-30T00:00:00Z',
      },
    );
    await expectLater(signUp(), failsWith(FailureCode.confirmEmail));
  });
}
