import 'package:dio/dio.dart';
import 'package:fit_prep/data/offline/hive.dart';

class TokenInterceptor extends Interceptor {
  TokenInterceptor(this._dio, {HiveStorage? storage})
      : _storage = storage ?? HiveStorage.instance;

  final Dio _dio;
  final HiveStorage _storage;
  Future<void>? _refresh;
  int? _refreshRevision;

  bool _isPublic(RequestOptions options) =>
      options.extra['skip_auth_token'] == true ||
      options.path == '/auth/login' ||
      options.path == '/auth/register' ||
      options.path == '/auth/refresh' ||
      options.path == '/auth/logout' ||
      options.path == '/presets';

  @override
  void onRequest(RequestOptions options, RequestInterceptorHandler handler) {
    if (_isPublic(options)) {
      options.headers
          .removeWhere((key, _) => key.toLowerCase() == 'authorization');
      handler.next(options);
      return;
    }
    options.extra.putIfAbsent(
      'session_revision',
      () => _storage.sessionRevision.value,
    );
    if (options.extra['session_revision'] != _storage.sessionRevision.value) {
      handler.reject(DioException(
        requestOptions: options,
        type: DioExceptionType.cancel,
        message: 'Session changed.',
      ));
      return;
    }
    final token = _storage.getToken();
    if (token != null) options.headers['Authorization'] = 'Bearer $token';
    handler.next(options);
  }

  @override
  Future<void> onError(
      DioException err, ErrorInterceptorHandler handler) async {
    final options = err.requestOptions;
    final revision = options.extra['session_revision'];
    if (err.response?.statusCode != 401 ||
        _isPublic(options) ||
        options.extra['skip_auth_refresh'] == true ||
        options.extra['auth_retried'] == true ||
        revision != _storage.sessionRevision.value) {
      handler.next(err);
      return;
    }
    try {
      final token = _storage.getToken();
      if (options.headers['Authorization'] == 'Bearer $token') {
        if (_refresh == null || _refreshRevision != revision) {
          _refreshRevision = revision as int;
          _refresh = _refreshToken(revision);
        }
        final pending = _refresh!;
        try {
          await pending;
        } finally {
          if (identical(_refresh, pending)) _refresh = null;
        }
      }
      if (revision != _storage.sessionRevision.value) {
        handler.next(err);
        return;
      }
      if (options.cancelToken?.isCancelled == true || options.data is Stream) {
        handler.next(err);
        return;
      }
      options.extra['auth_retried'] = true;
      options.headers['Authorization'] = 'Bearer ${_storage.getToken()}';
      handler.resolve(await _dio.fetch<dynamic>(options));
    } on DioException catch (error) {
      if (error.response?.statusCode == 401 &&
          (error.requestOptions.path == '/auth/refresh' ||
              error.requestOptions.extra['auth_retried'] == true) &&
          revision == _storage.sessionRevision.value) {
        await _storage.clearSession();
      }
      handler.next(error);
    } catch (_) {
      handler.next(err);
    }
  }

  Future<void> _refreshToken(int revision) async {
    final refreshToken = _storage.getRefreshToken();
    if (refreshToken == null) {
      if (revision == _storage.sessionRevision.value) {
        await _storage.clearSession();
      }
      throw StateError('Sign in again to renew your session.');
    }
    final response = await _dio.post<dynamic>(
      '/auth/refresh',
      data: {'refresh_token': refreshToken},
      options:
          Options(extra: {'skip_auth_token': true, 'skip_auth_refresh': true}),
    );
    if (revision != _storage.sessionRevision.value) {
      throw StateError('Session changed.');
    }
    final data = response.data;
    final token = data is Map ? data['token'] : null;
    final nextRefreshToken = data is Map ? data['refresh_token'] : null;
    if (token is! String ||
        token.isEmpty ||
        nextRefreshToken is! String ||
        nextRefreshToken.isEmpty) {
      throw const FormatException('Missing token pair.');
    }
    await _storage.setTokenPair(token, nextRefreshToken,
        expectedRevision: revision);
  }
}
