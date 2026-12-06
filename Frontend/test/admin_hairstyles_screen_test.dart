import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

import 'package:cukurin/screens/admin/admin_hairstyles_screen.dart';
import 'package:cukurin/services/auth_token_storage.dart';
import 'package:cukurin/services/customer_api_client.dart';

void main() {
  testWidgets('admin can create, edit, remove and reactivate a hairstyle', (
    tester,
  ) async {
    final requests = <http.Request>[];
    final hairstyles = <Map<String, dynamic>>[];
    final client = MockClient((request) async {
      requests.add(request);
      if (request.method == 'GET' && request.url.path == '/api/hairstyles') {
        return _success(hairstyles);
      }
      if (request.method == 'POST' && request.url.path == '/api/hairstyles') {
        final payload = jsonDecode(request.body) as Map<String, dynamic>;
        expect(payload.containsKey('is_active'), isFalse);
        final hairstyle = {...payload, 'id': 'hairstyle-id', 'is_active': true};
        hairstyles.add(hairstyle);
        return _success(hairstyle);
      }
      if (request.method == 'PUT' &&
          request.url.path == '/api/hairstyles/hairstyle-id') {
        final payload = jsonDecode(request.body) as Map<String, dynamic>;
        hairstyles[0] = {...hairstyles[0], ...payload};
        return _success(hairstyles[0]);
      }
      if (request.method == 'DELETE' &&
          request.url.path == '/api/hairstyles/hairstyle-id') {
        hairstyles[0]['is_active'] = false;
        return _success(null);
      }
      throw StateError('Unexpected request: ${request.method} ${request.url}');
    });
    final apiClient = CustomerApiClient(
      client: client,
      baseUri: Uri.parse('https://api.example.test/api/'),
      tokenStorage: _MemoryTokenStorage(),
    );

    await tester.pumpWidget(
      MaterialApp(home: AdminHairstylesScreen(apiClient: apiClient)),
    );
    await tester.pumpAndSettle();
    expect(find.text('Belum ada gaya rambut di katalog.'), findsOneWidget);

    await tester.tap(find.text('Tambah gaya'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextFormField).at(0), 'Classic Quiff');
    await tester.enterText(
      find.byType(TextFormField).at(1),
      'Gaya bervolume dengan sisi rapi.',
    );
    await tester.enterText(
      find.byType(TextFormField).at(2),
      'https://images.example.test/classic-quiff.jpg',
    );
    await tester.ensureVisible(find.text('Bentuk wajah'));
    await tester.tap(find.text('Bentuk wajah'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Oval').last);
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('Jenis rambut'));
    await tester.tap(find.text('Jenis rambut'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Lurus').last);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Tambah').last);
    await tester.pumpAndSettle();

    expect(find.text('Classic Quiff'), findsOneWidget);
    expect(find.text('Gaya rambut berhasil ditambahkan.'), findsOneWidget);
    expect(
      requests.where(
        (request) =>
            request.method == 'POST' && request.url.path == '/api/hairstyles',
      ),
      hasLength(1),
    );

    await tester.pump(const Duration(seconds: 5));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('Edit').last);
    await tester.tap(find.text('Edit').last);
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextFormField).at(0), 'Modern Quiff');
    await tester.tap(find.text('Simpan'));
    await tester.pumpAndSettle();
    expect(find.text('Modern Quiff'), findsOneWidget);
    expect(requests.where((request) => request.method == 'PUT'), hasLength(1));

    await tester.pump(const Duration(seconds: 5));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('Hapus').last);
    await tester.tap(find.text('Hapus').last);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Hapus dari katalog'));
    await tester.pumpAndSettle();
    expect(
      requests.where((request) => request.method == 'DELETE'),
      hasLength(1),
    );
    expect(find.text('Nonaktif'), findsOneWidget);

    await tester.pump(const Duration(seconds: 5));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('Aktifkan').last);
    await tester.tap(find.text('Aktifkan').last);
    await tester.pumpAndSettle();
    expect(hairstyles.single['is_active'], isTrue);
    expect(requests.where((request) => request.method == 'PUT'), hasLength(2));
    expect(tester.takeException(), isNull);
    client.close();
  });
}

http.Response _success(Object? data) => http.Response(
  jsonEncode({'success': true, 'data': data}),
  200,
  headers: {'content-type': 'application/json'},
);

class _MemoryTokenStorage implements AuthTokenStorage {
  @override
  Future<String?> readToken() async => 'test-token';

  @override
  Future<void> writeToken(String token) async {}

  @override
  Future<void> clearToken() async {}
}
