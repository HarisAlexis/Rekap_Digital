import 'dart:convert';

import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:recap_digital/app/pentol_asik_app.dart';
import 'package:recap_digital/local/local_store_memory.dart';
import 'package:recap_digital/models/daily_record_model.dart';
import 'package:recap_digital/providers/auth_provider.dart';
import 'package:recap_digital/services/api_service.dart';
import 'package:recap_digital/utils/formatters.dart';

ApiService _createMockApi({bool rejectMeWith401 = false}) {
  final today = todayJakartaDate();
  final client = MockClient((req) async {
    if (req.url.path == '/api/auth/login') {
      final body = jsonDecode(req.body) as Map<String, dynamic>;
      if (body['username'] == 'admin' && body['password'] == 'admin123') {
        return http.Response(
          jsonEncode({
            'token': 'tok-admin',
            'user': {
              'id': 'u-admin',
              'name': 'Admin Pentol Asik',
              'username': 'admin',
              'role': 'admin',
              'assignedCartIds': [],
            },
          }),
          200,
        );
      }
      if (body['username'] == 'penjual1' && body['password'] == 'penjual123') {
        return http.Response(
          jsonEncode({
            'token': 'tok-vendor',
            'user': {
              'id': 'u-vendor',
              'name': 'Budi Santoso',
              'username': 'penjual1',
              'role': 'vendor',
              'assignedCartIds': ['demo-cart-1'],
            },
          }),
          200,
        );
      }
      return http.Response(
        jsonEncode({'error': 'Nama pengguna atau kata sandi salah'}),
        401,
      );
    }
    if (req.url.path == '/api/auth/me') {
      if (rejectMeWith401) {
        return http.Response(jsonEncode({'error': 'Token tidak valid'}), 401);
      }
      return http.Response(
        jsonEncode({
          'user': {
            'id': 'u-vendor',
            'name': 'Budi Santoso',
            'username': 'penjual1',
            'role': 'vendor',
            'assignedCartIds': ['demo-cart-1'],
          },
        }),
        200,
      );
    }
    if (req.url.path == '/api/health') {
      return http.Response(jsonEncode({'ok': true}), 200);
    }
    if (req.url.path == '/api/sync/pull') {
      final isVendor = req.headers['Authorization'] == 'Bearer tok-vendor';
      return http.Response(
        jsonEncode({
          'serverTime': '2026-12-14T15:00:00.000+07:00',
          'carts': [
            {
              'id': 'demo-cart-1',
              'cart_code': 'GRB-01',
              'cart_name': 'Gerobak Alun-Alun',
              'is_active': 1,
            },
            if (!isVendor)
              {
                'id': 'demo-cart-2',
                'cart_code': 'GRB-02',
                'cart_name': 'Gerobak Stasiun',
                'is_active': 1,
              },
          ],
          'dailyRecords': [
            {
              'id': 'rec-1',
              'cart_id': 'demo-cart-1',
              'business_date': today,
              'session': 'session_1',
              'sales_amount': 500000,
              'expense_amount': 50000,
              'expected_deposit': 450000,
              'actual_deposit': null,
              'difference_amount': null,
              'record_version': 1,
              'is_void': 0,
              'is_late': false,
            },
            if (!isVendor)
              {
                'id': 'rec-2',
                'cart_id': 'demo-cart-2',
                'business_date': today,
                'session': 'session_1',
                'sales_amount': 400000,
                'expense_amount': 20000,
                'expected_deposit': 380000,
                'actual_deposit': 380000,
                'difference_amount': 0,
                'record_version': 1,
                'is_void': 0,
                'is_late': false,
              },
          ],
        }),
        200,
      );
    }
    if (req.url.path == '/api/carts') {
      final isVendor = req.headers['Authorization'] == 'Bearer tok-vendor';
      return http.Response(
        jsonEncode({
          'data': [
            {
              'id': 'demo-cart-1',
              'cart_code': 'GRB-01',
              'cart_name': 'Gerobak Alun-Alun',
              'is_active': 1,
            },
            if (!isVendor)
              {
                'id': 'demo-cart-2',
                'cart_code': 'GRB-02',
                'cart_name': 'Gerobak Stasiun',
                'is_active': 1,
              },
          ],
        }),
        200,
      );
    }
    if (req.url.path == '/api/records') {
      final isVendor = req.headers['Authorization'] == 'Bearer tok-vendor';
      return http.Response(
        jsonEncode({
          'data': [
            {
              'id': 'rec-1',
              'cart_id': 'demo-cart-1',
              'business_date': today,
              'session': 'session_1',
              'sales_amount': 500000,
              'expense_amount': 50000,
              'expected_deposit': 450000,
              'actual_deposit': null,
              'difference_amount': null,
              'record_version': 1,
              'is_void': 0,
              'is_late': false,
            },
            if (!isVendor)
              {
                'id': 'rec-2',
                'cart_id': 'demo-cart-2',
                'business_date': today,
                'session': 'session_1',
                'sales_amount': 400000,
                'expense_amount': 20000,
                'expected_deposit': 380000,
                'actual_deposit': 380000,
                'difference_amount': 0,
                'record_version': 1,
                'is_void': 0,
                'is_late': false,
              },
          ],
        }),
        200,
      );
    }
    if (req.url.path == '/api/audit-logs') {
      return http.Response(jsonEncode({'data': []}), 200);
    }
    return http.Response('{}', 404);
  });
  return ApiService(baseUrl: 'http://localhost:8080', httpClient: client);
}

