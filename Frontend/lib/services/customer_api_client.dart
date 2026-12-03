import 'dart:async';
import 'dart:convert';

import 'package:flutter/services.dart';
import 'package:http/http.dart' as http;

import '../models/api_json.dart';
import '../models/auth_session.dart';
import '../models/barber.dart';
import '../models/booking.dart';
import '../models/booking_details.dart';
import '../models/booking_request.dart';
import '../models/barber_schedule.dart';
import '../models/customer_notification.dart';
import '../models/customer_queue.dart';
import '../models/service_item.dart';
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

  Future<List<Barber>> getAvailableBarbers({DateTime? date}) async {
    final queryParameters = <String, String>{'is_available': 'true'};
    if (date != null) {
      queryParameters['date'] =
          '${date.year.toString().padLeft(4, '0')}-'
          '${date.month.toString().padLeft(2, '0')}-'
          '${date.day.toString().padLeft(2, '0')}';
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
    Future<http.Response> Function() sendRequest,
  ) async {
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
    if (responseBody['success'] != true || !responseBody.containsKey('data')) {
      throw const AuthException('Respons server tidak valid. Coba lagi nanti.');
    }

    return responseBody['data'];
  }

  static Uri _withTrailingSlash(Uri uri) {
    final path = uri.path.endsWith('/') ? uri.path : '${uri.path}/';
    return uri.replace(path: path);
  }
}
