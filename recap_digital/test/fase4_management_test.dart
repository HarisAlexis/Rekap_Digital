import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:recap_digital/providers/auth_provider.dart';
import 'package:recap_digital/providers/management_provider.dart';
import 'package:recap_digital/services/api_service.dart';

void main() {
  test(
    'Fase 4: ManagementProvider CRUD gerobak, penjual, penugasan & guard admin',
    () async {
      SharedPreferences.setMockInitialValues({});
      final carts = <Map<String, dynamic>>[
        {
          'id': 'c1',
          'cart_code': 'GRB-01',
          'cart_name': 'Gerobak 1',
          'description': '',
          'is_active': 1,
        },
      ];
      final users = <Map<String, dynamic>>[
        {
          'id': 'u2',
          'name': 'Budi',
          'username': 'penjual1',
          'role': 'vendor',
          'is_active': 1,
        },
      ];
      final assignments = <Map<String, dynamic>>[];

      final client = MockClient((req) async {
        if (req.url.path == '/api/auth/login') {
          final body = jsonDecode(req.body) as Map<String, dynamic>;
          final isAdmin = body['username'] == 'admin';
          return http.Response(
            jsonEncode({
              'token': isAdmin ? 'tok-admin' : 'tok-vendor',
              'user': {
                'id': isAdmin ? 'u1' : 'u2',
                'name': isAdmin ? 'Admin' : 'Budi',
                'username': body['username'],
                'role': isAdmin ? 'admin' : 'vendor',
                'assignedCartIds': isAdmin ? [] : ['c1'],
              },
            }),
            200,
          );
        }
        if (req.url.path == '/api/carts' && req.method == 'GET') {
          return http.Response(jsonEncode({'data': carts}), 200);
        }
        if (req.url.path == '/api/carts' && req.method == 'POST') {
          final body = jsonDecode(req.body) as Map<String, dynamic>;
          carts.add({
            'id': 'c2',
            'cart_code': body['cart_code'],
            'cart_name': body['cart_name'],
            'description': body['description'] ?? '',
            'is_active': 1,
          });
          return http.Response(jsonEncode({'data': carts.last}), 201);
        }
        if (req.url.path == '/api/users' && req.method == 'GET') {
          return http.Response(jsonEncode({'data': users}), 200);
        }
        if (req.url.path == '/api/assignments' && req.method == 'GET') {
          return http.Response(jsonEncode({'data': assignments}), 200);
        }
        if (req.url.path == '/api/assignments' && req.method == 'POST') {
          final body = jsonDecode(req.body) as Map<String, dynamic>;
          assignments.add({
            'id': 'a1',
            'user_id': body['user_id'],
            'cart_id': body['cart_id'],
            'valid_from': '2026-12-14',
            'valid_until': null,
            'is_active': 1,
          });
          return http.Response(jsonEncode({'data': assignments.last}), 201);
        }
        if (req.url.path == '/api/assignments/a1/deactivate' &&
            req.method == 'PUT') {
          assignments[0]['is_active'] = 0;
          assignments[0]['valid_until'] = '2026-12-14';
          return http.Response(jsonEncode({'data': assignments[0]}), 200);
        }
        return http.Response('{}', 404);
      });

      final api = ApiService(
        baseUrl: 'http://localhost:8080',
        httpClient: client,
      );
      final auth = AuthProvider(apiService: api);
      await auth.init();

      // Penjual ditolak oleh guard
      await auth.login('penjual1', 'penjual123');
      final mgmtVendor = ManagementProvider(auth: auth, apiService: api);
      expect(() => mgmtVendor.loadAll(), throwsStateError);

      // Admin berhasil kelola gerobak & penugasan
      await auth.login('admin', 'admin123');
      final mgmt = ManagementProvider(auth: auth, apiService: api);
      await mgmt.loadAll();
      expect(mgmt.carts.length, 1);

      await mgmt.addCart(cartCode: 'GRB-02', cartName: 'Gerobak 2');
      expect(mgmt.carts.length, 2);

      await mgmt.assignCart(userId: 'u2', cartId: 'c2');
      expect(mgmt.assignments.length, 1);
      expect(mgmt.assignments.first.isActive, isTrue);

      await mgmt.deactivateAssignment('a1');
      expect(mgmt.assignments.first.isActive, isFalse);
      expect(mgmt.assignments.first.validUntil, '2026-12-14');
    },
  );
}
