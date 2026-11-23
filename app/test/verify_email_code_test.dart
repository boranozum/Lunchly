import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:lunchly/features/auth/verify_email_code.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

const _email = 'review@example.com';

String _jwt() {
  String part(Map<String, Object> m) =>
      base64Url.encode(utf8.encode(jsonEncode(m))).replaceAll('=', '');
  final exp = DateTime.now().add(const Duration(hours: 1));
  return '${part({'alg': 'HS256', 'typ': 'JWT'})}.'
      '${part({'sub': 'u1', 'exp': exp.millisecondsSinceEpoch ~/ 1000})}.sig';
}

http.Response _session() => http.Response(
  jsonEncode({
    'access_token': _jwt(),
    'token_type': 'bearer',
    'expires_in': 3600,
    'refresh_token': 'refresh',
    'user': {
      'id': 'u1',
      'aud': 'authenticated',
      'email': _email,
      'app_metadata': <String, Object>{},
      'user_metadata': <String, Object>{},
      'created_at': '2026-11-23T00:00:00Z',
    },
  }),
  200,
);

http.Response _error(int status, String code) => http.Response(
  jsonEncode({'code': status, 'error_code': code, 'msg': code}),
  status,
);

/// A fake auth server: [otpOk] decides the emailed-code check, [password]
/// is the account's password (null: the account has none).
({GoTrueClient auth, List<String> calls}) _client({
  required bool otpOk,
  String? password,
}) {
  final calls = <String>[];
  final mock = MockClient((request) async {
    final body = jsonDecode(request.body) as Map<String, dynamic>;
    if (request.url.path.endsWith('/verify')) {
      calls.add('otp:${body['token']}');
      return otpOk ? _session() : _error(403, 'otp_expired');
    }
    if (request.url.path.endsWith('/token') &&
        request.url.queryParameters['grant_type'] == 'password') {
      calls.add('password:${body['password']}');
      return password != null && body['password'] == password
          ? _session()
          : _error(400, 'invalid_credentials');
    }
    return http.Response('not found', 404);
  });
  final auth = GoTrueClient(
    url: 'http://localhost/auth/v1',
    httpClient: mock,
    autoRefreshToken: false,
    flowType: AuthFlowType.implicit,
  );
  return (auth: auth, calls: calls);
}

void main() {
  test('a right emailed code signs in without a password try', () async {
    final c = _client(otpOk: true);
    await verifyEmailCode(c.auth, email: _email, code: '123456');
    expect(c.calls, ['otp:123456']);
    expect(c.auth.currentSession, isNotNull);
  });

  test('the review account signs in with its fixed code', () async {
    final c = _client(otpOk: false, password: '424242');
    await verifyEmailCode(c.auth, email: _email, code: '424242');
    expect(c.calls, ['otp:424242', 'password:424242']);
    expect(c.auth.currentSession, isNotNull);
  });

  test('a wrong code still fails as otp_expired', () async {
    final c = _client(otpOk: false);
    await expectLater(
      verifyEmailCode(c.auth, email: _email, code: '000000'),
      throwsA(
        isA<AuthApiException>().having((e) => e.code, 'code', 'otp_expired'),
      ),
    );
    expect(c.calls, ['otp:000000', 'password:000000']);
    expect(c.auth.currentSession, isNull);
  });
}
