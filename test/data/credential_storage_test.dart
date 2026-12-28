import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:hive/hive.dart';

import '../support/plan_test_support.dart';

class FailingStore extends MemoryCredentialStore {
  @override
  Future<void> write(String value) async => throw StateError('unavailable');
}

class DelayedStore extends MemoryCredentialStore {
  final started = Completer<void>();
  final proceed = Completer<void>();
  @override
  Future<void> write(String value) async {
    started.complete();
    await proceed.future;
    await super.write(value);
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

  test('legacy credentials migrate only after secure write is verified',
      () async {
    final box = Hive.box('settings_box');
    await box.put('auth_token', 'legacy-token');
    await box.put('password', 'legacy-password');
    final secure = MemoryCredentialStore();
    await storage.initializeCredentials(store: secure);
    expect(jsonDecode(secure.value!)['token'], 'legacy-token');
    expect(secure.value, isNot(contains('legacy-password')));
    expect(box.containsKey('auth_token'), isFalse);
    expect(box.containsKey('password'), isFalse);
    final disk =
        await File('${directory.path}/settings_box.hive').readAsBytes();
    final raw = latin1.decode(disk);
    expect(raw, isNot(contains('legacy-token')));
    expect(raw, isNot(contains('legacy-password')));
  });

  test('failed migration leaves legacy credentials intact', () async {
    final box = Hive.box('settings_box');
    await box.put('auth_token', 'legacy-token');
    await box.put('password', 'legacy-password');
    await expectLater(storage.initializeCredentials(store: FailingStore()),
        throwsA(isA<StateError>()));
    expect(box.get('auth_token'), 'legacy-token');
    expect(box.get('password'), 'legacy-password');
  });

  test('previous secure password is removed while access token is retained',
      () async {
    final secure = MemoryCredentialStore()
      ..value =
          jsonEncode({'token': 'legacy-token', 'password': 'legacy-password'});
    await storage.initializeCredentials(store: secure);
    expect(storage.getToken(), 'legacy-token');
    expect(storage.getRefreshToken(), isNull);
    expect(secure.value, isNot(contains('legacy-password')));
  });

  test('credentials remain protected after restart and logout', () async {
    final secure = MemoryCredentialStore();
    await storage.initializeCredentials(store: secure);
    await storage.setTokenPair('saved-token', 'saved-refresh');
    final box = Hive.box('settings_box');
    expect(box.containsKey('auth_token'), isFalse);
    expect(box.containsKey('password'), isFalse);
    await storage.initializeCredentials(store: secure);
    expect(storage.getToken(), 'saved-token');
    expect(storage.getRefreshToken(), 'saved-refresh');
    await storage.clearSession();
    await storage.initializeCredentials(store: secure);
    expect(storage.getToken(), isNull);
    expect(storage.getRefreshToken(), isNull);
    expect(secure.value, isNull);
  });

  test('logout during token persistence cannot restore a session', () async {
    final secure = DelayedStore();
    await storage.initializeCredentials(store: secure);
    final revision = storage.sessionRevision.value;
    final write = storage.setTokenPair('new-token', 'new-refresh',
        expectedRevision: revision);
    final result = expectLater(write, throwsA(isA<StateError>()));
    await secure.started.future;
    final logout = storage.clearSession();
    secure.proceed.complete();
    await result;
    await logout;
    expect(storage.getToken(), isNull);
    expect(secure.value, isNull);
  });
}
