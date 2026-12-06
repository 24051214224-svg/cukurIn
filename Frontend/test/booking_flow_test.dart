import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

import 'package:cukurin/core/business_time.dart';
import 'package:cukurin/core/theme/app_theme.dart';
import 'package:cukurin/models/barber_schedule.dart';
import 'package:cukurin/screens/booking/booking_flow_screen.dart';
import 'package:cukurin/services/auth_api_client.dart';
import 'package:cukurin/services/auth_service.dart';
import 'package:cukurin/services/auth_token_storage.dart';
import 'package:cukurin/services/customer_api_client.dart';

void main() {
  testWidgets('customer can choose services and a barber', (
    WidgetTester tester,
  ) async {
    tester.view.physicalSize = const Size(320, 640);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final requests = <http.Request>[];
    final client = _mockClient(requests);

    await tester.pumpWidget(_app(client));
    await tester.pumpAndSettle();

    expect(find.text('Potong rambut'), findsOneWidget);
    expect(find.text('Rp 35.000'), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('service-service-haircut')));
    await tester.pumpAndSettle();
    expect(_serviceCheckbox(tester, 'service-haircut').value, isTrue);

    await tester.tap(find.text('Lanjut pilih barber'));
    await tester.pumpAndSettle();
    expect(find.text('Budi Barber'), findsOneWidget);

    await tester.tap(find.byKey(const ValueKey('barber-barber-id')));
    await tester.pumpAndSettle();
    expect(find.text('Jam kerja mingguan'), findsOneWidget);
    expect(find.text('Senin'), findsOneWidget);
    expect(find.text('12:00 – 22:00'), findsWidgets);
    expect(
      find.text('Jadwal rutin ini bukan konfirmasi slot kosong.'),
      findsOneWidget,
    );
    expect(requests.any((request) => request.method == 'POST'), isFalse);
    expect(tester.takeException(), isNull);
    client.close();
  });

  testWidgets('uses the initial barber ID through booking submission', (
    WidgetTester tester,
  ) async {
    _configureViewport(tester);
    final requests = <http.Request>[];
    final client = _mockClient(requests, includeDaffa: true);

    await tester.pumpWidget(_app(client, initialBarberId: 'daffa-id'));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('service-service-haircut')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Lanjut dengan barber pilihan'));
    await tester.pumpAndSettle();
    expect(find.text('Daffa Barber'), findsOneWidget);
    expect(find.text('Budi Barber'), findsNothing);
    expect(find.text('Cuci rambut'), findsNothing);
    await tester.tap(find.text('Lanjut dengan barber pilihan'));
    await tester.pumpAndSettle();
    expect(find.text('Pilih tanggal dan jam mulai'), findsOneWidget);
    expect(
      requests.any(
        (request) => request.url.path == '/api/barbers/daffa-id/schedules',
      ),
      isTrue,
    );

    await _chooseTomorrow(tester);
    await _chooseTime(tester, 12, 0);
    await tester.tap(find.text('Lihat ringkasan'));
    await tester.pumpAndSettle();
    expect(find.text('Daffa Barber'), findsOneWidget);

    await tester.tap(find.text('Konfirmasi reservasi'));
    await tester.pumpAndSettle();
    final createRequest = requests.singleWhere(
      (request) => request.method == 'POST',
    );
    expect(
      (jsonDecode(createRequest.body) as Map<String, dynamic>)['barber_id'],
      'daffa-id',
    );
    client.close();
  });

  testWidgets('can replace the barber preselected from the dashboard', (
    WidgetTester tester,
  ) async {
    _configureViewport(tester);
    final requests = <http.Request>[];
    final client = _mockClient(requests, includeDaffa: true);

    await tester.pumpWidget(_app(client, initialBarberId: 'daffa-id'));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('service-service-haircut')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Lanjut dengan barber pilihan'));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Ganti Barber'));
    await tester.pumpAndSettle();
    expect(find.text('Pilih barber pengganti'), findsOneWidget);
    final budiOption = find.byKey(const ValueKey('barber-barber-id'));
    await tester.ensureVisible(budiOption);
    await tester.tap(budiOption);
    await tester.pumpAndSettle();

    expect(
      requests.any(
        (request) => request.url.path == '/api/barbers/barber-id/services',
      ),
      isTrue,
    );
    expect(find.text('Pilih layanan untuk barber pilihan'), findsOneWidget);
    expect(find.byKey(const ValueKey('service-service-wash')), findsOneWidget);
    expect(_serviceCheckbox(tester, 'service-haircut').value, isFalse);

    await tester.tap(find.byKey(const ValueKey('service-service-wash')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Lanjut dengan barber pilihan'));
    await tester.pumpAndSettle();
    expect(find.text('Budi Barber'), findsOneWidget);
    expect(find.text('Daffa Barber'), findsNothing);
    await tester.tap(find.text('Lanjut dengan barber pilihan'));
    await tester.pumpAndSettle();
    await _chooseTomorrow(tester);
    await _chooseTime(tester, 12, 0);
    await tester.tap(find.text('Lihat ringkasan'));
    await tester.pumpAndSettle();
    expect(find.text('Budi Barber'), findsOneWidget);

    await tester.tap(find.text('Konfirmasi reservasi'));
    await tester.pumpAndSettle();
    final createRequest = requests.singleWhere(
      (request) => request.method == 'POST',
    );
    expect(
      (jsonDecode(createRequest.body) as Map<String, dynamic>)['barber_id'],
      'barber-id',
    );
    client.close();
  });

  testWidgets('does not silently replace a barber missing from availability', (
    WidgetTester tester,
  ) async {
    _configureViewport(tester);
    final requests = <http.Request>[];
    final client = _mockClient(
      requests,
      includeDaffa: true,
      excludeDaffa: true,
    );

    await tester.pumpWidget(_app(client, initialBarberId: 'daffa-id'));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('service-service-haircut')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Lanjut dengan barber pilihan'));
    await tester.pumpAndSettle();

    expect(
      find.textContaining('Barber pilihan tidak dapat mengerjakan'),
      findsOneWidget,
    );
    expect(find.text('Budi Barber'), findsNothing);

    await tester.tap(find.text('Ganti Barber'));
    await tester.pumpAndSettle();
    expect(find.text('Budi Barber'), findsOneWidget);
    client.close();
  });

  testWidgets('selected services and barber remain when navigating back', (
    WidgetTester tester,
  ) async {
    _configureViewport(tester);
    final requests = <http.Request>[];
    final client = _mockClient(requests);

    await tester.pumpWidget(_app(client));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('service-service-haircut')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Lanjut pilih barber'));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('barber-barber-id')));
    await tester.pumpAndSettle();

    await tester.tap(find.byTooltip('Kembali'));
    await tester.pumpAndSettle();
    expect(_serviceCheckbox(tester, 'service-haircut').value, isTrue);

    await tester.tap(find.text('Lanjut pilih barber'));
    await tester.pumpAndSettle();
    expect(find.text('Budi Barber'), findsOneWidget);
    expect(find.text('Jam kerja mingguan'), findsOneWidget);
    expect(find.text('Senin'), findsOneWidget);
    expect(
      requests.where((request) => request.url.path == '/api/barbers').length,
      2,
    );
    expect(
      requests
          .where((request) => request.url.path.endsWith('/schedules'))
          .length,
      1,
    );
    client.close();
  });

  testWidgets('date picker disallows past dates and accepts a future date', (
    WidgetTester tester,
  ) async {
    _configureViewport(tester);
    final client = _mockClient(<http.Request>[]);
    await tester.pumpWidget(_app(client));
    await tester.pumpAndSettle();
    await _reachDateTimeStep(tester);

    await tester.tap(find.byKey(const ValueKey('choose-booking-date')));
    await tester.pumpAndSettle();
    final datePicker = tester.widget<CalendarDatePicker>(
      find.byType(CalendarDatePicker),
    );
    final today = DateUtils.dateOnly(DateTime.now());
    expect(DateUtils.dateOnly(datePicker.firstDate), today);

    await _selectTomorrowOnCalendar(tester);

    expect(
      find.text(_formatDate(DateTime.now().add(const Duration(days: 1)))),
      findsOneWidget,
    );
    client.close();
  });

  testWidgets(
    'reloads barbers for the selected date and keeps other barbers available',
    (WidgetTester tester) async {
      _configureViewport(tester);
      final requests = <http.Request>[];
      final tomorrow = DateTime.now().add(const Duration(days: 1));
      final client = _mockClient(requests, barberLeaveDate: _apiDate(tomorrow));
      await tester.pumpWidget(_app(client));
      await tester.pumpAndSettle();
      await _reachDateTimeStep(tester);

      await _chooseTomorrow(tester);
      await tester.pumpAndSettle();

      expect(
        find.byKey(const ValueKey('barber-barber-other-id')),
        findsOneWidget,
      );
      expect(
        find.text(
          'Barber ini tidak tersedia pada tanggal tersebut. Pilih barber lain.',
        ),
        findsOneWidget,
      );
      expect(find.text('Budi Barber'), findsNothing);
      expect(find.text('Barber Lain'), findsOneWidget);
      final datedBarberRequest = requests
          .where(
            (request) =>
                request.url.path == '/api/barbers' &&
                request.url.queryParameters.containsKey('date'),
          )
          .single;
      expect(
        datedBarberRequest.url.queryParameters['date'],
        _apiDate(tomorrow),
      );

      await tester.tap(find.byKey(const ValueKey('barber-barber-other-id')));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Lanjut pilih tanggal & jam'));
      await tester.pumpAndSettle();
      expect(find.text(_formatDate(tomorrow)), findsOneWidget);
      await _chooseTime(tester, 12, 0);
      await tester.tap(find.text('Lihat ringkasan'));
      await tester.pumpAndSettle();
      expect(find.text('Barber Lain'), findsOneWidget);
      client.close();
    },
  );

  testWidgets('time options are limited to the business-hour boundaries', (
    WidgetTester tester,
  ) async {
    _configureViewport(tester);
    final client = _mockClient(<http.Request>[]);
    await tester.pumpWidget(_app(client));
    await tester.pumpAndSettle();
    await _reachDateTimeStep(tester);
    await _chooseTomorrow(tester);
    await _openTimeOptions(tester);

    expect(find.byKey(const ValueKey('booking-time-719')), findsNothing);
    expect(find.byKey(const ValueKey('booking-time-720')), findsOneWidget);
    await tester.drag(
      find.byKey(const ValueKey('booking-time-options')),
      const Offset(0, -50000),
    );
    await tester.pumpAndSettle();
    expect(find.text('21:30'), findsOneWidget);
    expect(find.byKey(const ValueKey('booking-time-1291')), findsNothing);
    client.close();
  });

  testWidgets('time options account for service duration at closing time', (
    WidgetTester tester,
  ) async {
    _configureViewport(tester);
    final client = _mockClient(<http.Request>[]);
    await tester.pumpWidget(_app(client));
    await tester.pumpAndSettle();
    await _reachDateTimeStep(tester, includeWash: true);
    await _chooseTomorrow(tester);
    await _openTimeOptions(tester);
    await tester.drag(
      find.byKey(const ValueKey('booking-time-options')),
      const Offset(0, -50000),
    );
    await tester.pumpAndSettle();

    expect(find.text('21:20'), findsOneWidget);
    expect(find.byKey(const ValueKey('booking-time-1290')), findsNothing);
    client.close();
  });

  testWidgets('shows a review and pending confirmation after HTTP 201', (
    WidgetTester tester,
  ) async {
    _configureViewport(tester);
    final requests = <http.Request>[];
    final client = _mockClient(requests);
    await tester.pumpWidget(_app(client));
    await tester.pumpAndSettle();
    await _reachDateTimeStep(tester);
    await _chooseTomorrow(tester);
    await _chooseTime(tester, 12, 0);

    await tester.tap(find.text('Lihat ringkasan'));
    await tester.pumpAndSettle();
    expect(find.text('Periksa pesanan Anda'), findsOneWidget);
    expect(find.text('Budi Barber'), findsOneWidget);
    expect(find.text('30 menit'), findsOneWidget);
    expect(find.text('Estimasi 30 menit'), findsOneWidget);
    expect(find.text('Rp 35.000'), findsNWidgets(3));
    expect(find.text('Jam mulai'), findsOneWidget);
    expect(requests.any((request) => request.method == 'POST'), isFalse);

    await tester.tap(find.text('Konfirmasi reservasi'));
    await tester.pumpAndSettle();
    expect(find.text('Reservasi berhasil dibuat'), findsOneWidget);
    expect(find.text('Kode CK-TEST'), findsOneWidget);
    expect(find.text('Menunggu konfirmasi'), findsOneWidget);
    expect(
      find.textContaining('Nomor antrean dan estimasi waktu belum tersedia'),
      findsOneWidget,
    );
    expect(requests.where((request) => request.method == 'POST'), hasLength(1));
    expect(jsonDecode(requests.last.body)['start_at'], endsWith('Z'));
    final bookingStartAt = DateTime.parse(
      jsonDecode(requests.last.body)['start_at'] as String,
    );
    expect(bookingStartAt.hour, 5);
    expect(bookingStartAt.minute, 0);
    expect(tester.takeException(), isNull);
    client.close();
  });

  testWidgets('returns to time selection when the server reports HTTP 409', (
    WidgetTester tester,
  ) async {
    _configureViewport(tester);
    final requests = <http.Request>[];
    final client = _mockClient(
      requests,
      postStatusCode: 409,
      postMessage: 'Jadwal barber bentrok.',
    );
    await tester.pumpWidget(_app(client));
    await tester.pumpAndSettle();
    await _reachDateTimeStep(tester);
    await _chooseTomorrow(tester);
    await _chooseTime(tester, 12, 0);
    await tester.tap(find.text('Lihat ringkasan'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Konfirmasi reservasi'));
    await tester.pumpAndSettle();

    expect(find.text('Tanggal & jam'), findsOneWidget);
    expect(find.text('Jadwal barber bentrok.'), findsOneWidget);
    expect(find.text('Pilih jam mulai'), findsOneWidget);
    expect(requests.where((request) => request.method == 'POST'), hasLength(1));
    client.close();
  });

  testWidgets('shows backend validation message after HTTP 400', (
    WidgetTester tester,
  ) async {
    _configureViewport(tester);
    final client = _mockClient(
      <http.Request>[],
      postStatusCode: 400,
      postMessage: 'start_at harus berada di masa depan.',
    );
    await tester.pumpWidget(_app(client));
    await tester.pumpAndSettle();
    await _reachDateTimeStep(tester);
    await _chooseTomorrow(tester);
    await _chooseTime(tester, 12, 0);
    await tester.tap(find.text('Lihat ringkasan'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Konfirmasi reservasi'));
    await tester.pumpAndSettle();

    expect(find.text('start_at harus berada di masa depan.'), findsOneWidget);
    expect(find.text('Tanggal & jam'), findsOneWidget);
    client.close();
  });

  testWidgets('disables confirmation while the booking request is in flight', (
    WidgetTester tester,
  ) async {
    _configureViewport(tester);
    final requests = <http.Request>[];
    final responseCompleter = Completer<http.Response>();
    final client = MockClient((request) async {
      requests.add(request);
      if (request.method == 'POST') {
        return responseCompleter.future;
      }
      return _nonBookingResponse(request);
    });
    await tester.pumpWidget(_app(client));
    await tester.pumpAndSettle();
    await _reachDateTimeStep(tester);
    await _chooseTomorrow(tester);
    await _chooseTime(tester, 12, 0);
    await tester.tap(find.text('Lihat ringkasan'));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Konfirmasi reservasi'));
    await tester.pump();
    await tester.tap(find.text('Mengirim...'));
    await tester.pump();
    expect(requests.where((request) => request.method == 'POST'), hasLength(1));

    final startAt = _requestStartAt(requests.last);
    responseCompleter.complete(_createdBookingResponse(startAt));
    await tester.pumpAndSettle();
    expect(find.text('Reservasi berhasil dibuat'), findsOneWidget);
    client.close();
  });

  testWidgets(
    'checks for an existing booking before retrying after network error',
    (WidgetTester tester) async {
      _configureViewport(tester);
      final requests = <http.Request>[];
      DateTime? savedStartAt;
      var postCount = 0;
      final client = MockClient((request) async {
        requests.add(request);
        if (request.url.path == '/api/bookings' && request.method == 'POST') {
          postCount++;
          savedStartAt = _requestStartAt(request);
          throw http.ClientException('connection dropped after submission');
        }
        if (request.url.path == '/api/bookings' && request.method == 'GET') {
          return _success([
            if (savedStartAt != null) _bookingListData(savedStartAt!),
          ]);
        }
        if (request.url.path == '/api/bookings/booking-id') {
          return _success(_bookingData(savedStartAt!));
        }
        return _nonBookingResponse(request);
      });
      await tester.pumpWidget(_app(client));
      await tester.pumpAndSettle();
      await _reachDateTimeStep(tester);
      await _chooseTomorrow(tester);
      await _chooseTime(tester, 12, 0);
      await tester.tap(find.text('Lihat ringkasan'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Konfirmasi reservasi'));
      await tester.pumpAndSettle();
      expect(
        find.textContaining('mencoba ulang permintaan yang sama'),
        findsOneWidget,
      );

      await tester.tap(find.text('Periksa dan coba ulang'));
      await tester.pumpAndSettle();

      expect(find.text('Reservasi berhasil dibuat'), findsOneWidget);
      expect(postCount, 1);
      expect(
        requests.where((request) => request.url.path == '/api/bookings').length,
        2,
      );
      client.close();
    },
  );

  testWidgets('retries the identical payload when no booking was saved', (
    WidgetTester tester,
  ) async {
    _configureViewport(tester);
    final requests = <http.Request>[];
    var postCount = 0;
    final client = MockClient((request) async {
      requests.add(request);
      if (request.url.path == '/api/bookings' && request.method == 'POST') {
        postCount++;
        if (postCount == 1) {
          throw http.ClientException('connection refused');
        }
        return _createdBookingResponse(_requestStartAt(request));
      }
      return _nonBookingResponse(request);
    });
    await tester.pumpWidget(_app(client));
    await tester.pumpAndSettle();
    await _reachDateTimeStep(tester);
    await _chooseTomorrow(tester);
    await _chooseTime(tester, 12, 0);
    await tester.tap(find.text('Lihat ringkasan'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Konfirmasi reservasi'));
    await tester.pumpAndSettle();

    final firstPayload = requests
        .firstWhere((request) => request.method == 'POST')
        .body;
    await tester.tap(find.text('Periksa dan coba ulang'));
    await tester.pumpAndSettle();

    final postRequests = requests
        .where((request) => request.method == 'POST')
        .toList();
    expect(postRequests, hasLength(2));
    expect(postRequests.last.body, firstPayload);
    expect(find.text('Reservasi berhasil dibuat'), findsOneWidget);
    client.close();
  });

  test('available start times enforce opening, closing, and duration', () {
    const schedule = BarberSchedule(
      id: 'schedule-id',
      dayOfWeek: 1,
      startTime: '09:00:00',
      endTime: '23:00:00',
      isAvailable: true,
    );

    expect(schedule.bookableStartMinute, 12 * 60);
    expect(schedule.bookableEndMinute, 22 * 60);
    expect(schedule.canFitStartMinute(8 * 60 + 30, 30), isFalse);
    expect(schedule.canFitStartMinute(11 * 60 + 59, 30), isFalse);
    expect(schedule.canFitStartMinute(12 * 60, 30), isTrue);
    expect(schedule.canFitStartMinute(21 * 60 + 30, 30), isTrue);
    expect(schedule.canFitStartMinute(21 * 60 + 31, 30), isFalse);
    final thirtyMinuteOptions = schedule.startMinutesForDuration(30);
    expect(thirtyMinuteOptions.first, 12 * 60);
    expect(thirtyMinuteOptions.last, 21 * 60 + 30);
    expect(thirtyMinuteOptions, isNot(contains(11 * 60 + 59)));
    expect(thirtyMinuteOptions, isNot(contains(21 * 60 + 31)));

    final fortyMinuteOptions = schedule.startMinutesForDuration(40);
    expect(fortyMinuteOptions.last, 21 * 60 + 20);
    expect(fortyMinuteOptions, isNot(contains(21 * 60 + 30)));
    expect(
      businessTimeInstant(DateTime(2026, 12, 4), 12, 30),
      DateTime.utc(2026, 12, 4, 5, 30),
    );

    const beforeOpening = BarberSchedule(
      id: 'before-opening',
      dayOfWeek: 1,
      startTime: '09:00:00',
      endTime: '11:59:00',
      isAvailable: true,
    );
    expect(beforeOpening.hasBookableBusinessHours, isFalse);
  });
}

void _configureViewport(WidgetTester tester) {
  tester.view.physicalSize = const Size(390, 844);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
}

Future<void> _reachDateTimeStep(
  WidgetTester tester, {
  bool includeWash = false,
}) async {
  await tester.tap(find.byKey(const ValueKey('service-service-haircut')));
  if (includeWash) {
    await tester.tap(find.byKey(const ValueKey('service-service-wash')));
  }
  await tester.pumpAndSettle();
  await tester.tap(find.text('Lanjut pilih barber'));
  await tester.pumpAndSettle();
  await tester.tap(find.byKey(const ValueKey('barber-barber-id')));
  await tester.pumpAndSettle();
  await tester.tap(find.text('Lanjut pilih tanggal & jam'));
  await tester.pumpAndSettle();
}

Future<void> _chooseTomorrow(WidgetTester tester) async {
  await tester.tap(find.byKey(const ValueKey('choose-booking-date')));
  await tester.pumpAndSettle();
  await _selectTomorrowOnCalendar(tester);
}

Future<void> _selectTomorrowOnCalendar(WidgetTester tester) async {
  final tomorrow = DateTime.now().add(const Duration(days: 1));
  if (tomorrow.month != DateTime.now().month) {
    await tester.tap(find.byTooltip('Next month'));
    await tester.pumpAndSettle();
  }
  await tester.tap(find.text('${tomorrow.day}').last);
  await tester.pumpAndSettle();
  await tester.tap(find.text('OK').last);
  await tester.pumpAndSettle();
}

Future<void> _chooseTime(WidgetTester tester, int hour, int minute) async {
  await _openTimeOptions(tester);
  final option = find.byKey(ValueKey('booking-time-${hour * 60 + minute}'));
  await tester.tap(option);
  await tester.pumpAndSettle();
}

Future<void> _openTimeOptions(WidgetTester tester) async {
  await tester.ensureVisible(find.byKey(const ValueKey('choose-booking-time')));
  await tester.tap(find.byKey(const ValueKey('choose-booking-time')));
  await tester.pumpAndSettle();
}

Checkbox _serviceCheckbox(WidgetTester tester, String serviceId) {
  return tester.widget<Checkbox>(
    find.descendant(
      of: find.byKey(ValueKey('service-$serviceId')),
      matching: find.byType(Checkbox),
    ),
  );
}

Widget _app(http.Client httpClient, {String? initialBarberId}) {
  final tokenStorage = _MemoryTokenStorage();
  final baseUri = Uri.parse('https://api.example.test/api/');
  final authService = AuthService(
    apiClient: AuthApiClient(client: httpClient, baseUri: baseUri),
    tokenStorage: tokenStorage,
  );
  final api = CustomerApiClient(
    client: httpClient,
    baseUri: baseUri,
    tokenStorage: tokenStorage,
  );
  return MaterialApp(
    theme: AppTheme.light,
    builder: (context, child) => MediaQuery(
      data: MediaQuery.of(context).copyWith(alwaysUse24HourFormat: true),
      child: child!,
    ),
    home: BookingFlowScreen(
      authService: authService,
      customerApiClient: api,
      initialBarberId: initialBarberId,
    ),
  );
}

MockClient _mockClient(
  List<http.Request> requests, {
  int postStatusCode = 201,
  String postMessage = 'OK',
  String? barberLeaveDate,
  bool includeDaffa = false,
  bool excludeDaffa = false,
}) {
  return MockClient((request) async {
    requests.add(request);
    if (request.url.path == '/api/bookings' && request.method == 'POST') {
      if (postStatusCode >= 200 && postStatusCode < 300) {
        return _createdBookingResponse(
          _requestStartAt(request),
          postStatusCode,
        );
      }
      return http.Response(
        jsonEncode({'success': false, 'message': postMessage}),
        postStatusCode,
      );
    }
    return _nonBookingResponse(
      request,
      barberLeaveDate: barberLeaveDate,
      includeDaffa: includeDaffa,
      excludeDaffa: excludeDaffa,
    );
  });
}

http.Response _nonBookingResponse(
  http.Request request, {
  String? barberLeaveDate,
  bool includeDaffa = false,
  bool excludeDaffa = false,
}) {
  switch (request.url.path) {
    case '/api/services':
      return _success([
        {
          'id': 'service-haircut',
          'service_name': 'Potong rambut',
          'description': 'Potong dan rapikan',
          'price': '35000.00',
          'duration_minutes': 30,
        },
        {
          'id': 'service-wash',
          'service_name': 'Cuci rambut',
          'description': 'Keramas dan bilas',
          'price': '10000.00',
          'duration_minutes': 10,
        },
      ]);
    case '/api/barbers/barber-id/services':
      return _success([
        _serviceData('service-haircut', 'Potong rambut', 35000, 30),
        _serviceData('service-wash', 'Cuci rambut', 10000, 10),
      ]);
    case '/api/barbers/daffa-id/services':
      return _success([
        _serviceData('service-haircut', 'Potong rambut', 35000, 30),
      ]);
    case '/api/barbers':
      final date = request.url.queryParameters['date'];
      final serviceIds =
          request.url.queryParameters['service_ids']?.split(',') ?? const [];
      if (excludeDaffa) {
        return _success([_barberData('barber-id', 'Budi Barber')]);
      }
      if (serviceIds.contains('service-wash')) {
        return _success([_barberData('barber-id', 'Budi Barber')]);
      }
      return _success([
        if (barberLeaveDate != null && date == barberLeaveDate)
          _barberData('barber-other-id', 'Barber Lain')
        else ...[
          _barberData('barber-id', 'Budi Barber'),
          if (includeDaffa) _barberData('daffa-id', 'Daffa Barber'),
        ],
      ]);
    case '/api/barbers/barber-id/schedules':
    case '/api/barbers/barber-other-id/schedules':
    case '/api/barbers/daffa-id/schedules':
      return _success({
        'barber_id': request.url.path.split('/')[3],
        'barber_is_available': true,
        'schedules': [
          for (var day = 0; day < 7; day++)
            {
              'id': 'schedule-$day',
              'day_of_week': day,
              'start_time': '09:00:00',
              'end_time': '23:00:00',
              'is_available': true,
            },
        ],
      });
    case '/api/bookings':
      return _success([]);
    case '/api/bookings/booking-id':
      return _success(_bookingData(DateTime.now()));
    default:
      throw StateError('Unexpected endpoint: ${request.url}');
  }
}

Map<String, Object?> _barberData(String id, String name) => {
  'id': id,
  'full_name': name,
  'profile_photo_url': null,
  'bio': null,
  'experience_years': 5,
  'is_available': true,
  'average_rating': '4.75',
  'review_count': 4,
  'portfolio_count': 2,
};

Map<String, Object?> _serviceData(
  String id,
  String name,
  int price,
  int durationMinutes,
) => {
  'id': id,
  'service_name': name,
  'description': name,
  'price': price,
  'duration_minutes': durationMinutes,
  'is_active': true,
};

String _apiDate(DateTime date) =>
    '${date.year.toString().padLeft(4, '0')}-'
    '${date.month.toString().padLeft(2, '0')}-'
    '${date.day.toString().padLeft(2, '0')}';

DateTime _requestStartAt(http.Request request) {
  final body = jsonDecode(request.body) as Map<String, dynamic>;
  return DateTime.parse(body['start_at'] as String);
}

http.Response _createdBookingResponse(
  DateTime startAt, [
  int statusCode = 201,
]) {
  return http.Response(
    jsonEncode({
      'success': true,
      'message': 'OK',
      'data': _bookingData(startAt),
    }),
    statusCode,
  );
}

Map<String, Object?> _bookingData(DateTime startAt) {
  final start = startAt.toUtc();
  return {
    'id': 'booking-id',
    'booking_code': 'CK-TEST',
    'customer_id': 'customer-id',
    'customer_name': 'Ayu Pratama',
    'barber_id': 'barber-id',
    'barber_name': 'Budi Barber',
    'start_at': start.toIso8601String(),
    'end_at': start.add(const Duration(minutes: 30)).toIso8601String(),
    'status': 'pending',
    'total_price': '35000.00',
    'voucher_id': null,
    'voucher_code': null,
    'discount_amount': '0.00',
    'notes': null,
    'created_at': DateTime.now().toUtc().toIso8601String(),
    'updated_at': DateTime.now().toUtc().toIso8601String(),
    'items': [
      {
        'id': 'booking-item-id',
        'service_id': 'service-haircut',
        'service_name': 'Potong rambut',
        'quantity': 1,
        'unit_price': '35000.00',
        'duration_minutes': 30,
        'subtotal': '35000.00',
      },
    ],
  };
}

Map<String, Object?> _bookingListData(DateTime startAt) {
  final start = startAt.toUtc();
  return {
    'id': 'booking-id',
    'booking_code': 'CK-TEST',
    'customer_id': 'customer-id',
    'customer_name': 'Ayu Pratama',
    'barber_id': 'barber-id',
    'barber_name': 'Budi Barber',
    'start_at': start.toIso8601String(),
    'end_at': start.add(const Duration(minutes: 30)).toIso8601String(),
    'status': 'pending',
    'total_price': '35000.00',
    'created_at': DateTime.now().toUtc().toIso8601String(),
    'item_count': 1,
  };
}

String _formatDate(DateTime date) {
  const months = [
    'Jan',
    'Feb',
    'Mar',
    'Apr',
    'Mei',
    'Jun',
    'Jul',
    'Agu',
    'Sep',
    'Okt',
    'Nov',
    'Des',
  ];
  return '${date.day} ${months[date.month - 1]} ${date.year}';
}

http.Response _success(Object data) {
  return http.Response(
    jsonEncode({'success': true, 'message': 'OK', 'data': data}),
    200,
  );
}

class _MemoryTokenStorage implements AuthTokenStorage {
  String? _token = 'test-access-token';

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
