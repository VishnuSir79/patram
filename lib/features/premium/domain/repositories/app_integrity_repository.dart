enum AppIntegrityFailureKind { unconfigured, unavailable, rejected }

final class AppIntegrityFailure implements Exception {
  const AppIntegrityFailure({required this.kind, required this.code});

  final AppIntegrityFailureKind kind;
  final String code;

  @override
  String toString() => 'AppIntegrityFailure($code)';
}

/// Obtains an opaque Play Integrity token for server-side verification.
abstract interface class AppIntegrityRepository {
  bool get isConfigured;

  Future<void> prepare();

  Future<String> requestToken(String requestHash);
}
