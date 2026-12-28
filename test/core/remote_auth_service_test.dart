import 'dart:io';

import 'package:fit_prep/core/services/auth_service.dart';
import 'package:fit_prep/core/services/remote_auth_service.dart';
import 'package:fit_prep/data/remote/network/dio_client.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hive/hive.dart';

import '../support/plan_test_support.dart';

class AuthClient extends DioClient {
  AuthClient() : super.internal();
  dynamic response;
  dynamic request;
  @override
  Future<dynamic> post(String endpoint, dynamic data,
      {Map<String, dynamic>? headers}) async {
    request = data;
    return response;
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late Directory directory;
  setUp(() async => directory = await openTestStorage());
  tearDown(() async {
    await Hive.close();
    await directory.delete(recursive: true);
  });

  test('login stores the token pair and never stores the password', () async {
    final secure = MemoryCredentialStore();
    await storage.initializeCredentials(store: secure);
    final client = AuthClient()
      ..response = {
        'token': 'access',
        'refresh_token': 'refresh',
        'user': {'id': 'user-a', 'username': 'athlete'},
      };
    await RemoteAuthService(dioClient: client, storage: storage)
        .signIn(username: 'athlete', password: 'secret-password');
    expect(client.request['password'], 'secret-password');
    expect(storage.getToken(), 'access');
    expect(storage.getRefreshToken(), 'refresh');
    expect(secure.value, isNot(contains('secret-password')));
    expect(Hive.box('settings_box').containsKey('password'), isFalse);
  });

  test('login rejects an incomplete token pair without replacing the session',
      () async {
    final client = AuthClient()
      ..response = {
        'token': 'access',
        'user': {'id': 'user-a'}
      };
    await expectLater(
        RemoteAuthService(dioClient: client, storage: storage)
            .signIn(username: 'athlete', password: 'secret'),
        throwsA(isA<AuthException>()));
    expect(storage.getToken(), 'test-token');
    expect(storage.getRefreshToken(), 'test-refresh-token');
  });
}