void main() {
  setUpAll(() async {
    await initializeDateFormatting('id_ID', null);
  });

  test('Format Rupiah integer & status setoran NULL berbeda dari Rp0', () {
    expect(formatRupiah(350000), 'Rp350.000');

    const belumSetor = DailyRecordModel(
      id: '1',
      cartId: 'c1',
      businessDate: '2026-12-14',
      session: WorkSession.session1,
      salesAmount: 500000,
      expenseAmount: 50000,
      expectedDeposit: 450000,
      actualDeposit: null,
      differenceAmount: null,
    );
    expect(belumSetor.depositStatus, DepositStatus.belumSetor);
    expect(
      belumSetor.reconciliationStatus,
      ReconciliationStatus.belumDiperiksa,
    );

    const setorNol = DailyRecordModel(
      id: '2',
      cartId: 'c1',
      businessDate: '2026-12-14',
      session: WorkSession.session1,
      salesAmount: 500000,
      expenseAmount: 50000,
      expectedDeposit: 450000,
      actualDeposit: 0,
      differenceAmount: -450000,
    );
    expect(setorNol.depositStatus, DepositStatus.sudahSetor);
    expect(setorNol.reconciliationStatus, ReconciliationStatus.kurang);
  });

  testWidgets('Fase 3 & 6: Login API, Route Guard, Dashboard Admin & Penjual', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({});
    final api = _createMockApi();
    final auth = AuthProvider(apiService: api);

    await tester.pumpWidget(
      PentolAsikApp(
        authProvider: auth,
        apiService: api,
        localStore: MemoryLocalStore(),
        enableConnectivityListener: false,
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('PENTOL ASIK DIGITAL'), findsOneWidget);

    // Login Admin via API
    await tester.tap(find.text('DEMO Admin'));
    await tester.pump();
    await tester.tap(find.text('Masuk'));
    await tester.pumpAndSettle();

    expect(auth.isAdmin, isTrue);
    expect(find.text('Total Penjualan'), findsOneWidget);
    await tester.scrollUntilVisible(
      find.textContaining('Belum Setor'),
      200,
      scrollable: find.byType(Scrollable).first,
    );
    expect(find.textContaining('Belum Setor'), findsOneWidget);

    // Logout
    await tester.tap(find.byTooltip('Keluar'));
    await tester.pumpAndSettle();
    expect(auth.isLoggedIn, isFalse);

    // Login Penjual via API
    await tester.ensureVisible(find.text('DEMO Penjual'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('DEMO Penjual'));
    await tester.pump();
    await tester.tap(find.text('Masuk'));
    await tester.pumpAndSettle();

    expect(auth.isVendor, isTrue);
    expect(auth.canAccessCart('demo-cart-1'), isTrue);
    expect(auth.canAccessCart('demo-cart-2'), isFalse);
    expect(() => auth.requireAdmin(), throwsStateError);
    expect(find.textContaining('Gerobak Alun-Alun'), findsAtLeastNWidgets(1));
    expect(find.textContaining('Gerobak Stasiun'), findsNothing);
  });

  test('Fase 3: Token 401 pada /api/auth/me otomatis logout', () async {
    SharedPreferences.setMockInitialValues({
      'pentol_auth_token': 'expired-token',
      'pentol_auth_user': jsonEncode({
        'id': 'u-vendor',
        'name': 'Budi',
        'username': 'penjual1',
        'role': 'vendor',
        'assignedCartIds': ['demo-cart-1'],
      }),
    });

    final auth = AuthProvider(
      apiService: _createMockApi(rejectMeWith401: true),
    );
    await auth.init();

    expect(auth.isLoggedIn, isFalse);
  });
}
