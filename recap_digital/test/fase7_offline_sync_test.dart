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
  test('Fase 7: Offline Admin queue, restart persistence, idempotent sync & conflict handling', () async {
    SharedPreferences.setMockInitialValues({});
    final localStore = MemoryLocalStore();
    bool serverOnline = true;
    final processedOps = <String>{};
    final serverRecords = <Map<String, dynamic>>[];

    final client = MockClient((req) async {
      if (!serverOnline) {
        throw Exception('Offline');
      }
      if (req.url.path == '/api/health') {
        return http.Response(jsonEncode({'ok': true}), 200);
      }
      if (req.url.path == '/api/auth/login') {
        return http.Response(
          jsonEncode({
            'token': 'tok-admin',
            'user': {
              'id': 'u-admin',
              'name': 'Admin',
              'username': 'admin',
              'role': 'admin',
              'assignedCartIds': [],
            },
          }),
          200,
        );
      }
      if (req.url.path == '/api/auth/me') {
        return http.Response(
          jsonEncode({
            'user': {
              'id': 'u-admin',
              'name': 'Admin',
              'username': 'admin',
              'role': 'admin',
              'assignedCartIds': [],
            },
          }),
          200,
        );
      }
      if (req.url.path == '/api/sync/pull') {
        return http.Response(
          jsonEncode({
            'serverTime': '2026-12-14T17:00:00.000+07:00',
            'carts': [
              {
                'id': 'c1',
                'cart_code': 'GRB-01',
                'cart_name': 'Gerobak 1',
                'is_active': 1,
              },
            ],
            'dailyRecords': serverRecords,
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
          final payload = Map<String, dynamic>.from(op['payload'] as Map);
          if (processedOps.contains(opId)) {
            results.add({'operationId': opId, 'status': 'already_synced'});
            continue;
          }
          // Simulasi konflik jika nominal = 999999
          if (payload['sales_amount'] == 999999) {
            results.add({
              'operationId': opId,
              'status': 'conflict',
              'reason': 'Konflik slot pada server',
            });
            continue;
          }
          processedOps.add(opId);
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
          serverRecords.add(rec);
          results.add({
            'operationId': opId,
            'status': 'synced',
            'serverRecord': rec,
          });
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
    final auth1 = AuthProvider(apiService: api);
    await auth1.init();
    await auth1.login('admin', 'admin123');

    final prov1 = RecordsProvider(
      auth: auth1,
      apiService: api,
      localStore: localStore,
      enableConnectivityListener: false,
    );
    await prov1.loadData();

    // 1. Putus internet -> input transaksi offline
    serverOnline = false;
    await prov1.setSimulatedOffline(true);
    await prov1.createRecord(
      cartId: 'c1',
      businessDate: '2026-12-14',
      session: WorkSession.session1,
      salesAmount: 650000,
      expenseAmount: 50000,
      actualDeposit: 600000,
    );

    expect(prov1.pendingCount, 1);
    expect(prov1.records.length, 1);
    expect(auth1.syncStatus, SyncIndicatorStatus.pending);

    // 2. Tutup & buka ulang aplikasi (instance baru dengan localStore & prefs sama)
    final auth2 = AuthProvider(apiService: api);
    await auth2.init();
    final prov2 = RecordsProvider(
      auth: auth2,
      apiService: api,
      localStore: localStore,
      enableConnectivityListener: false,
    );
    await prov2.setSimulatedOffline(true);
    await prov2.loadData();

    expect(prov2.pendingCount, 1);
    expect(prov2.records.length, 1);

    // 3. Hubungkan kembali internet -> sinkronisasi otomatis tanpa duplikasi
    serverOnline = true;
    await prov2.setSimulatedOffline(false);

    expect(prov2.pendingCount, 0);
    expect(serverRecords.length, 1);
    expect(auth2.syncStatus, SyncIndicatorStatus.synced);

    // 4. Uji konflik tidak dihapus dari antrean sampai diselesaikan
    await prov2.setSimulatedOffline(true);
    await prov2.createRecord(
      cartId: 'c1',
      businessDate: '2026-12-14',
      session: WorkSession.session2,
      salesAmount: 999999,
      expenseAmount: 0,
      actualDeposit: 999999,
    );
    await prov2.setSimulatedOffline(false);
    expect(prov2.conflictCount, 1);
    expect(auth2.syncStatus, SyncIndicatorStatus.failed);

    await prov2.resolveConflictUseServer(prov2.syncQueue.first);
    expect(prov2.conflictCount, 0);
    expect(prov2.syncQueue, isEmpty);
  });

  test('Fase 7: Penjual offline hanya baca cache pribadi & cache bersih saat logout', () async {
    SharedPreferences.setMockInitialValues({});
    final localStore = MemoryLocalStore();
    bool serverOnline = true;

    final client = MockClient((req) async {
      if (!serverOnline) throw Exception('Offline');
      if (req.url.path == '/api/health') {
        return http.Response(jsonEncode({'ok': true}), 200);
      }
      if (req.url.path == '/api/auth/login') {
        return http.Response(
          jsonEncode({
            'token': 'tok-vendor',
            'user': {
              'id': 'u-v1',
              'name': 'Budi',
              'username': 'penjual1',
              'role': 'vendor',
              'assignedCartIds': ['c1'],
            },
          }),
          200,
        );
      }
      if (req.url.path == '/api/sync/pull') {
        return http.Response(
          jsonEncode({
            'serverTime': '2026-12-14T17:00:00.000+07:00',
            'carts': [
              {
                'id': 'c1',
                'cart_code': 'GRB-01',
                'cart_name': 'Gerobak 1',
                'is_active': 1,
              },
            ],
            'dailyRecords': [
              {
                'id': 'r1',
                'cart_id': 'c1',
                'business_date': '2026-12-14',
                'session': 'session_1',
                'sales_amount': 500000,
                'expense_amount': 50000,
                'expected_deposit': 450000,
                'actual_deposit': 450000,
                'difference_amount': 0,
                'record_version': 1,
                'is_void': 0,
              },
            ],
          }),
          200,
        );
      }
      return http.Response('{}', 403);
    });

    final api = ApiService(
      baseUrl: 'http://localhost:8080',
      httpClient: client,
    );
    final auth = AuthProvider(apiService: api);
    await auth.init();
    await auth.login('penjual1', 'penjual123');

    final prov = RecordsProvider(
      auth: auth,
      apiService: api,
      localStore: localStore,
      enableConnectivityListener: false,
    );
    await prov.loadData();
    expect(prov.records.length, 1);

    // Putus internet -> Penjual tetap bisa baca cache pribadinya
    serverOnline = false;
    await prov.setSimulatedOffline(true);
    await prov.loadData();
    expect(prov.records.length, 1);
    expect(prov.syncQueue, isEmpty);

    // Logout -> cache Penjual dibersihkan
    await prov.clearCacheOnLogout();
    await auth.logout();
    expect(await localStore.getRecords('u-v1'), isEmpty);
  });
}
