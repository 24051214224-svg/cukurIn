import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

import 'package:cukurin/core/theme/app_theme.dart';
import 'package:cukurin/core/formatters/customer_formatters.dart';
import 'package:cukurin/core/routing/app_router.dart';
import 'package:cukurin/models/auth_session.dart';
import 'package:cukurin/screens/session/session_screen.dart';
import 'package:cukurin/services/auth_api_client.dart';
import 'package:cukurin/services/auth_service.dart';
import 'package:cukurin/services/auth_token_storage.dart';
import 'package:cukurin/services/customer_api_client.dart';

void main() {
  testWidgets(
    'dashboard renders API profile, active booking, queue and catalog',
    (WidgetTester tester) async {
      final client = MockClient(_dashboardResponse);
      final (authService, customerApiClient) = _services(client);

      await tester.pumpWidget(_app(authService, customerApiClient));
      await tester.pumpAndSettle();

      expect(find.text('Halo, Ayu'), findsOneWidget);
      expect(find.text('CUK-001 · Rp 35.000'), findsOneWidget);
      expect(find.text('Antrean 7 · Menunggu antrean'), findsOneWidget);
      expect(find.text('Potong rambut'), findsOneWidget);
      expect(find.text('Budi Barber'), findsNWidgets(2));
      expect(
        find.text(
          formatCustomerDateTime(DateTime.parse('2026-12-02T10:00:00.000Z')),
        ),
        findsOneWidget,
      );
      expect(
        find.text(
          'Perkiraan selesai '
          '${formatCustomerDateTime(DateTime.parse('2026-12-02T10:30:00.000Z'))}',
        ),
        findsOneWidget,
      );
      expect(find.text('Buat Reservasi'), findsNothing);
      expect(tester.takeException(), isNull);
      client.close();
    },
  );

  testWidgets('dashboard shows an explicit empty state when data is empty', (
    WidgetTester tester,
  ) async {
    final client = MockClient((request) async {
      if (request.url.path == '/api/auth/me') {
        return _profileResponse();
      }
      return _emptyResponse(request);
    });
    final (authService, customerApiClient) = _services(client);

    await tester.pumpWidget(_app(authService, customerApiClient));
    await tester.pumpAndSettle();

    expect(find.text('Belum ada reservasi aktif'), findsOneWidget);
    expect(
      find.text('Reservasi belum tersedia karena belum ada barber yang aktif.'),
      findsOneWidget,
    );
    expect(find.widgetWithText(ElevatedButton, 'Buat Reservasi'), findsNothing);
    await tester.tap(find.text('Riwayat'));
    await tester.pumpAndSettle();
    expect(
      find.text('Riwayat reservasi Anda akan tampil di sini.'),
      findsOneWidget,
    );
    client.close();
  });

  testWidgets('active booking explains when queue details are not ready', (
    WidgetTester tester,
  ) async {
    final client = MockClient((request) async {
      if (request.url.path == '/api/queues/my') {
        return _success([]);
      }
      return _dashboardResponse(request);
    });
    final (authService, customerApiClient) = _services(client);

    await tester.pumpWidget(_app(authService, customerApiClient));
    await tester.pumpAndSettle();

    expect(
      find.text('Informasi antrean sedang disiapkan dan akan tampil di sini.'),
      findsOneWidget,
    );
    expect(tester.takeException(), isNull);
    client.close();
  });

  testWidgets(
    'available barber enables booking and opens the registered route',
    (WidgetTester tester) async {
      final requests = <http.Request>[];
      final client = MockClient((request) async {
        requests.add(request);
        return _dashboardWithoutActiveBookingResponse(request);
      });
      final (authService, customerApiClient) = _services(client);

      await tester.pumpWidget(_app(authService, customerApiClient));
      await tester.pumpAndSettle();

      final button = tester.widget<ElevatedButton>(
        find.widgetWithText(ElevatedButton, 'Buat Reservasi'),
      );
      expect(button.onPressed, isNotNull);
      await tester.tap(find.text('Buat Reservasi'));
      await tester.pumpAndSettle();

      expect(find.text('Pilih layanan'), findsOneWidget);
      expect(
        requests.any(
          (request) =>
              request.url.path == '/api/barbers' &&
              request.url.queryParameters['is_available'] == 'true',
        ),
        isTrue,
      );
      expect(
        requests.any((request) => request.url.path == '/api/auth/me'),
        isTrue,
      );
      expect(tester.takeException(), isNull);
      client.close();
    },
  );

  testWidgets('unavailable barber records do not enable booking', (
    WidgetTester tester,
  ) async {
    final client = MockClient((request) async {
      if (request.url.path == '/api/barbers') {
        return _success([_barberData(isAvailable: false)]);
      }
      return _emptyResponse(request);
    });
    final (authService, customerApiClient) = _services(client);

    await tester.pumpWidget(_app(authService, customerApiClient));
    await tester.pumpAndSettle();

    expect(
      find.text('Reservasi belum tersedia karena belum ada barber yang aktif.'),
      findsOneWidget,
    );
    expect(find.text('Buat Reservasi'), findsNothing);
    expect(find.text('Budi Barber'), findsNothing);
    client.close();
  });

  testWidgets(
    'dashboard fits a compact phone viewport and supports navigation',
    (WidgetTester tester) async {
      tester.view.physicalSize = const Size(320, 568);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final client = MockClient((request) async {
        if (request.url.path == '/api/auth/me') {
          return _profileResponse();
        }
        return _dashboardResponse(request);
      });
      final (authService, customerApiClient) = _services(client);

      await tester.pumpWidget(_app(authService, customerApiClient));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);

      await tester.tap(find.text('Riwayat'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Akun'));
      await tester.pumpAndSettle();
      expect(find.text('AKUN PELANGGAN'), findsOneWidget);
      expect(find.text('Email'), findsOneWidget);
      expect(find.text('Nomor telepon'), findsOneWidget);
      expect(tester.takeException(), isNull);
      client.close();
    },
  );

  testWidgets('empty history offers a shortcut when booking is available', (
    WidgetTester tester,
  ) async {
    final client = MockClient(_dashboardWithoutActiveBookingResponse);
    final (authService, customerApiClient) = _services(client);

    await tester.pumpWidget(_app(authService, customerApiClient));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Riwayat'));
    await tester.pumpAndSettle();

    expect(
      find.text('Riwayat reservasi Anda akan tampil di sini.'),
      findsOneWidget,
    );
    expect(
      find.widgetWithText(ElevatedButton, 'Buat Reservasi'),
      findsOneWidget,
    );
    await tester.tap(find.widgetWithText(ElevatedButton, 'Buat Reservasi'));
    await tester.pumpAndSettle();
    expect(find.text('Pilih layanan'), findsOneWidget);
    expect(tester.takeException(), isNull);
    client.close();
  });

  testWidgets('dashboard shows loading and retries an API error', (
    WidgetTester tester,
  ) async {
    final barberCompleter = Completer<http.Response>();
    var barberRequests = 0;
    final client = MockClient((request) async {
      if (request.url.path == '/api/barbers' && barberRequests++ == 0) {
        return barberCompleter.future;
      }
      return _emptyResponse(request);
    });
    final (authService, customerApiClient) = _services(client);

    await tester.pumpWidget(_app(authService, customerApiClient));
    await tester.pump();
    expect(find.byType(CircularProgressIndicator), findsOneWidget);

    barberCompleter.complete(
      http.Response(
        jsonEncode({'success': false, 'message': 'Barber API gagal'}),
        503,
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Barber API gagal'), findsOneWidget);
    expect(find.text('Coba lagi'), findsOneWidget);

    await tester.tap(find.widgetWithText(ElevatedButton, 'Coba lagi'));
    await tester.pumpAndSettle();
    expect(find.text('Belum ada barber yang tersedia.'), findsOneWidget);
    client.close();
  });

  testWidgets('notifications load and can be marked read', (
    WidgetTester tester,
  ) async {
    var markReadCalls = 0;
    final client = MockClient((request) async {
      if (request.url.path == '/api/auth/me') {
        return _profileResponse();
      }
      if (request.url.path == '/api/notifications' && request.method == 'GET') {
        return _success({
          'notifications': [
            {
              'id': 'notification-id',
              'title': 'Reservasi dikonfirmasi',
              'message': 'Reservasi Anda telah dikonfirmasi.',
              'notification_type': 'booking',
              'is_read': false,
              'created_at': '2026-12-01T10:00:00.000Z',
            },
          ],
          'pagination': {'limit': 50, 'offset': 0},
        });
      }
      if (request.url.path == '/api/notifications/notification-id/read' &&
          request.method == 'PATCH') {
        markReadCalls++;
        return _success({
          'id': 'notification-id',
          'title': 'Reservasi dikonfirmasi',
          'message': 'Reservasi Anda telah dikonfirmasi.',
          'notification_type': 'booking',
          'is_read': true,
          'created_at': '2026-12-01T10:00:00.000Z',
        });
      }
      return _emptyResponse(request);
    });
    final (authService, customerApiClient) = _services(client);

    await tester.pumpWidget(_app(authService, customerApiClient));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Notifikasi'));
    await tester.pumpAndSettle();

    expect(find.text('Reservasi dikonfirmasi'), findsOneWidget);
    await tester.tap(find.byTooltip('Tandai telah dibaca'));
    await tester.pumpAndSettle();

    expect(markReadCalls, 1);
    expect(find.byTooltip('Tandai telah dibaca'), findsNothing);
    client.close();
  });
}

(AuthService, CustomerApiClient) _services(http.Client client) {
  final tokenStorage = _MemoryTokenStorage('test-access-token');
  final authService = AuthService(
    apiClient: AuthApiClient(
      client: client,
      baseUri: Uri.parse('https://api.example.test/api/'),
    ),
    tokenStorage: tokenStorage,
  );
  final customerApiClient = CustomerApiClient(
    client: client,
    baseUri: Uri.parse('https://api.example.test/api/'),
    tokenStorage: tokenStorage,
  );
  return (authService, customerApiClient);
}

Widget _app(AuthService authService, CustomerApiClient customerApiClient) {
  return MaterialApp(
    theme: AppTheme.light,
    onGenerateRoute: (settings) => AppRouter.onGenerateRoute(
      settings,
      authService: authService,
      customerApiClient: customerApiClient,
    ),
    home: SessionScreen(
      authService: authService,
      customerApiClient: customerApiClient,
      user: const AuthenticatedUser(
        id: 'customer-id',
        fullName: 'Ayu Pratama',
        email: 'ayu@example.com',
        phoneNumber: '081234567890',
        role: 'customer',
      ),
    ),
  );
}

Future<http.Response> _dashboardResponse(http.Request request) async {
  switch (request.url.path) {
    case '/api/auth/me':
      return _profileResponse();
    case '/api/barbers':
      return _success([_barberData(isAvailable: true)]);
    case '/api/services':
      return _success([
        {
          'id': 'service-id',
          'service_name': 'Potong rambut',
          'description': 'Potong dan rapikan',
          'price': '35000.00',
          'duration_minutes': 30,
        },
      ]);
    case '/api/bookings':
      return _success([
        {
          'id': 'booking-id',
          'booking_code': 'CUK-001',
          'customer_id': 'customer-id',
          'customer_name': 'Ayu Pratama',
          'barber_id': 'barber-id',
          'barber_name': 'Budi Barber',
          'start_at': '2026-12-02T10:00:00.000Z',
          'end_at': '2026-12-02T10:30:00.000Z',
          'status': 'confirmed',
          'total_price': '35000.00',
          'created_at': '2026-12-01T10:00:00.000Z',
          'item_count': 1,
        },
      ]);
    case '/api/queues/my':
      return _success([
        {
          'id': 'queue-id',
          'booking_id': 'booking-id',
          'barber_id': 'barber-id',
          'queue_date': '2026-12-02',
          'queue_number': 7,
          'status': 'waiting',
          'estimated_start_at': '2026-12-02T10:00:00.000Z',
          'estimated_end_at': '2026-12-02T10:30:00.000Z',
          'checked_in_at': null,
          'started_at': null,
          'completed_at': null,
          'cancelled_at': null,
          'barber_name': 'Budi Barber',
          'booking_status': 'confirmed',
        },
      ]);
    default:
      throw StateError('Unexpected endpoint: ${request.url}');
  }
}

Future<http.Response> _dashboardWithoutActiveBookingResponse(
  http.Request request,
) async {
  switch (request.url.path) {
    case '/api/auth/me':
      return _profileResponse();
    case '/api/barbers':
      return _success([_barberData(isAvailable: true)]);
    case '/api/services':
      return _success([
        {
          'id': 'service-id',
          'service_name': 'Potong rambut',
          'description': 'Potong dan rapikan',
          'price': '35000.00',
          'duration_minutes': 30,
        },
      ]);
    case '/api/bookings':
    case '/api/queues/my':
      return _success([]);
    default:
      throw StateError('Unexpected endpoint: ${request.url}');
  }
}

Map<String, Object?> _barberData({required bool isAvailable}) => {
  'id': 'barber-id',
  'full_name': 'Budi Barber',
  'profile_photo_url': null,
  'bio': null,
  'experience_years': 5,
  'is_available': isAvailable,
  'average_rating': '4.75',
  'review_count': 4,
  'portfolio_count': 2,
};

Future<http.Response> _emptyResponse(http.Request request) async {
  switch (request.url.path) {
    case '/api/barbers':
    case '/api/services':
    case '/api/bookings':
    case '/api/queues/my':
      return _success([]);
    default:
      throw StateError('Unexpected endpoint: ${request.url}');
  }
}

http.Response _profileResponse() {
  return _success({
    'id': 'customer-id',
    'full_name': 'Ayu Pratama',
    'email': 'ayu@example.com',
    'phone_number': '081234567890',
    'role': 'customer',
    'profile_photo_url': null,
    'created_at': '2026-12-01T10:00:00.000Z',
  });
}

http.Response _success(Object data) {
  return http.Response(
    jsonEncode({'success': true, 'message': 'OK', 'data': data}),
    200,
  );
}

class _MemoryTokenStorage implements AuthTokenStorage {
  _MemoryTokenStorage(this.token);

  final String? token;

  @override
  Future<String?> readToken() async => token;

  @override
  Future<void> writeToken(String token) async {}

  @override
  Future<void> clearToken() async {}
}
