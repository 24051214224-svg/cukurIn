// This is a basic Flutter widget test.
//
// To perform an interaction with a widget in your test, use the WidgetTester
// utility in the flutter_test package. For example, you can send tap and scroll
// gestures. You can also use WidgetTester to find child widgets in the widget
// tree, read text, and verify that the values of widget properties are correct.

import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

import 'package:cukurin/core/constants/app_colors.dart';
import 'package:cukurin/core/routing/app_router.dart';
import 'package:cukurin/core/routing/app_routes.dart';
import 'package:cukurin/main.dart';
import 'package:cukurin/screens/auth/login_screen.dart';
import 'package:cukurin/screens/auth/register_screen.dart';
import 'package:cukurin/screens/session/session_screen.dart';
import 'package:cukurin/screens/splash/splash_screen.dart';
import 'package:cukurin/services/auth_api_client.dart';
import 'package:cukurin/services/auth_service.dart';
import 'package:cukurin/services/auth_token_storage.dart';
import 'package:cukurin/services/customer_api_client.dart';
import 'package:cukurin/widgets/cukurin_brand_mark.dart';

void main() {
  testWidgets('app opens the branded splash screen', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(_createApp());
    await tester.pumpAndSettle();

    final app = tester.widget<MaterialApp>(find.byType(MaterialApp));
    expect(app.title, 'CukurIn');
    expect(app.theme?.useMaterial3, isTrue);
    expect(app.theme?.colorScheme.primary, AppColors.midnightNavy);
    expect(find.byType(SplashScreen), findsOneWidget);
    expect(find.text('CukurIn'), findsOneWidget);
    expect(find.text('Temukan Gaya, Atur Waktu.'), findsOneWidget);
  });

  testWidgets('splash screen fits a compact device viewport', (
    WidgetTester tester,
  ) async {
    tester.view.physicalSize = const Size(320, 568);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(_createApp());
    await tester.pumpAndSettle();

    expect(tester.takeException(), isNull);
    expect(find.byType(SplashScreen), findsOneWidget);
  });

  testWidgets('splash screen fits a large device viewport', (
    WidgetTester tester,
  ) async {
    tester.view.physicalSize = const Size(1440, 2560);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(_createApp());
    await tester.pumpAndSettle();

    expect(tester.takeException(), isNull);
    expect(find.byType(SplashScreen), findsOneWidget);
  });

  testWidgets('brand mark renders at compact icon size', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(body: Center(child: CukurinBrandMark(size: 32))),
      ),
    );

    expect(tester.getSize(find.byType(CukurinBrandMark)), const Size(32, 32));
    expect(tester.takeException(), isNull);
  });

  testWidgets('splash Masuk button opens the login screen', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(_createApp());
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(ElevatedButton, 'Masuk'));
    await tester.pumpAndSettle();

    expect(find.byType(LoginScreen), findsOneWidget);
  });

  testWidgets('login validates credentials and opens a stored session', (
    WidgetTester tester,
  ) async {
    final tokenStorage = _MemoryAuthTokenStorage();
    final client = MockClient((request) async {
      if (request.method == 'POST') {
        expect(request.url.path, '/api/auth/login');
        expect(jsonDecode(request.body), {
          'email': 'customer@example.com',
          'password': 'password123',
        });
        return http.Response(
          jsonEncode({
            'success': true,
            'message': 'Login berhasil',
            'data': {
              'token': 'mock-access-token',
              'user': {
                'id': 42,
                'full_name': 'Pelanggan Uji',
                'email': 'customer@example.com',
                'phone_number': '081234567890',
                'role': 'customer',
              },
            },
          }),
          200,
        );
      }

      expect(request.method, 'GET');
      expect(request.headers['authorization'], 'Bearer mock-access-token');
      if (request.url.path == '/api/auth/me') {
        return http.Response(
          jsonEncode({
            'success': true,
            'message': 'Profil berhasil diambil',
            'data': {
              'id': 42,
              'full_name': 'Pelanggan Uji',
              'email': 'customer@example.com',
              'phone_number': '081234567890',
              'role': 'customer',
            },
          }),
          200,
        );
      }
      return _customerEndpointResponse(request);
    });
    final authService = _createAuthService(
      client: client,
      tokenStorage: tokenStorage,
    );
    await tester.pumpWidget(
      MaterialApp(
        home: LoginScreen(authService: authService),
        onGenerateRoute: (settings) => AppRouter.onGenerateRoute(
          settings,
          authService: authService,
          customerApiClient: _createCustomerApiClient(authService),
        ),
      ),
    );

    final fields = find.byType(TextFormField);
    await tester.enterText(fields.at(0), 'invalid-email');
    await tester.enterText(fields.at(1), 'short');
    await tester.tap(find.widgetWithText(ElevatedButton, 'Masuk'));
    await tester.pump();

    expect(find.text('Masukkan alamat email yang valid.'), findsOneWidget);
    expect(find.text('Password minimal 8 karakter.'), findsOneWidget);
    await tester.enterText(fields.at(0), 'customer@example.com');
    await tester.enterText(fields.at(1), 'password123');
    await tester.tap(find.byTooltip('Tampilkan password'));
    await tester.pump();

    expect(
      tester.widget<EditableText>(find.byType(EditableText).at(1)).obscureText,
      isFalse,
    );
    await tester.tap(find.widgetWithText(ElevatedButton, 'Masuk'));
    await tester.pumpAndSettle();

    expect(find.byType(SessionScreen), findsOneWidget);
    expect(await tokenStorage.readToken(), 'mock-access-token');
  });

  testWidgets(
    'login displays loading and API errors without creating a session',
    (WidgetTester tester) async {
      final responseCompleter = Completer<http.Response>();
      final tokenStorage = _MemoryAuthTokenStorage();
      final authService = _createAuthService(
        client: MockClient((_) => responseCompleter.future),
        tokenStorage: tokenStorage,
      );
      await tester.pumpWidget(
        MaterialApp(
          home: LoginScreen(authService: authService),
          onGenerateRoute: (settings) => AppRouter.onGenerateRoute(
            settings,
            authService: authService,
            customerApiClient: _createCustomerApiClient(authService),
          ),
        ),
      );

      final fields = find.byType(TextFormField);
      await tester.enterText(fields.at(0), 'customer@example.com');
      await tester.enterText(fields.at(1), 'password123');
      await tester.tap(find.widgetWithText(ElevatedButton, 'Masuk'));
      await tester.pump();

      expect(tester.widget<TextFormField>(fields.at(0)).enabled, isFalse);
      expect(find.byType(CircularProgressIndicator), findsOneWidget);

      responseCompleter.complete(
        http.Response(
          '{"success":false,"message":"Email atau password salah"}',
          401,
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Email atau password salah.'), findsOneWidget);
      expect(find.byType(SessionScreen), findsNothing);
      expect(await tokenStorage.readToken(), isNull);
    },
  );

  testWidgets('login content scrolls on a compact device viewport', (
    WidgetTester tester,
  ) async {
    tester.view.physicalSize = const Size(320, 568);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(
      MaterialApp(home: LoginScreen(authService: _createAuthService())),
    );
    await tester.pumpAndSettle();

    expect(find.byType(SingleChildScrollView), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('login and register links navigate between auth screens', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(_createApp());
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(ElevatedButton, 'Masuk'));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(TextButton, 'Daftar'));
    await tester.pumpAndSettle();

    expect(find.byType(RegisterScreen), findsOneWidget);
    await tester.ensureVisible(find.widgetWithText(TextButton, 'Masuk'));
    await tester.tap(find.widgetWithText(TextButton, 'Masuk'));
    await tester.pumpAndSettle();

    expect(find.byType(LoginScreen), findsOneWidget);
  });

  testWidgets('startup validates a stored token and restores a valid session', (
    WidgetTester tester,
  ) async {
    final responseCompleter = Completer<http.Response>();
    final tokenStorage = _MemoryAuthTokenStorage('valid-access-token');
    var profileRequests = 0;
    final client = MockClient((request) {
      if (request.url.path != '/api/auth/me') {
        return Future.value(_customerEndpointResponse(request));
      }
      profileRequests++;
      expect(request.method, 'GET');
      expect(request.url.path, '/api/auth/me');
      expect(request.headers['authorization'], 'Bearer valid-access-token');
      return responseCompleter.future;
    });
    final authService = _createAuthService(
      client: client,
      tokenStorage: tokenStorage,
    );

    await tester.pumpWidget(_createApp(authService));
    expect(find.text('Memeriksa sesi Anda...'), findsOneWidget);
    expect(find.byType(SessionScreen), findsNothing);

    responseCompleter.complete(_currentUserResponse());
    await tester.pumpAndSettle();

    expect(find.byType(SessionScreen), findsOneWidget);
    expect(find.text('Halo, Ayu'), findsOneWidget);
    expect(profileRequests, 1);
    expect(await tokenStorage.readToken(), 'valid-access-token');
    client.close();
  });

  testWidgets('startup clears an invalid token and shows login', (
    WidgetTester tester,
  ) async {
    final tokenStorage = _MemoryAuthTokenStorage('expired-access-token');
    final client = MockClient((request) async {
      expect(request.method, 'GET');
      expect(request.url.path, '/api/auth/me');
      return http.Response(
        '{"success":false,"message":"Token tidak valid atau kedaluwarsa"}',
        401,
      );
    });
    final authService = _createAuthService(
      client: client,
      tokenStorage: tokenStorage,
    );

    await tester.pumpWidget(_createApp(authService));
    await tester.pumpAndSettle();

    expect(find.byType(LoginScreen), findsOneWidget);
    expect(find.byType(SessionScreen), findsNothing);
    expect(await tokenStorage.readToken(), isNull);
    client.close();
  });

  testWidgets('startup with no token opens splash without an API request', (
    WidgetTester tester,
  ) async {
    var requestCount = 0;
    final client = MockClient((_) async {
      requestCount++;
      throw StateError('No request is expected without a stored token.');
    });
    final tokenStorage = _MemoryAuthTokenStorage();

    await tester.pumpWidget(
      _createApp(
        _createAuthService(client: client, tokenStorage: tokenStorage),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.byType(SplashScreen), findsOneWidget);
    expect(requestCount, 0);
    expect(await tokenStorage.readToken(), isNull);
    client.close();
  });

  testWidgets('startup network failure shows retry and keeps token', (
    WidgetTester tester,
  ) async {
    final tokenStorage = _MemoryAuthTokenStorage('stored-access-token');
    final client = MockClient(
      (_) async => throw http.ClientException('Connection failed'),
    );
    final authService = _createAuthService(
      client: client,
      tokenStorage: tokenStorage,
    );

    await tester.pumpWidget(_createApp(authService));
    await tester.pumpAndSettle();

    expect(
      find.text(
        'Tidak dapat terhubung ke server. Periksa koneksi internet Anda.',
      ),
      findsOneWidget,
    );
    expect(find.text('Coba lagi'), findsOneWidget);
    expect(find.byType(SessionScreen), findsNothing);
    expect(await tokenStorage.readToken(), 'stored-access-token');
    client.close();
  });

  testWidgets('logout clears token and Back cannot return to the session', (
    WidgetTester tester,
  ) async {
    final tokenStorage = _MemoryAuthTokenStorage('valid-access-token');
    final client = MockClient((request) async {
      expect(request.method, 'GET');
      if (request.url.path == '/api/auth/me') {
        return _currentUserResponse();
      }
      return _customerEndpointResponse(request);
    });
    final authService = _createAuthService(
      client: client,
      tokenStorage: tokenStorage,
    );

    await tester.pumpWidget(_createApp(authService));
    await tester.pumpAndSettle();
    expect(find.byType(SessionScreen), findsOneWidget);

    await tester.tap(find.text('Akun'));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(OutlinedButton, 'Keluar'));
    await tester.pumpAndSettle();

    expect(find.byType(LoginScreen), findsOneWidget);
    expect(find.byType(SessionScreen), findsNothing);
    expect(await tokenStorage.readToken(), isNull);
    expect(
      tester.state<NavigatorState>(find.byType(Navigator)).canPop(),
      isFalse,
    );

    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(find.byType(SessionScreen), findsNothing);
    client.close();
  });

  testWidgets('unauthenticated session route redirects to login', (
    WidgetTester tester,
  ) async {
    final authService = _createAuthService();
    await tester.pumpWidget(
      MaterialApp(
        initialRoute: AppRoutes.session,
        onGenerateRoute: (settings) => AppRouter.onGenerateRoute(
          settings,
          authService: authService,
          customerApiClient: _createCustomerApiClient(authService),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.byType(LoginScreen), findsOneWidget);
    expect(find.byType(SessionScreen), findsNothing);
  });

  test('deep-link initial route creates only the requested route', () {
    final authService = _createAuthService();
    final customerApiClient = _createCustomerApiClient(authService);

    final routes = AppRouter.onGenerateInitialRoutes(
      AppRoutes.session,
      authService: authService,
      customerApiClient: customerApiClient,
    );

    expect(routes, hasLength(1));
    expect(routes.single.settings.name, AppRoutes.session);
  });

  testWidgets('invalid stored token is cleared and redirected to login', (
    WidgetTester tester,
  ) async {
    final tokenStorage = _MemoryAuthTokenStorage('expired-token');
    final client = MockClient((request) async {
      expect(request.method, 'GET');
      expect(request.url.path, '/api/auth/me');
      expect(request.headers['authorization'], 'Bearer expired-token');
      return http.Response(
        '{"success":false,"message":"Token tidak valid atau kedaluwarsa"}',
        401,
      );
    });
    final authService = _createAuthService(
      client: client,
      tokenStorage: tokenStorage,
    );
    await tester.pumpWidget(
      MaterialApp(
        initialRoute: AppRoutes.session,
        onGenerateRoute: (settings) => AppRouter.onGenerateRoute(
          settings,
          authService: authService,
          customerApiClient: _createCustomerApiClient(authService),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.byType(LoginScreen), findsOneWidget);
    expect(find.byType(SessionScreen), findsNothing);
    expect(await tokenStorage.readToken(), isNull);
  });

  testWidgets('register validates required fields and emits API-ready data', (
    WidgetTester tester,
  ) async {
    tester.view.physicalSize = const Size(400, 1200);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final tokenStorage = _MemoryAuthTokenStorage();
    final client = MockClient((request) async {
      expect(request.url.path, '/api/auth/register');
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
            'id': 43,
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
    final authService = _createAuthService(
      client: client,
      tokenStorage: tokenStorage,
    );
    await tester.pumpWidget(
      MaterialApp(
        home: RegisterScreen(authService: authService),
        onGenerateRoute: (settings) => AppRouter.onGenerateRoute(
          settings,
          authService: authService,
          customerApiClient: _createCustomerApiClient(authService),
        ),
      ),
    );

    final fields = find.byType(TextFormField);
    await tester.enterText(fields.at(0), 'Al');
    await tester.enterText(fields.at(1), 'invalid-email');
    await tester.enterText(fields.at(2), '12345');
    await tester.enterText(fields.at(3), 'short');
    await tester.enterText(fields.at(4), 'different');
    await tester.tap(find.widgetWithText(ElevatedButton, 'Daftar'));
    await tester.pump();

    expect(find.text('Nama minimal 3 karakter.'), findsOneWidget);
    expect(find.text('Masukkan alamat email yang valid.'), findsOneWidget);
    expect(
      find.text('Nomor telepon harus terdiri dari 10–20 karakter.'),
      findsOneWidget,
    );
    expect(find.text('Password minimal 8 karakter.'), findsOneWidget);
    expect(find.text('Konfirmasi password tidak sama.'), findsOneWidget);

    await tester.enterText(fields.at(0), 'Ayu Pratama');
    await tester.enterText(fields.at(1), 'ayu@example.com');
    await tester.enterText(fields.at(2), '081234567890');
    await tester.enterText(fields.at(3), 'password123');
    await tester.enterText(fields.at(4), 'password123');
    await tester.tap(find.byTooltip('Tampilkan password').first);
    await tester.pump();

    expect(
      tester.widget<EditableText>(find.byType(EditableText).at(3)).obscureText,
      isFalse,
    );
    await tester.tap(find.widgetWithText(ElevatedButton, 'Daftar'));
    await tester.pumpAndSettle();

    expect(find.byType(LoginScreen), findsOneWidget);
    expect(find.text('Pendaftaran berhasil. Silakan masuk.'), findsOneWidget);
    expect(await tokenStorage.readToken(), isNull);
  });

  testWidgets('register content scrolls on a compact device viewport', (
    WidgetTester tester,
  ) async {
    tester.view.physicalSize = const Size(320, 568);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(
      MaterialApp(home: RegisterScreen(authService: _createAuthService())),
    );
    await tester.pumpAndSettle();

    expect(find.byType(SingleChildScrollView), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}

AuthService _createAuthService({
  http.Client? client,
  _MemoryAuthTokenStorage? tokenStorage,
}) {
  return AuthService(
    apiClient: AuthApiClient(
      client:
          client ??
          MockClient(
            (_) async => http.Response(
              '{"success":false,"message":"Mock response"}',
              500,
            ),
          ),
      baseUri: Uri.parse('https://api.example.test/api/'),
    ),
    tokenStorage: tokenStorage ?? _MemoryAuthTokenStorage(),
  );
}

MyApp _createApp([AuthService? authService]) {
  final service = authService ?? _createAuthService();
  return MyApp(
    authService: service,
    customerApiClient: _createCustomerApiClient(service),
  );
}

CustomerApiClient _createCustomerApiClient(AuthService authService) {
  return CustomerApiClient(
    client: authService.apiClient.client,
    baseUri: Uri.parse('https://api.example.test/api/'),
    tokenStorage: authService.tokenStorage,
  );
}

http.Response _customerEndpointResponse(http.Request request) {
  final Object data;
  switch (request.url.path) {
    case '/api/barbers':
      expect(request.url.queryParameters, {'is_available': 'true'});
      data = const [];
      break;
    case '/api/services':
    case '/api/bookings':
    case '/api/queues/my':
    case '/api/barbers/status':
      data = const [];
      break;
    default:
      throw StateError('Unexpected customer endpoint: ${request.url}');
  }
  return http.Response(jsonEncode({'success': true, 'data': data}), 200);
}

class _MemoryAuthTokenStorage implements AuthTokenStorage {
  _MemoryAuthTokenStorage([this._token]);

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

http.Response _currentUserResponse() {
  return http.Response(
    jsonEncode({
      'success': true,
      'message': 'Profil berhasil diambil',
      'data': {
        'id': 42,
        'full_name': 'Ayu Pratama',
        'email': 'ayu@example.com',
        'phone_number': '081234567890',
        'role': 'customer',
      },
    }),
    200,
  );
}
