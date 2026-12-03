import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

import 'package:cukurin/models/login_credentials.dart';
import 'package:cukurin/models/register_credentials.dart';
import 'package:cukurin/services/auth_api_client.dart';
import 'package:cukurin/services/auth_exception.dart';
import 'package:cukurin/services/auth_service.dart';
import 'package:cukurin/services/auth_token_storage.dart';

void main() {
  const baseUri = 'https://api.example.test/api/';

  test(
    'register sends API contract fields and does not create a session',
    () async {
      final tokenStorage = _MemoryAuthTokenStorage();
      final client = MockClient((request) async {
        expect(request.method, 'POST');
        expect(request.url.toString(), '${baseUri}auth/register');
        expect(request.headers['content-type'], 'application/json');
        expect(jsonDecode(request.body), {
          'full_name': 'Ayu Pratama',
          'email': 'ayu@example.com',
          'phone_number': '081234567890',
          'password': 'password123',
        });
        return http.Response(
          jsonEncode({
            'success': true,
            'message': 'Registrasi berhasil',
            'data': {
              'id': 42,
              'full_name': 'Ayu Pratama',
              'email': 'ayu@example.com',
              'phone_number': '081234567890',
              'role': 'customer',
              'created_at': '2026-11-27T00:00:00.000Z',
            },
          }),
          201,
        );
      });
      final service = _service(client, tokenStorage);

      final user = await service.register(
        const RegisterCredentials(
          fullName: 'Ayu Pratama',
          email: 'ayu@example.com',
          phoneNumber: '081234567890',
          password: 'password123',
        ),
      );

      expect(user.fullName, 'Ayu Pratama');
      expect(user.role, 'customer');
      expect(await tokenStorage.readToken(), isNull);
      client.close();
    },
  );

  test('login saves only the API-issued access token', () async {
    final tokenStorage = _MemoryAuthTokenStorage();
    final client = MockClient((request) async {
      expect(request.method, 'POST');
      expect(request.url.toString(), '${baseUri}auth/login');
      expect(jsonDecode(request.body), {
        'email': 'ayu@example.com',
        'password': 'password123',
      });
      return http.Response(
        jsonEncode({
          'success': true,
          'message': 'Login berhasil',
          'data': {
            'token': 'issued-access-token',
            'user': {
              'id': 42,
              'full_name': 'Ayu Pratama',
              'email': 'ayu@example.com',
              'phone_number': '081234567890',
              'role': 'customer',
            },
          },
        }),
        200,
      );
    });
    final service = _service(client, tokenStorage);

    final session = await service.login(
      const LoginCredentials(email: 'ayu@example.com', password: 'password123'),
    );

    expect(session.user.fullName, 'Ayu Pratama');
    expect(session.accessToken, 'issued-access-token');
    expect(await tokenStorage.readToken(), 'issued-access-token');
    client.close();
  });

  test('login maps invalid credentials to a customer-friendly error', () async {
    final client = MockClient(
      (_) async => http.Response(
        '{"success":false,"message":"Email atau password salah"}',
        401,
      ),
    );
    final service = _service(client, _MemoryAuthTokenStorage());

    await expectLater(
      service.login(
        const LoginCredentials(
          email: 'ayu@example.com',
          password: 'password123',
        ),
      ),
      throwsA(
        isA<AuthException>().having(
          (error) => error.message,
          'message',
          'Email atau password salah.',
        ),
      ),
    );
    client.close();
  });

  test('login rejects a successful response without a token', () async {
    final client = MockClient(
      (_) async => http.Response(
        '{"success":true,"data":{"user":{"id":42,"full_name":"Ayu Pratama","email":"ayu@example.com","phone_number":"081234567890","role":"customer"}}}',
        200,
      ),
    );
    final service = _service(client, _MemoryAuthTokenStorage());

    await expectLater(
      service.login(
        const LoginCredentials(
          email: 'ayu@example.com',
          password: 'password123',
        ),
      ),
      throwsA(
        isA<AuthException>().having(
          (error) => error.message,
          'message',
          'Respons login dari server tidak valid.',
        ),
      ),
    );
    client.close();
  });

  test('register maps duplicate account response to a clear message', () async {
    final client = MockClient(
      (_) async => http.Response(
        '{"success":false,"message":"Email atau nomor HP sudah terdaftar"}',
        409,
      ),
    );
    final service = _service(client, _MemoryAuthTokenStorage());

    await expectLater(
      service.register(
        const RegisterCredentials(
          fullName: 'Ayu Pratama',
          email: 'ayu@example.com',
          phoneNumber: '081234567890',
          password: 'password123',
        ),
      ),
      throwsA(
        isA<AuthException>().having(
          (error) => error.message,
          'message',
          'Email atau nomor telepon sudah terdaftar.',
        ),
      ),
    );
    client.close();
  });

  test('network failure is reported without exposing request data', () async {
    final client = MockClient((_) async {
      throw http.ClientException('connection refused');
    });
    final service = _service(client, _MemoryAuthTokenStorage());

    await expectLater(
      service.login(
        const LoginCredentials(
          email: 'ayu@example.com',
          password: 'password123',
        ),
      ),
      throwsA(
        isA<AuthException>().having(
          (error) => error.message,
          'message',
          'Tidak dapat terhubung ke server. Periksa koneksi internet Anda.',
        ),
      ),
    );
    client.close();
  });
}

AuthService _service(http.Client client, AuthTokenStorage tokenStorage) {
  return AuthService(
    apiClient: AuthApiClient(client: client, baseUri: Uri.parse(baseUri)),
    tokenStorage: tokenStorage,
  );
}

const baseUri = 'https://api.example.test/api/';

class _MemoryAuthTokenStorage implements AuthTokenStorage {
  String? _token;

  @override
  Future<String?> readToken() async => _token;

  @override
  Future<void> writeToken(String token) async {
    _token = token;
  }

  @override
  Future<void> clearToken() async {
    _token = null;
  }
}
