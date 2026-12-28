import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:fit_prep/data/remote/network/interceptor/token_interceptor.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hive/hive.dart';

import '../support/plan_test_support.dart';

class StubAdapter implements HttpClientAdapter {
  StubAdapter(this.respond);
  final Future<ResponseBody> Function(RequestOptions) respond;
  @override
  Future<ResponseBody> fetch(RequestOptions options,
          Stream<Uint8List>? requestStream, Future<void>? cancelFuture) =>
      respond(options);
  @override
  void close({bool force = false}) {}
}

ResponseBody body(int status, Map<String, dynamic> data) =>
    ResponseBody.fromString(
      jsonEncode(data),
      status,
      headers: {
        Headers.contentTypeHeader: [Headers.jsonContentType]
      },
    );

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late Directory directory;
  late Dio dio;
  setUp(() async {
    directory = await openTestStorage();
    dio = Dio(BaseOptions(baseUrl: 'https://example.test'));
    dio.interceptors.add(TokenInterceptor(dio, storage: storage));
  });
  tearDown(() async {
    dio.close(force: true);
    await Hive.close();
    await directory.delete(recursive: true);
  });

  test('simultaneous expired requests share refresh and replay once', () async {
    var logins = 0;
    var protectedCalls = 0;
    final bothExpired = Completer<void>();
    dio.httpClientAdapter = StubAdapter((request) async {
      if (request.path == '/auth/refresh') {
        logins++;
        expect(request.headers['Authorization'], isNull);
        expect(request.data, {'refresh_token': 'test-refresh-token'});
        await bothExpired.future;
        return body(
            200, {'token': 'fresh-token', 'refresh_token': 'fresh-refresh'});
      }
      protectedCalls++;
      if (request.headers['Authorization'] == 'Bearer fresh-token') {
        return body(200, {'plans': []});
      }
      if (protectedCalls == 2) bothExpired.complete();
      return body(401, {'error': 'Invalid or expired token.'});
    });
    await Future.wait([dio.get<dynamic>('/plans'), dio.get<dynamic>('/plans')]);
    expect(logins, 1);
    expect(protectedCalls, 4);
  });

  test('a rejected replay stops rather than refreshing forever', () async {
    var logins = 0;
    var protectedCalls = 0;
    dio.httpClientAdapter = StubAdapter((request) async {
      if (request.path == '/auth/refresh') {
        logins++;
        return body(
            200, {'token': 'fresh-token', 'refresh_token': 'fresh-refresh'});
      }
      protectedCalls++;
      return body(401, {'error': 'Invalid or expired token.'});
    });
    await expectLater(dio.get<dynamic>('/plans'), throwsA(isA<DioException>()));
    expect(logins, 1);
    expect(protectedCalls, 2);
  });

  test('logout during refresh cannot restore credentials or replay work',
      () async {
    final loginStarted = Completer<void>();
    final loginResponse = Completer<ResponseBody>();
    var protectedCalls = 0;
    dio.httpClientAdapter = StubAdapter((request) async {
      if (request.path == '/auth/refresh') {
        loginStarted.complete();
        return loginResponse.future;
      }
      protectedCalls++;
      return body(401, {'error': 'Invalid or expired token.'});
    });
    final request = dio.get<dynamic>('/plans');
    final expectation = expectLater(request, throwsA(isA<DioException>()));
    await loginStarted.future;
    await storage.clearSession();
    loginResponse.complete(body(
        200, {'token': 'must-not-save', 'refresh_token': 'must-not-save'}));
    await expectation;
    expect(storage.getToken(), isNull);
    expect(protectedCalls, 1);
  });

  test('an old queued request cannot use a new session token', () async {
    final revision = storage.sessionRevision.value;
    await signInAs('user-b');
    var calls = 0;
    dio.httpClientAdapter = StubAdapter((request) async {
      calls++;
      return body(200, {});
    });
    await expectLater(
        dio.patch<dynamic>(
          '/plans/plan-1',
          data: {'title': 'old account'},
          options: Options(extra: {'session_revision': revision}),
        ),
        throwsA(isA<DioException>()));
    expect(calls, 0);
  });

  test('public requests strip authorization regardless of header casing',
      () async {
    dio.httpClientAdapter = StubAdapter((request) async {
      expect(request.headers.keys.map((key) => key.toLowerCase()),
          isNot(contains('authorization')));
      return body(200, {});
    });
    await dio.get<dynamic>('/presets',
        options: Options(headers: {'authorization': 'Bearer stale'}));
  });

  test('malformed refresh response does not replace stored credentials',
      () async {
    dio.httpClientAdapter = StubAdapter((request) async {
      if (request.path == '/auth/refresh') {
        return body(200, {'token': 'partial'});
      }
      return body(401, {});
    });
    await expectLater(dio.get<dynamic>('/plans'), throwsA(isA<DioException>()));
    expect(storage.getToken(), 'test-token');
    expect(storage.getRefreshToken(), 'test-refresh-token');
  });

  test('rejected refresh clears credentials without replay', () async {
    var protectedCalls = 0;
    dio.httpClientAdapter = StubAdapter((request) async {
      if (request.path != '/auth/refresh') protectedCalls++;
      return body(401, {});
    });
    await expectLater(dio.get<dynamic>('/plans'), throwsA(isA<DioException>()));
    expect(storage.getToken(), isNull);
    expect(storage.getRefreshToken(), isNull);
    expect(protectedCalls, 1);
  });

  test('transient refresh failure retains session', () async {
    dio.httpClientAdapter = StubAdapter((request) async =>
        body(request.path == '/auth/refresh' ? 503 : 401, {}));
    await expectLater(dio.get<dynamic>('/plans'), throwsA(isA<DioException>()));
    expect(storage.getToken(), 'test-token');
    expect(storage.getRefreshToken(), 'test-refresh-token');
  });
}
