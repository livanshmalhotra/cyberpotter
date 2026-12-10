import 'dart:convert';

import 'package:cyber_potter/models/enums.dart';
import 'package:cyber_potter/models/institute.dart';
import 'package:cyber_potter/services/api_client.dart';
import 'package:cyber_potter/services/auth_service.dart';
import 'package:cyber_potter/services/backend_sync.dart';
import 'package:cyber_potter/services/otp_gateway.dart';
import 'package:cyber_potter/state/app_state.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// A fake Cyber Potter server that records what the app sends.
class FakeServer {
  final calls = <String>[];
  final bodies = <String, Map<String, dynamic>>{};
  String access = 'a1';
  int refreshes = 0;

  late final client = MockClient((req) async {
    final key = '${req.method} ${req.url.path}';
    calls.add(key);
    if (req.body.isNotEmpty) bodies[key] = jsonDecode(req.body) as Map<String, dynamic>;
    http.Response json(Object body, [int status = 200]) =>
        http.Response(jsonEncode(body), status, headers: {'content-type': 'application/json; charset=utf-8'});

    final authed = req.headers['authorization'] == 'Bearer $access';
    switch (key) {
      case 'POST /v1/auth/otp/request':
        return json({'phoneMasked': '+91 98••• ••210', 'expiresInSec': 300, 'resendInSec': 30, 'codeLength': 6, 'devCode': '123456'});
      case 'POST /v1/auth/otp/verify':
        if (bodies[key]!['code'] != '123456') {
          return json({'error': {'code': 'OTP_MISMATCH', 'message': "That code doesn't match. Check it and try again (4 tries left)."}}, 400);
        }
        return json({
          'accessToken': access,
          'refreshToken': 'r1',
          'isNewUser': true,
          'user': {'name': 'Priya Sharma', 'phoneMasked': '+91 98••• ••210', 'setupComplete': false, 'language': 'en', 'seniorMode': false, 'textScale': 1.0, 'institute': null},
        });
      case 'POST /v1/auth/refresh':
        refreshes++;
        access = 'a${refreshes + 1}';
        return json({'accessToken': access, 'refreshToken': 'r${refreshes + 1}'});
      case 'POST /v1/devices':
        return json({'deviceId': 'dev-1'});
      default:
        if (!authed) return json({'error': {'code': 'UNAUTHORIZED', 'message': 'Please sign in again.'}}, 401);
        if (key == 'POST /v1/auth/logout' || key == 'DELETE /v1/me') return http.Response('', 204);
        return json({'ok': true});
    }
  });
}

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));

  test('signs in through the server and shows server errors as-is', () async {
    final server = FakeServer();
    final api = ApiClient('http://test', httpClient: server.client, tokens: MemoryTokenStore());
    final gateway = ApiOtpGateway(api);

    final sent = await gateway.request('9876543210');
    expect(sent.maskedPhone, '+91 98••• ••210');
    expect(sent.demoCode, '123456');
    expect(gateway.resendAvailableIn.inSeconds, greaterThan(25));

    await expectLater(
      gateway.verify('000000', name: 'Priya Sharma'),
      throwsA(isA<OtpError>().having((e) => e.message, 'message', contains('4 tries left'))),
    );
    final signedIn = await gateway.verify('123456', name: 'Priya Sharma');
    expect(signedIn.name, 'Priya Sharma');
    expect(signedIn.profile?.setupComplete, isFalse);
    expect(await api.hasSession, isTrue);
    expect(server.bodies['POST /v1/auth/otp/verify'], {'phone': '9876543210', 'code': '123456', 'name': 'Priya Sharma'});
  });

  test('renews an expired access token once and retries', () async {
    final server = FakeServer();
    final tokens = MemoryTokenStore();
    final api = ApiClient('http://test', httpClient: server.client, tokens: tokens);
    await api.saveTokens({'accessToken': 'expired', 'refreshToken': 'r1'});

    await api.get('/v1/me');
    expect(server.refreshes, 1);
    expect(server.calls, ['GET /v1/me', 'POST /v1/auth/refresh', 'GET /v1/me']);
    expect(await tokens.read('cp.refreshToken'), 'r2');
  });

  test('says the server is unreachable in plain words', () async {
    final api = ApiClient(
      'http://test',
      httpClient: MockClient((_) async => throw http.ClientException('no route')),
      tokens: MemoryTokenStore(),
    );
    await expectLater(api.get('/v1/me'), throwsA(same(ApiException.offline)));
  });

  test('sends setup answers to the server, and signs out there too', () async {
    final server = FakeServer();
    final api = ApiClient('http://test', httpClient: server.client, tokens: MemoryTokenStore());
    final state = await AppState.load();
    final sync = BackendSync(api, state);
    await sync.registerDevice();
    expect(await api.deviceId, 'dev-1');

    final gateway = ApiOtpGateway(api);
    await gateway.request('9876543210');
    final result = await gateway.verify('123456', name: 'Priya Sharma');
    expect(server.bodies['POST /v1/auth/otp/verify']!['deviceId'], 'dev-1');
    sync.startFrom(result.profile!);
    state.signIn(result.maskedPhone, name: result.name);

    state.completeSetup(
      language: 'hi',
      userType: UserType.student,
      institute: const Institute(category: InstituteCategory.school, name: 'Sanskriti School', city: 'New Delhi', placeId: 'p1'),
      ageBand: AgeBand.a19to25,
      notifications: NotificationFrequency.weekly,
      seniorMode: true,
    );
    await sync.flush();
    expect(server.bodies['PATCH /v1/me'], {
      'userType': 'student',
      'ageBand': 'a19to25',
      'language': 'hi',
      'notifFrequency': 'weekly',
      'seniorMode': true,
      'avatar': '🦉',
    });
    expect(server.bodies['PUT /v1/me/institute'], {'category': 'school', 'placeId': 'p1'});

    // Nothing changed: nothing sent.
    server.calls.clear();
    state.setSeniorMode(true);
    await sync.flush();
    expect(server.calls, isEmpty);

    state.signOut();
    await sync.flush();
    expect(server.calls, ['POST /v1/auth/logout']);
    expect(await api.hasSession, isFalse);
    sync.dispose();
  });
}
