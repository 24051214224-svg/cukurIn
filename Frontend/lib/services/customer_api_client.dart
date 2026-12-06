import 'dart:async';
import 'dart:convert';

import 'package:flutter/services.dart';
import 'package:http/http.dart' as http;

import '../models/api_json.dart';
import '../models/admin_barber.dart';
import '../models/auth_session.dart';
import '../models/barber.dart';
import '../models/barber_status.dart';
import '../models/barber_service.dart';
import '../models/booking.dart';
import '../models/booking_details.dart';
import '../models/booking_request.dart';
import '../models/barber_schedule.dart';
import '../models/customer_notification.dart';
import '../models/customer_queue.dart';
import '../models/hairstyle.dart';
import '../models/loyalty_transaction.dart';
import '../models/service_item.dart';
import '../models/walk_in_queue.dart';
import 'auth_exception.dart';
import 'customer_api_exception.dart';
import 'auth_token_storage.dart';

class CustomerApiClient {
  CustomerApiClient({
    required this.client,
    required Uri baseUri,
    required this.tokenStorage,
    this.timeout = const Duration(seconds: 15),
  }) : _baseUri = _withTrailingSlash(baseUri);

  final http.Client client;
  final AuthTokenStorage tokenStorage;
  final Uri _baseUri;
  final Duration timeout;

  Future<AuthenticatedUser> getCurrentUser() async {
    final data = await _getData('auth/me');
    try {
      return AuthenticatedUser.fromJson(jsonObject(data));
    } on FormatException {
      throw const AuthException('Respons profil dari server tidak valid.');
    }
  }

  Future<List<Barber>> getAvailableBarbers({
    DateTime? date,
    List<String> serviceIds = const [],
  }) async {
    final queryParameters = <String, String>{'is_available': 'true'};
    if (date != null) {
      queryParameters['date'] =
          '${date.year.toString().padLeft(4, '0')}-'
          '${date.month.toString().padLeft(2, '0')}-'
          '${date.day.toString().padLeft(2, '0')}';
    }
    if (serviceIds.isNotEmpty) {
      queryParameters['service_ids'] = serviceIds.join(',');
    }
    final data = await _getUriData(
      _baseUri.resolve('barbers').replace(queryParameters: queryParameters),
    );
    try {
      return jsonObjectList(data).map(Barber.fromJson).toList(growable: false);
    } on FormatException {
      throw const AuthException(
        'Respons daftar barber dari server tidak valid.',
      );
    }
  }

  Future<List<BarberStatus>> getBarberStatuses() async {
    final data = await _getData('barbers/status');
    try {
      return jsonObjectList(data)
          .map(BarberStatus.fromJson)
          .toList(growable: false);
    } on FormatException {
      throw const AuthException(
        'Respons status barber dari server tidak valid.',
      );
    }
  }

  Future<List<BarberService>> getBarberServices(String barberId) async {
    final data = await _getData(
      'barbers/${Uri.encodeComponent(barberId)}/services',
    );
    try {
      return jsonObjectList(data)
          .map(BarberService.fromJson)
          .toList(growable: false);
    } on FormatException {
      throw const AuthException(
        'Respons layanan barber dari server tidak valid.',
      );
    }
  }

  Future<List<ServiceItem>> getBookableServicesForBarber(
    String barberId,
  ) async {
    final data = await _getData(
      'barbers/${Uri.encodeComponent(barberId)}/services',
    );
    try {
      return jsonObjectList(data)
          .map(ServiceItem.fromJson)
          .toList(growable: false);
    } on FormatException {
      throw const AuthException('Respons layanan aktif barber tidak valid.');
    }
  }

  Future<void> assignServiceToBarber(String barberId, String serviceId) async {
    await _postData('barbers/${Uri.encodeComponent(barberId)}/services', {
      'service_id': serviceId,
    });
  }

  Future<void> removeServiceFromBarber(
    String barberId,
    String serviceId,
  ) async {
    await _deleteData(
      'barbers/${Uri.encodeComponent(barberId)}/services/'
      '${Uri.encodeComponent(serviceId)}',
    );
  }

  Future<List<AdminBarber>> getAdminBarbers() async {
    final data = await _getData('barbers/admin');
    try {
      return jsonObjectList(data)
          .map(AdminBarber.fromJson)
          .toList(growable: false);
    } on FormatException {
      throw const AuthException(
        'Respons daftar barber admin dari server tidak valid.',
      );
    }
  }

