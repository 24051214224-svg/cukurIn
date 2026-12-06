import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

import 'package:cukurin/core/theme/app_theme.dart';
import 'package:cukurin/core/formatters/customer_formatters.dart';
import 'package:cukurin/core/routing/app_route_observer.dart';
import 'package:cukurin/core/routing/app_router.dart';
import 'package:cukurin/models/auth_session.dart';
import 'package:cukurin/screens/session/session_screen.dart';
import 'package:cukurin/services/auth_api_client.dart';
import 'package:cukurin/services/auth_service.dart';
import 'package:cukurin/services/auth_token_storage.dart';
import 'package:cukurin/services/customer_api_client.dart';

void main() {
  testWidgets(
    'customer booking status refreshes on return and stops while inactive',
    (WidgetTester tester) async {
      var serverStatus = 'pending';
      var bookingRequests = 0;
      final client = MockClient((request) async {
        if (request.url.path == '/api/bookings') {
          bookingRequests++;
          return _success([
            {
              'id': 'booking-id',
              'booking_code': 'CUK-001',
              'customer_id': 'customer-id',
              'customer_name': 'Ayu Pratama',
              'barber_id': 'barber-id',
              'barber_name': 'Budi Barber',
              'start_at': '2026-12-08T10:00:00.000Z',
              'end_at': '2026-12-08T10:30:00.000Z',
              'status': serverStatus,
              'total_price': '35000.00',
              'created_at': '2026-12-01T10:00:00.000Z',
              'item_count': 1,
            },
          ]);
        }
        return _dashboardWithoutActiveBookingResponse(request);
      });
      final (authService, customerApiClient) = _services(client);

      await tester.pumpWidget(_app(authService, customerApiClient));
      await tester.pumpAndSettle();
      expect(find.text('Menunggu konfirmasi'), findsOneWidget);
      expect(bookingRequests, 1);

      serverStatus = 'confirmed';
      await tester.pump(const Duration(seconds: 3));
      await tester.pumpAndSettle();
      expect(bookingRequests, 2);
      expect(find.text('Dikonfirmasi'), findsOneWidget);

      final navigator = tester.state<NavigatorState>(
        find.byType(Navigator).first,
      );
      navigator.push(
        MaterialPageRoute<void>(
          builder: (_) => const Scaffold(body: Text('Halaman sementara')),
        ),
      );
      await tester.pumpAndSettle();
      serverStatus = 'in_progress';
      await tester.pump(const Duration(seconds: 4));
      await tester.pumpAndSettle();
      expect(bookingRequests, 2);

      navigator.pop();
      await tester.pumpAndSettle();
      expect(bookingRequests, 3);
      expect(find.text('Sedang berlangsung'), findsOneWidget);

      await tester.pumpWidget(const MaterialApp(home: SizedBox.shrink()));
      await tester.pump(const Duration(seconds: 6));
      await tester.pumpAndSettle();
      expect(bookingRequests, 3);
      expect(tester.takeException(), isNull);
      client.close();
    },
  );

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
      await tester.drag(find.byType(ListView).first, const Offset(0, -500));
      await tester.pumpAndSettle();
      expect(find.text('Potong rambut'), findsOneWidget);
      expect(find.text('Budi Barber'), findsNWidgets(2));
      expect(find.text('Buat Reservasi'), findsNothing);
      expect(tester.takeException(), isNull);
      client.close();
    },
  );

  testWidgets('dashboard opens live booking details and loyalty history', (
    WidgetTester tester,
  ) async {
    final requests = <http.Request>[];
    final client = MockClient((request) async {
      requests.add(request);
      if (request.url.path == '/api/bookings/booking-id') {
        return _success({
          'id': 'booking-id',
          'booking_code': 'CUK-001',
          'customer_id': 'customer-id',
          'customer_name': 'Ayu Pratama',
          'barber_id': 'barber-id',
          'barber_name': 'Budi Barber',
          'start_at': '2026-12-02T10:00:00.000Z',
          'end_at': '2026-12-02T10:30:00.000Z',
          'status': 'confirmed',
          'source': 'online',
          'total_price': '35000.00',
          'voucher_id': null,
          'voucher_code': null,
          'discount_amount': '0.00',
          'notes': 'Potongan rapi',
          'created_at': '2026-12-01T10:00:00.000Z',
          'updated_at': '2026-12-01T10:00:00.000Z',
          'items': [
            {
              'id': 'item-id',
              'service_id': 'service-id',
              'service_name': 'Potong rambut',
              'quantity': 1,
              'unit_price': '35000.00',
              'duration_minutes': 30,
              'subtotal': '35000.00',
            },
          ],
        });
      }
      if (request.url.path == '/api/notifications') {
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
      return _dashboardResponse(request);
    });
    final (authService, customerApiClient) = _services(client);

    await tester.pumpWidget(_app(authService, customerApiClient));
    await tester.pumpAndSettle();

    await tester.scrollUntilVisible(
      find.text('Lihat detail reservasi'),
      300,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.tap(find.text('Lihat detail reservasi'));
    await tester.pumpAndSettle();
    expect(find.text('Detail reservasi'), findsOneWidget);
    expect(find.text('Ayu Pratama'), findsOneWidget);
    expect(find.text('Budi Barber'), findsWidgets);
    expect(find.text('Potong rambut · 30 menit'), findsOneWidget);
    expect(find.text('Potongan rapi'), findsOneWidget);
    expect(tester.takeException(), isNull);

    Navigator.of(tester.element(find.text('Detail reservasi'))).pop();
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(
      find.text('1 belum dibaca dari 1 terbaru'),
      400,
      scrollable: find.byType(Scrollable).first,
    );
    expect(find.text('1 belum dibaca dari 1 terbaru'), findsOneWidget);
    await tester.scrollUntilVisible(
      find.text('240 poin'),
      400,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.tap(find.text('240 poin'));
    await tester.pumpAndSettle();
    expect(find.text('Riwayat poin'), findsOneWidget);
    expect(
      requests.any((request) => request.url.path == '/api/loyalty/history'),
      isTrue,
    );
    expect(tester.takeException(), isNull);
    client.close();
  });

  testWidgets('dashboard carousel and hairstyle inspiration use API data', (
    WidgetTester tester,
  ) async {
    tester.view.physicalSize = const Size(320, 700);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final client = MockClient((request) async {
      if (request.url.path == '/api/services') {
        return _success([
          {
            'id': 'service-id',
            'service_name': 'Potong rambut',
            'description': 'Potong dan rapikan rambut.',
            'price': '35000.00',
            'duration_minutes': 30,
          },
          {
            'id': 'color-service-id',
            'service_name': 'Hair Coloring',
            'description': 'Warna rambut sesuai pilihan Anda.',
            'price': '120000.00',
            'duration_minutes': 90,
          },
        ]);
      }
      if (request.url.path == '/api/hairstyles') {
        return _success([
          {
            'id': 'style-id',
            'hairstyle_name': 'Fade Textured Crop',
            'description': 'Fade dengan tekstur alami.',
            'image_url': null,
            'face_shape': 'oval',
            'hair_type': 'straight',
            'is_active': true,
          },
        ]);
      }
      return _dashboardWithoutActiveBookingResponse(request);
    });
    final (authService, customerApiClient) = _services(client);

    await tester.pumpWidget(_app(authService, customerApiClient));
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(
      find.text('Potong rambut'),
      300,
      scrollable: find.byType(Scrollable).first,
    );
    expect(find.text('Rp 35.000'), findsOneWidget);
    expect(find.text('30 mnt'), findsOneWidget);
    expect(find.byType(PageView), findsOneWidget);
    expect(tester.takeException(), isNull);

    await tester.scrollUntilVisible(
      find.text('Fade Textured Crop'),
      350,
      scrollable: find.byType(Scrollable).first,
    );
    expect(find.text('Fade Textured Crop'), findsOneWidget);
    expect(tester.takeException(), isNull);
    client.close();
  });

  testWidgets('barber card shows work hours and full weekly schedule', (
    WidgetTester tester,
  ) async {
    final client = MockClient(_dashboardWithoutActiveBookingResponse);
    final (authService, customerApiClient) = _services(client);

    await tester.pumpWidget(_app(authService, customerApiClient));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    await tester.drag(find.byType(ListView).first, const Offset(0, -700));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);

    expect(find.text('Jam kerja hari ini: 12:00–22:00'), findsOneWidget);
    await tester.tap(find.text('Jadwal lengkap'));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);

    expect(find.text('Jadwal Budi Barber'), findsOneWidget);
    for (final day in [
      'Minggu',
      'Senin',
      'Selasa',
      'Rabu',
      'Kamis',
      'Jumat',
      'Sabtu',
    ]) {
      expect(find.text(day), findsOneWidget);
    }
    client.close();
  });

  testWidgets('barber card shows serving status and current estimate', (
    WidgetTester tester,
  ) async {
    final client = MockClient(_dashboardServingResponse);
    final (authService, customerApiClient) = _services(client);

    await tester.pumpWidget(_app(authService, customerApiClient));
    await tester.pumpAndSettle();
    await tester.drag(find.byType(ListView).first, const Offset(0, -700));
    await tester.pumpAndSettle();

    expect(find.text('Sedang Melayani'), findsOneWidget);
    expect(
      find.textContaining('Perkiraan layanan selesai sekitar'),
      findsOneWidget,
    );
    expect(find.textContaining('Waktu dapat berubah.'), findsOneWidget);
    client.close();
  });

  testWidgets('scheduled barber after closing is not labelled Libur', (
    WidgetTester tester,
  ) async {
    final client = MockClient((request) async {
      if (request.url.path == '/api/barbers/status') {
        return _success([_barberStatusData(status: 'off')]);
      }
      return _dashboardWithoutActiveBookingResponse(request);
    });
    final (authService, customerApiClient) = _services(client);

    await tester.pumpWidget(_app(authService, customerApiClient));
    await tester.pumpAndSettle();
    await tester.drag(find.byType(ListView).first, const Offset(0, -700));
    await tester.pumpAndSettle();

    expect(find.text('Jam Kerja Selesai'), findsOneWidget);
    expect(find.text('Libur'), findsNothing);
    client.close();
  });

  testWidgets('barber without a schedule today is labelled Libur', (
    WidgetTester tester,
  ) async {
    final client = MockClient((request) async {
      if (request.url.path == '/api/barbers/status') {
        return _success([
          _barberStatusData(status: 'off', todaySchedule: const []),
        ]);
      }
      return _dashboardWithoutActiveBookingResponse(request);
    });
    final (authService, customerApiClient) = _services(client);

    await tester.pumpWidget(_app(authService, customerApiClient));
    await tester.pumpAndSettle();
    await tester.drag(find.byType(ListView).first, const Offset(0, -700));
    await tester.pumpAndSettle();

    expect(find.text('Libur'), findsOneWidget);
    expect(find.text('Jam Kerja Selesai'), findsNothing);
    client.close();
  });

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

  testWidgets('barber card passes its ID into the booking flow', (
    WidgetTester tester,
  ) async {
    final requests = <http.Request>[];
    final client = MockClient((request) async {
      requests.add(request);
      return _dashboardWithoutActiveBookingResponse(request);
    });
    final (authService, customerApiClient) = _services(client);

    await tester.pumpWidget(_app(authService, customerApiClient));
    await tester.pumpAndSettle();
    await tester.drag(find.byType(ListView).first, const Offset(0, -700));
    await tester.pumpAndSettle();

    await tester.tap(find.widgetWithText(ElevatedButton, 'Reservasi'));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('service-service-id')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Lanjut dengan barber pilihan'));
    await tester.pumpAndSettle();
    expect(
      find.text('Reservasi tetap menggunakan Budi Barber.'),
      findsOneWidget,
    );
    expect(find.text('Cuci rambut'), findsNothing);
    expect(
      requests.any(
        (request) => request.url.path == '/api/barbers/barber-id/services',
      ),
      isTrue,
    );
    await tester.tap(find.text('Lanjut dengan barber pilihan'));
    await tester.pumpAndSettle();
    expect(find.text('Pilih tanggal dan jam mulai'), findsOneWidget);
    expect(tester.takeException(), isNull);
    client.close();
  });

  testWidgets(
    'customer opens the catalog, views details, selects a reference and filters recommendations',
    (WidgetTester tester) async {
      final catalogRequests = <http.Request>[];
      final recommendationRequests = <http.Request>[];
      final universalStyle = {
        'id': 'general-style-id',
        'hairstyle_name': 'Universal Cut',
        'description': 'Cocok untuk semua kategori.',
        'image_url': null,
        'face_shape': 'all',
        'hair_type': 'all',
        'is_active': true,
      };
      final classicQuiff = {
        'id': 'hairstyle-id',
        'hairstyle_name': 'Classic Quiff',
        'description': 'Gaya rapi dengan volume di bagian atas.',
        'image_url': null,
        'face_shape': 'oval',
        'hair_type': 'straight',
        'is_active': true,
      };
      final client = MockClient((request) async {
        if (request.url.path == '/api/auth/me') {
          return _profileResponse();
        }
        if (request.url.path == '/api/hairstyles') {
          catalogRequests.add(request);
          return _success([universalStyle]);
        }
        if (request.url.path == '/api/hairstyles/recommendations') {
          recommendationRequests.add(request);
          if (request.url.queryParameters['face_shape'] == 'oval' &&
              request.url.queryParameters['hair_type'] == 'straight') {
            return _success([classicQuiff]);
          }
          return _success([]);
        }
        return _emptyResponse(request);
      });
      final (authService, customerApiClient) = _services(client);

      await tester.pumpWidget(_app(authService, customerApiClient));
      await tester.pumpAndSettle();
      await tester.tap(find.byIcon(Icons.menu));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Referensi gaya rambut'));
      await tester.pumpAndSettle();

      expect(find.text('Universal Cut'), findsOneWidget);
      expect(find.text('Cocok untuk semua kategori.'), findsOneWidget);
      expect(catalogRequests, hasLength(2));

      await tester.drag(find.byType(GridView), const Offset(0, -300));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Detail').first);
      await tester.pumpAndSettle();
      expect(find.text('Detail gaya rambut'), findsOneWidget);
      expect(find.text('Cocok untuk semua kategori.'), findsOneWidget);
      await tester.pageBack();
      await tester.pumpAndSettle();

      await tester.tap(find.text('Pilih gaya').first);
      await tester.pumpAndSettle();
      expect(find.text('Dipilih'), findsOneWidget);
      expect(
        find.textContaining('tidak ditambahkan ke reservasi'),
        findsOneWidget,
      );

      await tester.tap(find.text('Rekomendasi gaya rambut'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Bentuk wajah'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Oval').last);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Jenis rambut'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Lurus').last);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Cari rekomendasi'));
      await tester.pumpAndSettle();

      expect(find.text('Classic Quiff'), findsOneWidget);
      expect(
        find.text('Gaya rapi dengan volume di bagian atas.'),
        findsOneWidget,
      );
      expect(recommendationRequests, hasLength(1));
      expect(recommendationRequests.single.url.queryParameters, {
        'face_shape': 'oval',
        'hair_type': 'straight',
      });
      expect(find.text('Pilih layanan'), findsNothing);

      await tester.pageBack();
      await tester.pumpAndSettle();
      expect(find.text('Halo, Ayu'), findsOneWidget);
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
    await tester.drag(find.byType(ListView).first, const Offset(0, -700));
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
    navigatorObservers: [appRouteObserver],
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
  final extras = _dashboardExtrasResponse(request);
  if (extras != null) return extras;
  if (_isBarberScheduleRequest(request.url.path)) {
    return _barberScheduleResponse();
  }
  switch (request.url.path) {
    case '/api/auth/me':
      return _profileResponse();
    case '/api/barbers':
      return _success([_barberData(isAvailable: true)]);
    case '/api/barbers/status':
      return _success([_barberStatusData()]);
    case '/api/barbers/barber-id/services':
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
  final extras = _dashboardExtrasResponse(request);
  if (extras != null) return extras;
  if (_isBarberScheduleRequest(request.url.path)) {
    return _barberScheduleResponse();
  }
  switch (request.url.path) {
    case '/api/auth/me':
      return _profileResponse();
    case '/api/barbers':
      return _success([_barberData(isAvailable: true)]);
    case '/api/barbers/status':
      return _success([_barberStatusData()]);
    case '/api/barbers/barber-id/services':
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

Future<http.Response> _dashboardServingResponse(http.Request request) async {
  final extras = _dashboardExtrasResponse(request);
  if (extras != null) return extras;
  if (request.url.path == '/api/barbers/status') {
    return _success([
      _barberStatusData(
        status: 'serving',
        estimatedServiceEndAt: DateTime.now()
            .toUtc()
            .add(const Duration(minutes: 30))
            .toIso8601String(),
      ),
    ]);
  }
  return _dashboardWithoutActiveBookingResponse(request);
}

bool _isBarberScheduleRequest(String path) =>
    RegExp(r'^/api/barbers/[^/]+/schedules$').hasMatch(path);

http.Response _barberScheduleResponse() => _success({
  'barber_id': 'barber-id',
  'barber_is_available': true,
  'schedules': List.generate(
    7,
    (day) => {
      'id': 'schedule-$day',
      'day_of_week': day,
      'start_time': '12:00:00',
      'end_time': '22:00:00',
      'is_available': true,
    },
  ),
});

Map<String, Object?> _barberStatusData({
  String status = 'available',
  String? estimatedServiceEndAt,
  List<Map<String, Object?>>? todaySchedule,
}) => {
  'id': 'barber-id',
  'full_name': 'Budi Barber',
  'profile_photo_url': null,
  'status': status,
  'today_schedule':
      todaySchedule ??
      [
        {'start_time': '12:00:00', 'end_time': '22:00:00'},
      ],
  'estimated_service_end_at': estimatedServiceEndAt,
  'estimate_is_approximate': estimatedServiceEndAt != null,
  'as_of': DateTime.now().toUtc().toIso8601String(),
};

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
  final extras = _dashboardExtrasResponse(request);
  if (extras != null) return extras;
  switch (request.url.path) {
    case '/api/barbers':
    case '/api/barbers/status':
    case '/api/services':
    case '/api/bookings':
    case '/api/queues/my':
      return _success([]);
    default:
      throw StateError('Unexpected endpoint: ${request.url}');
  }
}

http.Response? _dashboardExtrasResponse(http.Request request) {
  switch (request.url.path) {
    case '/api/hairstyles':
      return _success([]);
    case '/api/loyalty/balance':
      return _success({'balance': 240});
    case '/api/loyalty/history':
      return _success({'transactions': []});
    case '/api/notifications':
      return _success({
        'notifications': [],
        'pagination': {'limit': 50, 'offset': 0},
      });
    default:
      return null;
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
