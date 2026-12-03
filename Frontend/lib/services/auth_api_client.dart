import 'dart:async';
import 'dart:convert';

import 'package:http/http.dart' as http;

import '../models/auth_session.dart';
import '../models/login_credentials.dart';
import '../models/register_credentials.dart';
import 'auth_exception.dart';

class AuthApiClient {
  AuthApiClient({
    required this.client,
    required Uri baseUri,
    this.timeout = const Duration(seconds: 15),
  }) : _baseUri = _withTrailingSlash(baseUri);

  final http.Client client;
  final Uri _baseUri;
  final Duration timeout;

  Future<AuthenticatedUser> register(RegisterCredentials credentials) async {
    final response = await _post('auth/register', {
      'full_name': credentials.fullName,
      'email': credentials.email,
      'phone_number': credentials.phoneNumber,
      'password': credentials.password,
    });

    if (response.statusCode != 201 || response.body['success'] != true) {
      throw _errorFor(response, isRegister: true);
    }

    try {
      final data = _objectValue(response.body['data']);
      return AuthenticatedUser.fromJson(data);
    } on FormatException {
      throw const AuthException(
        'Respons pendaftaran dari server tidak valid.',
      );
    }
  }

  Future<AuthSession> login(LoginCredentials credentials) async {
    final response = await _post('auth/login', {
      'email': credentials.email,
      'password': credentials.password,
    });

    if (response.statusCode != 200 || response.body['success'] != true) {
      throw _errorFor(response, isRegister: false);
    }

    final Map<String, dynamic> data;
    final AuthenticatedUser user;
    try {
      data = _objectValue(response.body['data']);
      user = AuthenticatedUser.fromJson(_objectValue(data['user']));
    } on FormatException {
      throw const AuthException('Respons login dari server tidak valid.');
    }
    final token = data['token'];
    if (token is! String || token.isEmpty) {
      throw const AuthException('Respons login dari server tidak valid.');
    }
    return AuthSession(accessToken: token, user: user);
  }

  Future<AuthenticatedUser> currentUser(String accessToken) async {
    final response = await _request(
      client.get(
        _baseUri.resolve('auth/me'),
        headers: {'authorization': 'Bearer $accessToken'},
      ),
    );
    if (response.statusCode == 401 || response.statusCode == 404) {
      throw const InvalidAuthSessionException(
        'Sesi Anda berakhir. Silakan masuk kembali.',
      );
    }
    if (response.statusCode != 200 || response.body['success'] != true) {
      throw const AuthException(
        'Sesi tidak dapat diverifikasi. Coba lagi nanti.',
      );
    }

    try {
      return AuthenticatedUser.fromJson(_objectValue(response.body['data']));
    } on FormatException {
      throw const AuthException('Respons profil dari server tidak valid.');
    }
  }

  Future<_ApiResponse> _post(String path, Map<String, String> body) {
    return _request(
      client.post(
        _baseUri.resolve(path),
        headers: const {'content-type': 'application/json'},
        body: jsonEncode(body),
      ),
    );
  }

  Future<_ApiResponse> _request(Future<http.Response> request) async {
    final http.Response response;
    try {
      response = await request.timeout(timeout);
    } on TimeoutException {
      throw const AuthException(
        'Server terlalu lama merespons. Coba lagi sebentar lagi.',
      );
    } on http.ClientException {
      throw const AuthException(
        'Tidak dapat terhubung ke server. Periksa koneksi internet Anda.',
      );
    }

    final Map<String, dynamic> responseBody;
    try {
      responseBody = _objectValue(jsonDecode(response.body));
    } on FormatException {
      throw const AuthException('Respons server tidak valid. Coba lagi nanti.');
    }

    return _ApiResponse(statusCode: response.statusCode, body: responseBody);
  }

  AuthException _errorFor(
    _ApiResponse response, {
    required bool isRegister,
  }) {
    final statusCode = response.statusCode;
    if (isRegister) {
      if (statusCode == 409) {
        return const AuthException(
          'Email atau nomor telepon sudah terdaftar.',
        );
      }
      if (statusCode == 400) {
        return AuthException(_registrationValidationMessage(response.body));
      }
      if (statusCode >= 500) {
        return const AuthException(
          'Layanan sedang bermasalah. Coba lagi nanti.',
        );
      }
      return const AuthException('Pendaftaran gagal. Periksa data Anda.');
    }

    if (statusCode == 401) {
      return const AuthException('Email atau password salah.');
    }
    if (statusCode == 403) {
      return const AuthException('Akun Anda tidak aktif. Hubungi dukungan.');
    }
    if (statusCode == 400) {
      return const AuthException(
        'Periksa kembali format email dan password Anda.',
      );
    }
    if (statusCode >= 500) {
      return const AuthException(
        'Layanan sedang bermasalah. Coba lagi nanti.',
      );
    }
    return const AuthException('Login gagal. Coba lagi.');
  }

  String _registrationValidationMessage(Map<String, dynamic> body) {
    final errors = body['errors'];
    if (errors is List) {
      for (final error in errors) {
        if (error is! Map) {
          continue;
        }
        final path = error['path'];
        if (path is! List || path.isEmpty) {
          continue;
        }

        switch (path.first) {
          case 'full_name':
            return 'Nama minimal 3 karakter.';
          case 'email':
            return 'Masukkan alamat email yang valid.';
          case 'phone_number':
            return 'Nomor telepon harus terdiri dari 10–20 karakter.';
          case 'password':
            return 'Password minimal 8 karakter.';
        }
      }
    }
    return 'Periksa kembali data pendaftaran Anda.';
  }

  static Map<String, dynamic> _objectValue(Object? value) {
    if (value is Map<String, dynamic>) {
      return value;
    }
    throw const FormatException('Respons server tidak valid.');
  }

  static Uri _withTrailingSlash(Uri uri) {
    final path = uri.path.endsWith('/') ? uri.path : '${uri.path}/';
    return uri.replace(path: path);
  }
}

class _ApiResponse {
  const _ApiResponse({required this.statusCode, required this.body});

  final int statusCode;
  final Map<String, dynamic> body;
}