  Future<void> createBarber(Map<String, dynamic> barber) async {
    await _postData('barbers', barber);
  }

  Future<void> updateBarber(
    String barberId,
    Map<String, dynamic> updates,
  ) async {
    await _putData('barbers/${Uri.encodeComponent(barberId)}', updates);
  }

  Future<void> deactivateBarber(String barberId) async {
    await _deleteData('barbers/${Uri.encodeComponent(barberId)}');
  }

  Future<BarberWeeklySchedule> getBarberSchedules(String barberId) async {
    final data = await _getData(
      'barbers/${Uri.encodeComponent(barberId)}/schedules',
    );
    try {
      return BarberWeeklySchedule.fromJson(jsonObject(data));
    } on FormatException {
      throw const AuthException(
        'Respons jadwal barber dari server tidak valid.',
      );
    }
  }

  Future<void> createBarberSchedule(
    String barberId, {
    required int dayOfWeek,
    required String startTime,
    required String endTime,
  }) async {
    await _postData('barbers/${Uri.encodeComponent(barberId)}/schedules', {
      'day_of_week': dayOfWeek,
      'start_time': startTime,
      'end_time': endTime,
      'is_available': true,
    });
  }

  Future<void> updateBarberSchedule(
    String barberId,
    String scheduleId, {
    required int dayOfWeek,
    required String startTime,
    required String endTime,
    required bool isAvailable,
  }) async {
    await _patchData(
      'barbers/${Uri.encodeComponent(barberId)}/schedules/'
      '${Uri.encodeComponent(scheduleId)}',
      {
        'day_of_week': dayOfWeek,
        'start_time': startTime,
        'end_time': endTime,
        'is_available': isAvailable,
      },
    );
  }

  Future<void> deleteBarberSchedule(String barberId, String scheduleId) async {
    await _deleteData(
      'barbers/${Uri.encodeComponent(barberId)}/schedules/'
      '${Uri.encodeComponent(scheduleId)}',
    );
  }

  Future<List<ServiceItem>> getServices() async {
    final data = await _getData('services');
    try {
      return jsonObjectList(data)
          .map(ServiceItem.fromJson)
          .toList(growable: false);
    } on FormatException {
      throw const AuthException(
        'Respons daftar layanan dari server tidak valid.',
      );
    }
  }

  Future<void> createService(Map<String, dynamic> service) async {
    await _postData('services', service);
  }

  Future<void> updateService(
    String serviceId,
    Map<String, dynamic> updates,
  ) async {
    await _putData('services/${Uri.encodeComponent(serviceId)}', updates);
  }

  Future<void> deactivateService(String serviceId) async {
    await _deleteData(
      'services/${Uri.encodeComponent(serviceId)}',
      requireData: false,
    );
  }

  Future<List<Hairstyle>> getHairstyles() async {
    return _parseHairstyles(await _getData('hairstyles'));
  }

  Future<List<Hairstyle>> getHairstyleRecommendations({
    required String faceShape,
    required String hairType,
  }) async {
    final data = await _getUriData(
      _baseUri.resolve('hairstyles/recommendations').replace(
        queryParameters: {'face_shape': faceShape, 'hair_type': hairType},
      ),
    );
    return _parseHairstyles(data);
  }

  List<Hairstyle> _parseHairstyles(Object? data) {
    try {
      return jsonObjectList(data)
          .map(Hairstyle.fromJson)
          .toList(growable: false);
    } on FormatException {
      throw const AuthException(
        'Respons katalog gaya rambut dari server tidak valid.',
      );
    }
  }

  Future<void> createHairstyle(Map<String, dynamic> hairstyle) async {
    await _postData('hairstyles', hairstyle);
  }

  Future<void> updateHairstyle(
    String hairstyleId,
    Map<String, dynamic> updates,
  ) async {
    await _putData(
      'hairstyles/${Uri.encodeComponent(hairstyleId)}',
      updates,
    );
  }

  Future<void> deleteHairstyle(String hairstyleId) async {
    await _deleteData(
      'hairstyles/${Uri.encodeComponent(hairstyleId)}',
      requireData: false,
    );
  }

  Future<int> getLoyaltyBalance() async {
    final data = await _getData('loyalty/balance');
    try {
      return requiredJsonInt(jsonObject(data), 'balance');
    } on FormatException {
      throw const AuthException('Respons saldo poin dari server tidak valid.');
    }
  }

