class AuthException implements Exception {
  const AuthException(this.message);

  final String message;

  @override
  String toString() => message;
}

class InvalidAuthSessionException extends AuthException {
  const InvalidAuthSessionException(super.message);
}
