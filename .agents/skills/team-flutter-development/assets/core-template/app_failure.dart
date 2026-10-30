class AppFailure implements Exception {
  const AppFailure({required this.code, required this.message});

  final String code;
  // Caller supplies public, actionable text, never a raw server body.
  final String message;

  @override
  String toString() => message;
}