  Future<List<LoyaltyTransaction>> getLoyaltyHistory({
    int limit = 50,
    int offset = 0,
  }) async {
    final uri = _baseUri
        .resolve('loyalty/history')
        .replace(queryParameters: {'limit': '$limit', 'offset': '$offset'});
    final data = await _getUriData(uri);
    try {
      return jsonObjectList(jsonObject(data)['transactions'])
          .map(LoyaltyTransaction.fromJson)
          .toList(growable: false);
    } on FormatException {
      throw const AuthException('Respons riwayat poin dari server tidak valid.');
    }
  }

  Future<List<Booking>> getBookings() async {
    final data = await _getData('bookings');
    try {
      return jsonObjectList(data).map(Booking.fromJson).toList(growable: false);
    } on FormatException {
      throw const AuthException(
        'Respons daftar reservasi dari server tidak valid.',
      );
    }
  }

  Future<WalkInQueue> createWalkInQueue({
    required String customerName,
    String? phoneNumber,
    required String serviceId,
    String? barberId,
  }) async {
    final data = await _postData('queues/walk-in', {
      'customer_name': customerName,
      'phone_number': ?phoneNumber,
      'service_id': serviceId,
      'barber_id': ?barberId,
    });
    try {
      return WalkInQueue.fromJson(jsonObject(data));
    } on FormatException {
      throw const AuthException(
        'Respons pembuatan antrean walk-in dari server tidak valid.',
      );
    }
  }

  Future<void> updateBookingStatus(String bookingId, String status) async {
    await _requestData(() async {
      final token = await _readAccessToken();
      return client.patch(
        _baseUri.resolve('bookings/${Uri.encodeComponent(bookingId)}/status'),
        headers: {
          'authorization': 'Bearer $token',
          'content-type': 'application/json',
        },
        body: jsonEncode({'status': status}),
      );
    });
  }

  Future<void> checkInBookingManually(String bookingId) async {
    await _patchData(
      'bookings/${Uri.encodeComponent(bookingId)}/check-in',
      const {},
    );
  }

  Future<void> confirmCashPayment(String bookingId) async {
    await _patchData(
      'bookings/${Uri.encodeComponent(bookingId)}/payments/cash/confirm',
      const {},
    );
  }

  Future<BookingDetails> getBookingDetails(String bookingId) async {
    final data = await _getData('bookings/${Uri.encodeComponent(bookingId)}');
    try {
      return BookingDetails.fromJson(jsonObject(data));
    } on FormatException {
      throw const AuthException(
        'Respons detail reservasi dari server tidak valid.',
      );
    }
  }

  Future<BookingDetails> createBooking(CreateBookingRequest request) async {
    final data = await _requestData(() async {
      final token = await _readAccessToken();
      return client.post(
        _baseUri.resolve('bookings'),
        headers: {
          'authorization': 'Bearer $token',
          'content-type': 'application/json',
        },
        body: jsonEncode(request.toJson()),
      );
    });

    try {
      return BookingDetails.fromJson(jsonObject(data));
    } on FormatException {
      throw const AuthException(
        'Respons pembuatan reservasi dari server tidak valid.',
      );
    }
  }

  Future<List<CustomerQueue>> getMyQueues() async {
    final data = await _getData('queues/my');
    try {
      return jsonObjectList(data)
          .map(CustomerQueue.fromJson)
          .toList(growable: false);
    } on FormatException {
      throw const AuthException(
        'Respons daftar antrean dari server tidak valid.',
      );
    }
  }

  Future<List<CustomerNotification>> getNotifications({
    int limit = 50,
    int offset = 0,
  }) async {
    final uri = _baseUri
        .resolve('notifications')
        .replace(queryParameters: {'limit': '$limit', 'offset': '$offset'});
    final data = await _requestData(() async {
      final token = await _readAccessToken();
      return client.get(uri, headers: {'authorization': 'Bearer $token'});
    });

    try {
      final notificationData = jsonObject(data);
      return jsonObjectList(notificationData['notifications'])
          .map(CustomerNotification.fromJson)
          .toList(growable: false);
    } on FormatException {
      throw const AuthException(
        'Respons daftar notifikasi dari server tidak valid.',
      );
    }
  }

