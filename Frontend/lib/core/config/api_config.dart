import 'package:flutter/foundation.dart';

abstract final class ApiConfig {
  static const _configuredBaseUrl = String.fromEnvironment(
    'CUKURIN_API_BASE_URL',
  );

  static Uri get baseUri {
    final baseUrl = _configuredBaseUrl.isNotEmpty
        ? _configuredBaseUrl
        : _defaultBaseUrl;
    final uri = Uri.parse(baseUrl);
    if ((uri.scheme != 'http' && uri.scheme != 'https') || !uri.hasAuthority) {
      throw StateError('CUKURIN_API_BASE_URL harus berupa URL HTTP atau HTTPS.');
    }
    if (!kDebugMode && uri.scheme != 'https') {
      throw StateError('CUKURIN_API_BASE_URL harus menggunakan HTTPS.');
    }

    final path = uri.path.endsWith('/') ? uri.path : '${uri.path}/';
    return uri.replace(path: path);
  }

  static String get _defaultBaseUrl {
    if (!kDebugMode) {
      throw StateError(
        'CUKURIN_API_BASE_URL wajib diatur untuk build non-debug.',
      );
    }
    if (kIsWeb || defaultTargetPlatform != TargetPlatform.android) {
      return 'http://localhost:3000/api/';
    }
    return 'http://10.0.2.2:3000/api/';
  }
}
