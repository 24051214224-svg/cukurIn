import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

import 'package:cukurin/services/auth_exception.dart';
import 'package:cukurin/services/auth_token_storage.dart';
import 'package:cukurin/services/customer_api_client.dart';
import 'package:cukurin/models/booking_request.dart';

void main() {
  const baseUri = 'https://api.example.test/api/';

  test('filters available barbers by a calendar date', () async {
    final requests = <http.Request>[];
    final client = MockClient((request) async {
      requests.add(request);
      return _success([]);
    });

    await _client(client).getAvailableBarbers(date: DateTime(2026, 12, 3));

    expect(requests.single.method, 'GET');
    expect(requests.single.url.path, '/api/barbers');
    expect(requests.single.url.queryParameters, {
      'is_available': 'true',
      'date': '2026-12-03',
    });
    client.close();
  });

  test('loads customer-safe current barber statuses', () async {
    final requests = <http.Request>[];
    final client = MockClient((request) async {
      requests.add(request);
      return _success([
        {
          'id': 'barber-id',
          'full_name': 'Budi Barber',
          'profile_photo_url': null,
          'status': 'serving',
          'today_schedule': [
            {'start_time': '12:00:00', 'end_time': '22:00:00'},
          ],
          'estimated_service_end_at': '2026-12-04T11:00:00.000Z',
          'estimate_is_approximate': true,
          'as_of': '2026-12-04T10:30:00.000Z',
        },
      ]);
    });

    final statuses = await _client(client).getBarberStatuses();

    expect(requests.single.method, 'GET');
    expect(requests.single.url.path, '/api/barbers/status');
    expect(
      requests.single.headers['authorization'],
      'Bearer test-access-token',
    );
    expect(statuses.single.status.apiValue, 'serving');
    expect(statuses.single.todaySchedule.single.startTime, '12:00:00');
    expect(
      statuses.single.estimatedServiceEndAt,
      DateTime.parse('2026-12-04T11:00:00.000Z'),
    );
    expect(statuses.single.estimateIsApproximate, isTrue);
    client.close();
  });

  test(
    'filters by selected services and manages barber service relations',
    () async {
      final requests = <http.Request>[];
      final client = MockClient((request) async {
        requests.add(request);
        if (request.url.path == '/api/barbers') {
          return _success([]);
        }
        if (request.method == 'GET') {
          return _success([
            {
              'id': 'service-id',
              'service_name': 'Potong rambut',
              'description': 'Potong dan rapikan',
              'price': '35000.00',
              'duration_minutes': 30,
              'is_active': true,
            },
          ]);
        }
        return _success({'barber_id': 'barber-id', 'service_id': 'service-id'});
      });

      final api = _client(client);
      await api.getAvailableBarbers(
        date: DateTime(2026, 12, 3),
        serviceIds: const ['service-id', 'beard-service-id'],
      );
      final services = await api.getBarberServices('barber-id');
      await api.assignServiceToBarber('barber-id', 'service-id');
      await api.removeServiceFromBarber('barber-id', 'service-id');

      expect(requests[0].url.queryParameters, {
        'is_available': 'true',
        'date': '2026-12-03',
        'service_ids': 'service-id,beard-service-id',
      });
      expect(services.single.name, 'Potong rambut');
      expect(services.single.isActive, isTrue);
      expect(requests[1].url.path, '/api/barbers/barber-id/services');
      expect(requests[1].headers['authorization'], 'Bearer test-access-token');
      expect(jsonDecode(requests[2].body), {'service_id': 'service-id'});
      expect(requests[3].method, 'DELETE');
      expect(
        requests[3].url.path,
        '/api/barbers/barber-id/services/service-id',
      );
      client.close();
    },
  );

  test('loads a barber weekly schedule from the existing endpoint', () async {
    final requests = <http.Request>[];
    final client = MockClient((request) async {
      requests.add(request);
      return _success({
        'barber_id': 'barber-id',
        'barber_is_available': true,
        'schedules': [
          {
            'id': 'schedule-id',
            'day_of_week': 1,
            'start_time': '09:00:00',
            'end_time': '17:00:00',
            'is_available': true,
          },
        ],
      });
    });

    final schedule = await _client(client).getBarberSchedules('barber-id');

    expect(schedule.barberId, 'barber-id');
    expect(schedule.barberIsAvailable, isTrue);
    expect(schedule.schedules.single.dayOfWeek, 1);
    expect(schedule.schedules.single.startTime, '09:00:00');
    expect(requests.single.method, 'GET');
    expect(requests.single.url.path, '/api/barbers/barber-id/schedules');
    expect(
      requests.single.headers['authorization'],
      'Bearer test-access-token',
    );
    client.close();
  });

  test(
    'creates a booking with the backend request contract and parses detail',
    () async {
      final requests = <http.Request>[];
      final client = MockClient((request) async {
        requests.add(request);
        return _success({
          'id': 'booking-id',
          'booking_code': 'CK-TEST',
          'customer_id': 'customer-id',
          'customer_name': 'Ayu Pratama',
          'barber_id': 'barber-id',
          'barber_name': 'Budi Barber',
          'start_at': '2026-12-03T03:00:00.000Z',
          'end_at': '2026-12-03T03:30:00.000Z',
          'status': 'pending',
          'total_price': '35000.00',
          'voucher_id': null,
          'voucher_code': null,
          'discount_amount': '0.00',
          'notes': null,
          'created_at': '2026-12-02T10:00:00.000Z',
          'updated_at': '2026-12-02T10:00:00.000Z',
          'items': [
            {
              'id': 'booking-item-id',
              'service_id': 'service-id',
              'service_name': 'Potong rambut',
              'quantity': 1,
              'unit_price': '35000.00',
              'duration_minutes': 30,
              'subtotal': '35000.00',
            },
          ],
        });
      });

      final booking = await _client(client).createBooking(
        CreateBookingRequest(
          barberId: 'barber-id',
          startAt: DateTime.parse('2026-12-03T10:00:00+07:00'),
          items: const [BookingItemRequest(serviceId: 'service-id')],
        ),
      );

      expect(requests.single.method, 'POST');
      expect(requests.single.url.path, '/api/bookings');
      expect(
        requests.single.headers['authorization'],
        'Bearer test-access-token',
      );
      expect(jsonDecode(requests.single.body), {
        'barber_id': 'barber-id',
        'start_at': '2026-12-03T03:00:00.000Z',
        'items': [
          {'service_id': 'service-id', 'quantity': 1},
        ],
      });
      expect(booking.bookingCode, 'CK-TEST');
      expect(booking.status, 'pending');
      expect(booking.items.single.durationMinutes, 30);
      client.close();
    },
  );

  test(
    'admin can load bookings and update booking status through API',
    () async {
      final requests = <http.Request>[];
      final client = MockClient((request) async {
        requests.add(request);
        if (request.method == 'GET') {
          return _success([
            {
              'id': 'booking-id',
              'booking_code': 'CK-ADMIN-01',
              'customer_id': 'customer-id',
              'customer_name': 'Ayu Pratama',
              'barber_id': 'barber-id',
              'barber_name': 'Budi Barber',
              'start_at': '2026-12-04T03:00:00.000Z',
              'end_at': '2026-12-04T03:30:00.000Z',
              'status': 'pending',
              'total_price': '35000.00',
              'created_at': '2026-12-03T10:00:00.000Z',
              'item_count': 1,
            },
          ]);
        }
        return _success({'id': 'booking-id', 'status': 'confirmed'});
      });

      final api = _client(client);
      final bookings = await api.getBookings();
      await api.updateBookingStatus('booking-id', 'confirmed');

      expect(bookings.single.customerName, 'Ayu Pratama');
      expect(requests[0].method, 'GET');
      expect(requests[0].url.path, '/api/bookings');
      expect(requests[1].method, 'PATCH');
      expect(requests[1].url.path, '/api/bookings/booking-id/status');
      expect(requests[1].headers['authorization'], 'Bearer test-access-token');
      expect(jsonDecode(requests[1].body), {'status': 'confirmed'});
      client.close();
    },
  );

  test('uses the customer endpoint contracts and parses their data', () async {
    final requests = <http.Request>[];
    final client = MockClient((request) async {
      requests.add(request);
      switch (request.url.path) {
        case '/api/auth/me':
          return _success({
            'id': 'customer-id',
            'full_name': 'Ayu Pratama',
            'email': 'ayu@example.com',
            'phone_number': '081234567890',
            'role': 'customer',
            'profile_photo_url': null,
            'created_at': '2026-12-01T10:00:00.000Z',
          });
        case '/api/barbers':
          return _success([
            {
              'id': 'barber-id',
              'full_name': 'Budi Barber',
              'profile_photo_url': null,
              'bio': null,
              'experience_years': 5,
              'is_available': true,
              'average_rating': '4.75',
              'review_count': 4,
              'portfolio_count': 2,
            },
          ]);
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
        case '/api/notifications':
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
        case '/api/notifications/notification-id/read':
          return _success({
            'id': 'notification-id',
            'title': 'Reservasi dikonfirmasi',
            'message': 'Reservasi Anda telah dikonfirmasi.',
            'notification_type': 'booking',
            'is_read': true,
            'created_at': '2026-12-01T10:00:00.000Z',
          });
        default:
          throw StateError('Unexpected endpoint: ${request.url}');
      }
    });
    final api = _client(client);

    final profile = await api.getCurrentUser();
    final barbers = await api.getAvailableBarbers();
    final services = await api.getServices();
    final bookings = await api.getBookings();
    final queues = await api.getMyQueues();
    final notifications = await api.getNotifications();
    final updatedNotification = await api.markNotificationAsRead(
      'notification-id',
    );

    expect(profile.fullName, 'Ayu Pratama');
    expect(barbers.single.averageRating, 4.75);
    expect(services.single.price, 35000);
    expect(bookings.single.totalPrice, 35000);
    expect(bookings.single.itemCount, 1);
    expect(queues.single.queueNumber, 7);
    expect(queues.single.estimatedStartAt, isNotNull);
    expect(notifications.single.isRead, isFalse);
    expect(updatedNotification.isRead, isTrue);
    expect(requests.map((request) => request.method), [
      'GET',
      'GET',
      'GET',
      'GET',
      'GET',
      'GET',
      'PATCH',
    ]);
    expect(
      requests.map((request) => request.headers['authorization']).toSet(),
      {'Bearer test-access-token'},
    );
    expect(requests[1].url.queryParameters, {'is_available': 'true'});
    expect(requests[5].url.queryParameters, {'limit': '50', 'offset': '0'});
    client.close();
  });

  test('rejects a missing token without sending a request', () async {
    var requestCount = 0;
    final client = MockClient((_) async {
      requestCount++;
      return _success([]);
    });
    final api = CustomerApiClient(
      client: client,
      baseUri: Uri.parse(baseUri),
      tokenStorage: _MemoryTokenStorage(),
    );

    await expectLater(
      api.getServices(),
      throwsA(isA<InvalidAuthSessionException>()),
    );
    expect(requestCount, 0);
    client.close();
  });

  test(
    'reports invalid sessions, malformed bodies, and network failures',
    () async {
      final unauthorizedClient = MockClient(
        (_) async => http.Response('not-json', 401),
      );
      await expectLater(
        _client(unauthorizedClient).getServices(),
        throwsA(isA<InvalidAuthSessionException>()),
      );
      unauthorizedClient.close();

      final malformedClient = MockClient((_) async => http.Response('[]', 200));
      await expectLater(
        _client(malformedClient).getServices(),
        throwsA(
          isA<AuthException>().having(
            (error) => error.message,
            'message',
            'Respons server tidak valid. Coba lagi nanti.',
          ),
        ),
      );
      malformedClient.close();

      final networkClient = MockClient(
        (_) async => throw http.ClientException('connection refused'),
      );
      await expectLater(
        _client(networkClient).getServices(),
        throwsA(
          isA<AuthException>().having(
            (error) => error.message,
            'message',
            'Tidak dapat terhubung ke server. Periksa koneksi internet Anda.',
          ),
        ),
      );
      networkClient.close();
    },
  );

  test(
    'surfaces backend errors for forbidden, missing, and server failures',
    () async {
      for (final statusCode in [403, 404, 500]) {
        final client = MockClient(
          (_) async => http.Response(
            jsonEncode({'success': false, 'message': 'API error $statusCode'}),
            statusCode,
          ),
        );

        await expectLater(
          _client(client).getServices(),
          throwsA(
            isA<AuthException>().having(
              (error) => error.message,
              'message',
              'API error $statusCode',
            ),
          ),
        );
        client.close();
      }
    },
  );
}

CustomerApiClient _client(http.Client client) {
  return CustomerApiClient(
    client: client,
    baseUri: Uri.parse('https://api.example.test/api/'),
    tokenStorage: _MemoryTokenStorage('test-access-token'),
  );
}

http.Response _success(Object data) {
  return http.Response(
    jsonEncode({'success': true, 'message': 'OK', 'data': data}),
    200,
  );
}

class _MemoryTokenStorage implements AuthTokenStorage {
  _MemoryTokenStorage([this.token]);

  final String? token;

  @override
  Future<String?> readToken() async => token;

  @override
  Future<void> writeToken(String token) async {}

  @override
  Future<void> clearToken() async {}
}
