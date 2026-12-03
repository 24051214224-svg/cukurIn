import 'package:flutter/services.dart';

import '../models/auth_session.dart';
import '../models/login_credentials.dart';
import '../models/register_credentials.dart';
import 'auth_api_client.dart';
import 'auth_exception.dart';
import 'auth_token_storage.dart';

class AuthService {
  const AuthService({required this.apiClient, required this.tokenStorage});

  final AuthApiClient apiClient;
  final AuthTokenStorage tokenStorage;

  Future<AuthenticatedUser> register(RegisterCredentials credentials) {
    return apiClient.register(credentials);
  }

  Future<AuthSession> login(LoginCredentials credentials) async {
    final session = await apiClient.login(credentials);
    try {
      await tokenStorage.writeToken(session.accessToken);
    } on PlatformException {
      throw const AuthException(
        'Login berhasil, tetapi sesi tidak dapat disimpan dengan aman. Coba lagi.',
      );
    }
    return session;
  }

  Future<SessionRestoreResult> restoreSession() async {
    final String? token;
    try {
      token = await tokenStorage.readToken();
    } on PlatformException {
      throw const AuthException('Sesi tidak dapat diperiksa. Coba lagi.');
    }

    if (token == null || token.isEmpty) {
      return const SessionRestoreResult.noToken();
    }

    try {
      final user = await apiClient.currentUser(token);
      return SessionRestoreResult.authenticated(user);
    } on InvalidAuthSessionException {
      try {
        await tokenStorage.clearToken();
      } on PlatformException {
        throw const AuthException(
          'Sesi berakhir tetapi tidak dapat dihapus. Silakan coba lagi.',
        );
      }
      return const SessionRestoreResult.expired();
    }
  }

  Future<bool> hasSession() async {
    final result = await restoreSession();
    return result.status == SessionRestoreStatus.authenticated;
  }

  Future<void> logout() async {
    try {
      await tokenStorage.clearToken();
    } on PlatformException {
      throw const AuthException('Sesi tidak dapat dihapus. Coba lagi.');
    }
  }
}

enum SessionRestoreStatus { noToken, authenticated, expired }

class SessionRestoreResult {
  const SessionRestoreResult._({required this.status, this.user});

  const SessionRestoreResult.noToken()
    : this._(status: SessionRestoreStatus.noToken);

  const SessionRestoreResult.authenticated(AuthenticatedUser user)
    : this._(status: SessionRestoreStatus.authenticated, user: user);

  const SessionRestoreResult.expired()
    : this._(status: SessionRestoreStatus.expired);

  final SessionRestoreStatus status;
  final AuthenticatedUser? user;
}
