enum AppEnvironment { development, production }

class AppConfig {
  const AppConfig._({required this.environment, required this.apiBaseUrl});

  final AppEnvironment environment;
  final Uri apiBaseUrl;

  factory AppConfig.fromValues({
    required AppEnvironment environment,
    required String apiBaseUrl,
    bool allowInsecureDevelopment = false,
  }) {
    final uri = Uri.tryParse(apiBaseUrl.trim());
    final allowHttp =
        environment == AppEnvironment.development && allowInsecureDevelopment;
    if (uri == null ||
        !uri.hasAuthority ||
        uri.host.isEmpty ||
        uri.userInfo.isNotEmpty ||
        uri.hasQuery ||
        uri.hasFragment ||
        (uri.scheme != 'https' && !(allowHttp && uri.scheme == 'http'))) {
      // Do not include the original value: it may contain credentials.
      throw const FormatException('A valid API base URL is required.');
    }
    return AppConfig._(environment: environment, apiBaseUrl: uri);
  }
}