  Future<CustomerNotification> markNotificationAsRead(String id) async {
    final uri = _baseUri.resolve(
      'notifications/${Uri.encodeComponent(id)}/read',
    );
    final data = await _requestData(() async {
      final token = await _readAccessToken();
      return client.patch(uri, headers: {'authorization': 'Bearer $token'});
    });

    try {
      return CustomerNotification.fromJson(jsonObject(data));
    } on FormatException {
      throw const AuthException(
        'Respons pembaruan notifikasi dari server tidak valid.',
      );
    }
  }

  Future<Object?> _getData(String path) {
    return _getUriData(_baseUri.resolve(path));
  }

  Future<Object?> _postData(String path, Map<String, dynamic> body) {
    return _requestData(() async {
      final token = await _readAccessToken();
      return client.post(
        _baseUri.resolve(path),
        headers: {
          'authorization': 'Bearer $token',
          'content-type': 'application/json',
        },
        body: jsonEncode(body),
      );
    });
  }

  Future<Object?> _putData(String path, Map<String, dynamic> body) {
    return _requestData(() async {
      final token = await _readAccessToken();
      return client.put(
        _baseUri.resolve(path),
        headers: {
          'authorization': 'Bearer $token',
          'content-type': 'application/json',
        },
        body: jsonEncode(body),
      );
    });
  }

  Future<Object?> _patchData(String path, Map<String, dynamic> body) {
    return _requestData(() async {
      final token = await _readAccessToken();
      return client.patch(
        _baseUri.resolve(path),
        headers: {
          'authorization': 'Bearer $token',
          'content-type': 'application/json',
        },
        body: jsonEncode(body),
      );
    });
  }

  Future<Object?> _deleteData(String path, {bool requireData = true}) {
    return _requestData(() async {
      final token = await _readAccessToken();
      return client.delete(
        _baseUri.resolve(path),
        headers: {'authorization': 'Bearer $token'},
      );
    }, requireData: requireData);
  }

  Future<Object?> _getUriData(Uri uri) {
    return _requestData(() async {
      final token = await _readAccessToken();
      return client.get(uri, headers: {'authorization': 'Bearer $token'});
    });
  }

  Future<String> _readAccessToken() async {
    final String? token;
    try {
      token = await tokenStorage.readToken();
    } on PlatformException {
      throw const AuthException('Sesi tidak dapat diperiksa. Coba lagi.');
    }
    if (token == null || token.isEmpty) {
      throw const InvalidAuthSessionException(
        'Sesi Anda berakhir. Silakan masuk kembali.',
      );
    }
    return token;
  }

  Future<Object?> _requestData(
    Future<http.Response> Function() sendRequest, {
    bool requireData = true,
  }) async {
    final http.Response response;
    try {
      response = await sendRequest().timeout(timeout);
    } on TimeoutException {
      throw const AuthException(
        'Server terlalu lama merespons. Coba lagi sebentar lagi.',
      );
    } on http.ClientException {
      throw const AuthException(
        'Tidak dapat terhubung ke server. Periksa koneksi internet Anda.',
      );
    }

    if (response.statusCode == 401) {
      throw const InvalidAuthSessionException(
        'Sesi Anda berakhir. Silakan masuk kembali.',
      );
    }

    final Map<String, dynamic> responseBody;
    try {
      responseBody = jsonObject(jsonDecode(response.body));
    } on FormatException {
      if (response.statusCode < 200 || response.statusCode >= 300) {
        throw CustomerApiException(
          response.statusCode,
          'Permintaan gagal (HTTP ${response.statusCode}).',
        );
      }
      throw const AuthException('Respons server tidak valid. Coba lagi nanti.');
    }

    if (response.statusCode < 200 || response.statusCode >= 300) {
      final message = responseBody['message'];
      if (message is String && message.isNotEmpty) {
        throw CustomerApiException(response.statusCode, message);
      }
      throw CustomerApiException(
        response.statusCode,
        'Permintaan gagal. Coba lagi nanti.',
      );
    }
    if (responseBody['success'] != true ||
        (requireData && !responseBody.containsKey('data'))) {
      throw const AuthException('Respons server tidak valid. Coba lagi nanti.');
    }

    return responseBody['data'];
  }

  static Uri _withTrailingSlash(Uri uri) {
    final path = uri.path.endsWith('/') ? uri.path : '${uri.path}/';
    return uri.replace(path: path);
  }
}
