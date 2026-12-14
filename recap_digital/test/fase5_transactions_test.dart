import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:recap_digital/local/local_store_memory.dart';
import 'package:recap_digital/providers/auth_provider.dart';
import 'package:recap_digital/providers/records_provider.dart';
import 'package:recap_digital/services/api_service.dart';
import 'package:recap_digital/utils/formatters.dart';

void main() {
  test('Fase 5: RecordsProvider input, NULL deposit, duplikasi, void & guard Penjual', () async {
    SharedPreferences.setMockInitialValues({});
    final records = <Map<String, dynamic>>[];

    final client = MockClient((req) async {
      if (req.url.path == '/api/health') {
        return http.Response(jsonEncode({'ok': true}), 200);
      }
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
      if (req.url.path == '/api/sync/pull') {
        return http.Response(
          jsonEncode({
            'serverTime': '2026-12-14T15:00:00.000+07:00',
            'carts': [
              {
                'id': 'c1',
                'cart_code': 'GRB-01',
                'cart_name': 'Gerobak 1',
                'is_active': 1,
              },
            ],
            'dailyRecords': records.where((r) => r['is_void'] == 0).toList(),
          }),
          200,
        );
      }
      if (req.url.path == '/api/sync/push') {
        final body = jsonDecode(req.body) as Map<String, dynamic>;
        final ops = body['operations'] as List;
        final results = <Map<String, dynamic>>[];
        for (final op in ops) {
          final opId = op['id'] as String;
          final type = op['operationType'] as String;
          final payload = Map<String, dynamic>.from(op['payload'] as Map);
          if (type == 'create') {
            final sales = payload['sales_amount'] as int;
            final exp = payload['expense_amount'] as int;
            final actual = payload['actual_deposit'] as int?;
            final expected = sales - exp;
            final rec = {
              'id': payload['id'],
              'cart_id': payload['cart_id'],
              'business_date': payload['business_date'],
              'session': payload['session'],
              'sales_amount': sales,
              'expense_amount': exp,
              'expected_deposit': expected,
              'actual_deposit': actual,
              'difference_amount': actual == null ? null : actual - expected,
              'record_version': 1,
              'is_void': 0,
            };
            records.add(rec);
            results.add({
              'operationId': opId,
              'status': 'synced',
              'serverRecord': rec,
            });
          } else if (type == 'void') {
            records[0]['is_void'] = 1;
            results.add({
              'operationId': opId,
              'status': 'synced',
              'serverRecord': records[0],
            });
          }
        }
        return http.Response(jsonEncode({'results': results}), 200);
      }
      if (req.url.path == '/api/audit-logs') {
        return http.Response(jsonEncode({'data': []}), 200);
      }
      return http.Response('{}', 404);
    });

    final api = ApiService(
      baseUrl: 'http://localhost:8080',
      httpClient: client,
    );
    final auth = AuthProvider(apiService: api);
    await auth.init();

    // Penjual ditolak saat coba createRecord
    await auth.login('penjual1', 'penjual123');
    final vendorProv = RecordsProvider(
      auth: auth,
      apiService: api,
      localStore: MemoryLocalStore(),
      enableConnectivityListener: false,
    );
    expect(
      () => vendorProv.createRecord(
        cartId: 'c1',
        businessDate: '2026-12-14',
        session: WorkSession.session1,
        salesAmount: 100000,
        expenseAmount: 10000,
      ),
      throwsStateError,
    );

    // Admin createRecord dengan actualDeposit = null (belum setor)
    await auth.login('admin', 'admin123');
    final adminProv = RecordsProvider(
      auth: auth,
      apiService: api,
      localStore: MemoryLocalStore(),
      enableConnectivityListener: false,
    );
    await adminProv.loadData();
    await adminProv.createRecord(
      cartId: 'c1',
      businessDate: '2026-12-14',
      session: WorkSession.session1,
      salesAmount: 500000,
      expenseAmount: 50000,
      actualDeposit: null,
    );

    expect(adminProv.records.length, 1);
    expect(adminProv.records.first.depositStatus, DepositStatus.belumSetor);
    expect(adminProv.records.first.actualDeposit, isNull);

    // Duplikasi slot ditolak lokal sebelum ke API
    expect(
      () => adminProv.createRecord(
        cartId: 'c1',
        businessDate: '2026-12-14',
        session: WorkSession.session1,
        salesAmount: 600000,
        expenseAmount: 50000,
      ),
      throwsStateError,
    );

    // Void (soft delete)
    await adminProv.voidRecord(adminProv.records.first);
    expect(adminProv.records, isEmpty);
  });
}
