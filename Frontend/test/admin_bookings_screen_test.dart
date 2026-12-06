import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

import 'package:cukurin/models/auth_session.dart';
import 'package:cukurin/screens/admin/admin_dashboard_screen.dart';
import 'package:cukurin/screens/admin/admin_bookings_screen.dart';
import 'package:cukurin/core/routing/app_route_observer.dart';
import 'package:cukurin/services/auth_api_client.dart';
import 'package:cukurin/services/auth_service.dart';
import 'package:cukurin/services/auth_token_storage.dart';
import 'package:cukurin/services/customer_api_client.dart';

void main() {
  testWidgets(
    'new reservations sync without refresh and polling stops on dispose',
    (tester) async {
      var includeNewBooking = false;
      var bookingRequests = 0;
      final client = MockClient((request) async {
        if (request.url.path == '/api/bookings') {
          bookingRequests++;
          return _success(
            includeNewBooking
                ? [
                    {
                      ..._bookingJson(),
                      'id': 'new-booking-id',
                      'booking_code': 'CK-ADMIN-NEW',
                    },
                  ]
                : <Map<String, dynamic>>[],
          );
        }
        throw StateError(
          'Unexpected request: ${request.method} ${request.url}',
        );
      });

      await tester.pumpWidget(_app(client));
      await tester.pumpAndSettle();
      expect(bookingRequests, 1);
      expect(find.text('CK-ADMIN-NEW'), findsNothing);

      includeNewBooking = true;
      await tester.pump(const Duration(seconds: 3));
      await tester.pumpAndSettle();

      expect(bookingRequests, 2);
      expect(find.text('CK-ADMIN-NEW'), findsOneWidget);

      await tester.pumpWidget(const MaterialApp(home: SizedBox.shrink()));
      await tester.pump(const Duration(seconds: 6));
      await tester.pumpAndSettle();
      expect(bookingRequests, 2);
      expect(tester.takeException(), isNull);
      client.close();
    },
  );

  testWidgets('dashboard pending reminder follows booking changes', (
    tester,
  ) async {
    var pending = false;
    var bookingRequests = 0;
    final client = MockClient((request) async {
      if (request.url.path == '/api/bookings') {
        bookingRequests++;
        return _success(pending ? [_bookingJson()] : <Map<String, dynamic>>[]);
      }
      if (request.url.path == '/api/barbers/admin') {
        return _success(<Map<String, dynamic>>[]);
      }
      throw StateError('Unexpected request: ${request.method} ${request.url}');
    });
    final tokenStorage = _MemoryTokenStorage();
    final baseUri = Uri.parse('https://api.example.test/api/');
    final authService = AuthService(
      apiClient: AuthApiClient(client: client, baseUri: baseUri),
      tokenStorage: tokenStorage,
    );
    final apiClient = CustomerApiClient(
      client: client,
      baseUri: baseUri,
      tokenStorage: tokenStorage,
    );

    await tester.pumpWidget(
      MaterialApp(
        navigatorObservers: [appRouteObserver],
        home: AdminDashboardScreen(
          authService: authService,
          customerApiClient: apiClient,
          user: const AuthenticatedUser(
            id: 'admin-id',
            fullName: 'Admin CukurIn',
            email: 'admin@example.com',
            phoneNumber: '081234567890',
            role: 'admin',
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(
      find.text('Tidak ada reservasi yang perlu diverifikasi'),
      findsOneWidget,
    );
    expect(bookingRequests, 1);

    pending = true;
    await tester.pump(const Duration(seconds: 3));
    await tester.pumpAndSettle();
    expect(find.text('1 reservasi menunggu konfirmasi'), findsOneWidget);
    expect(bookingRequests, 2);

    pending = false;
    await tester.pump(const Duration(seconds: 3));
    await tester.pumpAndSettle();
    expect(
      find.text('Tidak ada reservasi yang perlu diverifikasi'),
      findsOneWidget,
    );
    expect(bookingRequests, 3);

    await tester.pumpWidget(const MaterialApp(home: SizedBox.shrink()));
    await tester.pump(const Duration(seconds: 6));
    await tester.pumpAndSettle();
    expect(bookingRequests, 3);
    expect(tester.takeException(), isNull);
    client.close();
  });

  testWidgets('dashboard pending reminder opens pending reservations', (
    tester,
  ) async {
    final client = MockClient((request) async {
      if (request.url.path == '/api/bookings') {
        return _success([
          _bookingJson(),
          {
            ..._bookingJson(status: 'confirmed'),
            'id': 'confirmed-booking-id',
            'booking_code': 'CK-ADMIN-02',
          },
        ]);
      }
      if (request.url.path == '/api/barbers/admin') {
        return _success(<Map<String, dynamic>>[]);
      }
      throw StateError('Unexpected request: ${request.method} ${request.url}');
    });
    final tokenStorage = _MemoryTokenStorage();
    final baseUri = Uri.parse('https://api.example.test/api/');
    final authService = AuthService(
      apiClient: AuthApiClient(client: client, baseUri: baseUri),
      tokenStorage: tokenStorage,
    );
    final apiClient = CustomerApiClient(
      client: client,
      baseUri: baseUri,
      tokenStorage: tokenStorage,
    );

    await tester.pumpWidget(
      MaterialApp(
        home: AdminDashboardScreen(
          authService: authService,
          customerApiClient: apiClient,
          user: const AuthenticatedUser(
            id: 'admin-id',
            fullName: 'Admin CukurIn',
            email: 'admin@example.com',
            phoneNumber: '081234567890',
            role: 'admin',
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('1 reservasi menunggu konfirmasi'), findsOneWidget);
    await tester.drag(find.byType(ListView).first, const Offset(0, -420));
    await tester.pumpAndSettle();
    await tester.tap(find.text('1 reservasi menunggu konfirmasi'));
    await tester.pumpAndSettle();

    expect(find.byType(AdminBookingsScreen), findsOneWidget);
    expect(find.text('CK-ADMIN-01'), findsOneWidget);
    expect(find.text('CK-ADMIN-02'), findsNothing);
    expect(tester.takeException(), isNull);
    client.close();
  });

  testWidgets('admin bookings can open with the pending filter selected', (
    tester,
  ) async {
    final client = MockClient((request) async {
      if (request.url.path == '/api/bookings') {
        return _success([
          _bookingJson(),
          {
            ..._bookingJson(status: 'confirmed'),
            'id': 'confirmed-booking-id',
            'booking_code': 'CK-ADMIN-02',
          },
        ]);
      }
      throw StateError('Unexpected request: ${request.method} ${request.url}');
    });
    final apiClient = CustomerApiClient(
      client: client,
      baseUri: Uri.parse('https://api.example.test/api/'),
      tokenStorage: _MemoryTokenStorage(),
    );

    await tester.pumpWidget(
      MaterialApp(
        home: AdminBookingsScreen(
          apiClient: apiClient,
          initialFilter: 'pending',
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('CK-ADMIN-01'), findsOneWidget);
    expect(find.text('CK-ADMIN-02'), findsNothing);
    expect(tester.takeException(), isNull);
    client.close();
  });

  testWidgets(
    'admin can view reservation and its customer, services and schedule',
    (tester) async {
      final client = MockClient((request) async {
        if (request.url.path == '/api/bookings') {
          return _success([_bookingJson()]);
        }
        if (request.url.path == '/api/bookings/booking-id') {
          return _success(_bookingDetailsJson());
        }
        throw StateError(
          'Unexpected request: ${request.method} ${request.url}',
        );
      });

      await tester.pumpWidget(_app(client));
      await tester.pumpAndSettle();

      expect(find.text('Ayu Pratama'), findsOneWidget);
      expect(find.text('Barber: Budi Barber'), findsOneWidget);
      expect(find.text('Menunggu'), findsNWidgets(2));
      expect(
        find.text(_formatDateTime(DateTime.parse('2026-12-04T03:00:00.000Z'))),
        findsOneWidget,
      );

      await tester.ensureVisible(find.text('Detail'));
      await tester.tap(find.text('Detail'));
      await tester.pumpAndSettle();

      expect(find.text('Pelanggan'), findsOneWidget);
      expect(find.text('Barber'), findsOneWidget);
      expect(find.text('Budi Barber'), findsOneWidget);
      expect(find.text('Jadwal'), findsOneWidget);
      final startAt = DateTime.parse('2026-12-04T03:00:00.000Z').toLocal();
      final endAt = DateTime.parse('2026-12-04T03:30:00.000Z').toLocal();
      await tester.ensureVisible(find.textContaining('Potong Rambut'));
      expect(
        find.text(
          '${_formatDate(startAt)} • ${_formatTime(startAt)}–${_formatTime(endAt)}',
        ),
        findsOneWidget,
      );
      expect(find.textContaining('Potong Rambut'), findsOneWidget);
      expect(find.text('Status'), findsOneWidget);
      expect(find.text('Menunggu'), findsNWidgets(3));
      expect(tester.takeException(), isNull);
      client.close();
    },
  );

  testWidgets('admin confirms and cancels using the existing status endpoint', (
    tester,
  ) async {
    final statusRequests = <http.Request>[];
    var status = 'pending';
    final client = MockClient((request) async {
      if (request.url.path == '/api/bookings' && request.method == 'GET') {
        return _success([_bookingJson(status: status)]);
      }
      if (request.url.path == '/api/bookings/booking-id/status' &&
          request.method == 'PATCH') {
        statusRequests.add(request);
        status =
            (jsonDecode(request.body) as Map<String, dynamic>)['status']
                as String;
        return _success({'id': 'booking-id', 'status': status});
      }
      throw StateError('Unexpected request: ${request.method} ${request.url}');
    });

    await tester.pumpWidget(_app(client));
    await tester.pumpAndSettle();

    await tester.ensureVisible(find.text('Konfirmasi'));
    await tester.tap(find.text('Konfirmasi'));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(FilledButton, 'Konfirmasi').last);
    await tester.pumpAndSettle();

    expect(status, 'confirmed');
    expect(find.text('Dikonfirmasi'), findsNWidgets(2));

    await tester.ensureVisible(find.text('Batalkan'));
    await tester.tap(find.text('Batalkan'));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(FilledButton, 'Batalkan').last);
    await tester.pumpAndSettle();

    expect(status, 'cancelled');
    expect(statusRequests, hasLength(2));
    expect(
      statusRequests.map((request) => request.url.path),
      everyElement('/api/bookings/booking-id/status'),
    );
    expect(
      statusRequests.map(
        (request) =>
            (jsonDecode(request.body) as Map<String, dynamic>)['status'],
      ),
      ['confirmed', 'cancelled'],
    );
    expect(tester.takeException(), isNull);
    client.close();
  });

  testWidgets('admin confirms and creates a walk-in queue using backend data', (
    tester,
  ) async {
    final requests = <http.Request>[];
    var walkInCreated = false;
    final client = MockClient((request) async {
      requests.add(request);
      if (request.url.path == '/api/bookings') {
        return _success(
          walkInCreated
              ? [
                  {
                    ..._bookingJson(),
                    'source': 'walk_in',
                    'customer_id': null,
                    'customer_name': 'Pelanggan Walk-in',
                    'status': 'confirmed',
                    'checked_in_at': '2026-12-04T03:00:00.000Z',
                    'queue_number': 1,
                    'estimated_start_at': '2026-12-04T03:30:00.000Z',
                  },
                ]
              : <Map<String, dynamic>>[],
        );
      }
      if (request.url.path == '/api/services') {
        return _success([
          {
            'id': 'service-id',
            'service_name': 'Potong Rambut',
            'description': null,
            'price': '35000.00',
            'duration_minutes': 30,
          },
        ]);
      }
      if (request.url.path == '/api/queues/walk-in' &&
          request.method == 'POST') {
        walkInCreated = true;
        final payload = jsonDecode(request.body) as Map<String, dynamic>;
        expect(payload['customer_name'], 'Pelanggan Walk-in');
        expect(payload['service_id'], 'service-id');
        expect(payload.containsKey('barber_id'), isFalse);
        return _success({
          'queue_number': 1,
          'customer_name': 'Pelanggan Walk-in',
          'barber_name': 'Budi Barber',
          'service_name': 'Potong Rambut',
          'total_price': '35000.00',
          'duration_minutes': 30,
          'estimated_start_at': '2026-12-04T03:30:00.000Z',
          'wait_minutes': 30,
        }, statusCode: 201);
      }
      throw StateError('Unexpected request: ${request.method} ${request.url}');
    });

    await tester.pumpWidget(_app(client));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Tambah Antrean Walk-in'));
    await tester.pumpAndSettle();

    await tester.enterText(
      find.byType(TextFormField).first,
      'Pelanggan Walk-in',
    );
    await tester.tap(find.text('Lanjut konfirmasi'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Tambah antrean').last);
    await tester.pumpAndSettle();
    await tester.pump(const Duration(seconds: 1));

    expect(walkInCreated, isTrue);
    expect(find.text('Pelanggan Walk-in'), findsOneWidget);
    expect(find.text('Walk-in'), findsOneWidget);
    expect(find.textContaining('Antrean #1'), findsOneWidget);
    expect(find.text('Mulai layanan'), findsOneWidget);
    expect(
      requests.where((request) => request.url.path == '/api/queues/walk-in'),
      hasLength(1),
    );
    expect(tester.takeException(), isNull);
    client.close();
  });
}

Widget _app(http.Client client) {
  final apiClient = CustomerApiClient(
    client: client,
    baseUri: Uri.parse('https://api.example.test/api/'),
    tokenStorage: _MemoryTokenStorage(),
  );
  return MaterialApp(
    navigatorObservers: [appRouteObserver],
    home: AdminBookingsScreen(apiClient: apiClient),
  );
}

Map<String, dynamic> _bookingJson({String status = 'pending'}) => {
  'id': 'booking-id',
  'booking_code': 'CK-ADMIN-01',
  'customer_id': 'customer-id',
  'customer_name': 'Ayu Pratama',
  'barber_id': 'barber-id',
  'barber_name': 'Budi Barber',
  'start_at': '2026-12-04T03:00:00.000Z',
  'end_at': '2026-12-04T03:30:00.000Z',
  'status': status,
  'total_price': '35000.00',
  'created_at': '2026-12-03T10:00:00.000Z',
  'item_count': 1,
};

Map<String, dynamic> _bookingDetailsJson() => {
  ..._bookingJson(),
  'voucher_id': null,
  'voucher_code': null,
  'discount_amount': '0',
  'notes': 'Mohon rapikan bagian samping',
  'updated_at': '2026-12-03T10:00:00.000Z',
  'items': [
    {
      'id': 'booking-item-id',
      'service_id': 'service-id',
      'service_name': 'Potong Rambut',
      'quantity': 1,
      'unit_price': '35000',
      'duration_minutes': 30,
      'subtotal': '35000',
    },
  ],
};

http.Response _success(Object data, {int statusCode = 200}) => http.Response(
  jsonEncode({'success': true, 'message': 'OK', 'data': data}),
  statusCode,
);

String _formatDateTime(DateTime value) {
  final local = value.toLocal();
  return '${_formatDate(local)} • ${_formatTime(local)}';
}

String _formatDate(DateTime value) =>
    '${value.day.toString().padLeft(2, '0')}/${value.month.toString().padLeft(2, '0')}/${value.year}';

String _formatTime(DateTime value) =>
    '${value.hour.toString().padLeft(2, '0')}:${value.minute.toString().padLeft(2, '0')}';

class _MemoryTokenStorage implements AuthTokenStorage {
  @override
  Future<String?> readToken() async => 'test-access-token';

  @override
  Future<void> writeToken(String token) async {}

  @override
  Future<void> clearToken() async {}
}
