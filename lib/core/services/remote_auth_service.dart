import 'package:fit_prep/data/offline/hive.dart';
import 'package:fit_prep/data/remote/network/dio_client.dart';
import 'package:flutter_timezone/flutter_timezone.dart';

import 'auth_service.dart';

class RemoteAuthService implements AuthService {
  RemoteAuthService({
    DioClient? dioClient,
    HiveStorage? storage,
  })  : _dioClient = dioClient ?? DioClient(),
        _storage = storage ?? HiveStorage.instance;

  final DioClient _dioClient;
  final HiveStorage _storage;

  @override
  Future<void> signUp({
    required String username,
    required String email,
    required String password,
  }) async {
    String timezone = 'UTC';
    try {
      timezone = await FlutterTimezone.getLocalTimezone();
    } catch (_) {
      // Match the backend's fallback on platforms without timezone support.
    }
    final response = await _request(
      '/auth/register',
      {
        'username': username.trim(),
        'email': email.trim(),
        'password': password,
        'timezone': timezone,
      },
    );

    await _saveAuthSession(response, password: password);
  }

  @override
  Future<void> signIn({
    required String username,
    required String password,
  }) async {
    final response = await _request(
      '/auth/login',
      {
        'username': username.trim(),
        'password': password,
      },
    );

    await _saveAuthSession(response, password: password);
  }

  // log out and clear session data
  Future<void> signOut() async {
    await _storage.clearSession();
  }

  Future<Map<String, dynamic>> _request(
    String endpoint,
    Map<String, dynamic> body,
  ) async {
    try {
      final response = await _dioClient.post(endpoint, body);
      if (response is Map<String, dynamic>) {
        return response;
      }

      throw const AuthException('Unexpected response from server.');
    } on AuthException {
      rethrow;
    } catch (error) {
      throw AuthException(error.toString());
    }
  }

  Future<void> _saveAuthSession(
    Map<String, dynamic> response, {
    required String password,
  }) async {
    final token = response['token']?.toString();
    final user = response['user'];

    if (token == null || token.isEmpty) {
      throw const AuthException('Server did not return an auth token.');
    }
    if (user is! Map<String, dynamic> ||
        user['id'] is! String ||
        (user['id'] as String).isEmpty) {
      throw const AuthException('Server did not return a user profile.');
    }

    await _storage.clearSession();
    await _storage.setToken(token);
    await _storage.setPassword(password);

    await _storage.saveUserProfile(user);
    final username = user['username']?.toString();
    final email = user['email']?.toString();

    if (username != null && username.isNotEmpty) {
      await _storage.setUsername(username);
    }
    if (email != null && email.isNotEmpty) {
      await _storage.setEmail(email);
    }
    await _storage.setIsLoggedIn(true);
    _storage.notifySessionChanged();
  }
}
