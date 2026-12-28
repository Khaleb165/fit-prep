import 'package:flutter_secure_storage/flutter_secure_storage.dart';

abstract class CredentialStore {
  Future<String?> read();
  Future<void> write(String value);
  Future<void> delete();
}

class PlatformCredentialStore implements CredentialStore {
  static const _key = 'fit_prep_credentials_v1';
  final _storage = const FlutterSecureStorage();

  @override
  Future<String?> read() => _storage.read(key: _key);
  @override
  Future<void> write(String value) => _storage.write(key: _key, value: value);
  @override
  Future<void> delete() => _storage.delete(key: _key);
}
