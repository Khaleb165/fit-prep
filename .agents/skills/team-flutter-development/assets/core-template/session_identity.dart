class SessionIdentity {
  const SessionIdentity({
    required this.accountId,
    required this.environmentId,
    required this.revision,
  });

  final String accountId;
  final String environmentId;
  final int revision;

  bool matches(SessionIdentity? current) =>
      current != null &&
      accountId == current.accountId &&
      environmentId == current.environmentId &&
      revision == current.revision;

  void ensureCurrent(SessionIdentity? current) {
    if (!matches(current)) throw const SessionChanged();
  }
}

class SessionChanged implements Exception {
  const SessionChanged();

  @override
  String toString() => 'Your session changed. Please reopen this screen.';
}
