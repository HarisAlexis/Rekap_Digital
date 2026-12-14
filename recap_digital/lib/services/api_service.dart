import 'dart:convert';

import 'package:http/http.dart' as http;

import '../models/assignment_model.dart';
import '../models/audit_log_model.dart';
import '../models/cart_model.dart';
import '../models/daily_record_model.dart';
import '../models/sync_operation_model.dart';
import '../models/user_model.dart';

class ApiException implements Exception {
  ApiException(this.statusCode, this.message);
  final int statusCode;
  final String message;

  @override
  String toString() => message;
}

class AuthSessionResponse {
  AuthSessionResponse({required this.token, required this.user});
  final String token;
  final UserModel user;
}

class SyncPullResponse {
  SyncPullResponse({
    required this.serverTime,
    required this.carts,
    required this.dailyRecords,
  });

  final String serverTime;
  final List<CartModel> carts;
  final List<DailyRecordModel> dailyRecords;
}

class SyncPushItemResult {
  SyncPushItemResult({
    required this.operationId,
    required this.status,
    this.reason,
    this.serverRecord,
  });

  final String operationId;
  final String status; // 'synced' | 'already_synced' | 'conflict' | 'rejected'
  final String? reason;
  final DailyRecordModel? serverRecord;

  factory SyncPushItemResult.fromJson(Map<String, dynamic> json) {
    return SyncPushItemResult(
      operationId: (json['operationId'] ?? '') as String,
      status: (json['status'] ?? 'rejected') as String,
      reason: json['reason'] as String?,
      serverRecord: json['serverRecord'] is Map
          ? DailyRecordModel.fromJson(
              Map<String, dynamic>.from(json['serverRecord'] as Map),
            )
          : null,
    );
  }
}

class ApiService {
  ApiService({required String baseUrl, http.Client? httpClient})
    : _baseUrl = _normalizeUrl(baseUrl),
      _client = httpClient ?? http.Client();

  String _baseUrl;
  final http.Client _client;
  static const _timeout = Duration(seconds: 8);

  String get baseUrl => _baseUrl;

  static String _normalizeUrl(String url) =>
      url.trim().replaceAll(RegExp(r'/+$'), '');

  void updateBaseUrl(String url) {
    _baseUrl = _normalizeUrl(url);
  }

  Uri _uri(String path) => Uri.parse('$_baseUrl$path');

  Map<String, String> _headers([String? token]) => {
    'Content-Type': 'application/json',
    if (token != null && token.isNotEmpty) 'Authorization': 'Bearer $token',
  };

  Future<bool> checkHealth() async {
    try {
      final res = await _client
          .get(_uri('/api/health'))
          .timeout(const Duration(seconds: 4));
      return res.statusCode == 200;
    } catch (_) {
      return false;
    }
  }

  Future<AuthSessionResponse> login(String username, String password) async {
    final res = await _client
        .post(
          _uri('/api/auth/login'),
          headers: _headers(),
          body: jsonEncode({'username': username.trim(), 'password': password}),
        )
        .timeout(_timeout);
    final data = _decode(res);
    if (res.statusCode != 200) {
      throw ApiException(
        res.statusCode,
        (data['error'] ?? 'Login gagal (${res.statusCode})') as String,
      );
    }
    return AuthSessionResponse(
      token: data['token'] as String,
      user: UserModel.fromJson(Map<String, dynamic>.from(data['user'] as Map)),
    );
  }

  Future<UserModel> fetchMe(String token) async {
    final res = await _client
        .get(_uri('/api/auth/me'), headers: _headers(token))
        .timeout(_timeout);
    final data = _decode(res);
    if (res.statusCode != 200) {
      throw ApiException(
        res.statusCode,
        (data['error'] ?? 'Sesi tidak valid (${res.statusCode})') as String,
      );
    }
    return UserModel.fromJson(Map<String, dynamic>.from(data['user'] as Map));
  }

  Future<List<CartModel>> fetchCarts(String token) async {
    final res = await _client
        .get(_uri('/api/carts'), headers: _headers(token))
        .timeout(_timeout);
    final data = _decode(res);
    if (res.statusCode != 200) {
      throw ApiException(
        res.statusCode,
        (data['error'] ?? 'Gagal memuat data gerobak') as String,
      );
    }
    return (data['data'] as List? ?? const [])
        .map((e) => CartModel.fromJson(Map<String, dynamic>.from(e as Map)))
        .toList();
  }

  Future<CartModel> createCart(
    String token, {
    required String cartCode,
    required String cartName,
    String description = '',
  }) async {
    final res = await _client
        .post(
          _uri('/api/carts'),
          headers: _headers(token),
          body: jsonEncode({
            'cart_code': cartCode,
            'cart_name': cartName,
            'description': description,
          }),
        )
        .timeout(_timeout);
    final data = _decode(res);
    if (res.statusCode != 201) {
      throw ApiException(
        res.statusCode,
        (data['error'] ?? 'Gagal menambah gerobak') as String,
      );
    }
    return CartModel.fromJson(Map<String, dynamic>.from(data['data'] as Map));
  }

  Future<CartModel> updateCart(
    String token,
    String cartId, {
    String? cartCode,
    String? cartName,
    String? description,
    bool? isActive,
  }) async {
    final res = await _client
        .put(
          _uri('/api/carts/$cartId'),
          headers: _headers(token),
          body: jsonEncode({
            'cart_code': ?cartCode,
            'cart_name': ?cartName,
            'description': ?description,
            if (isActive != null) 'is_active': isActive ? 1 : 0,
          }),
        )
        .timeout(_timeout);
    final data = _decode(res);
    if (res.statusCode != 200) {
      throw ApiException(
        res.statusCode,
        (data['error'] ?? 'Gagal mengubah gerobak') as String,
      );
    }
    return CartModel.fromJson(Map<String, dynamic>.from(data['data'] as Map));
  }

  Future<List<UserModel>> fetchUsers(String token) async {
    final res = await _client
        .get(_uri('/api/users'), headers: _headers(token))
        .timeout(_timeout);
    final data = _decode(res);
    if (res.statusCode != 200) {
      throw ApiException(
        res.statusCode,
        (data['error'] ?? 'Gagal memuat daftar pengguna') as String,
      );
    }
    return (data['data'] as List? ?? const [])
        .map((e) => UserModel.fromJson(Map<String, dynamic>.from(e as Map)))
        .toList();
  }

  Future<UserModel> createVendorUser(
    String token, {
    required String name,
    required String username,
    required String password,
  }) async {
    final res = await _client
        .post(
          _uri('/api/users'),
          headers: _headers(token),
          body: jsonEncode({
            'name': name,
            'username': username,
            'password': password,
            'role': 'vendor',
          }),
        )
        .timeout(_timeout);
    final data = _decode(res);
    if (res.statusCode != 201) {
      throw ApiException(
        res.statusCode,
        (data['error'] ?? 'Gagal membuat akun penjual') as String,
      );
    }
    return UserModel.fromJson(Map<String, dynamic>.from(data['data'] as Map));
  }

  Future<UserModel> updateUser(
    String token,
    String userId, {
    String? name,
    bool? isActive,
  }) async {
    final res = await _client
        .put(
          _uri('/api/users/$userId'),
          headers: _headers(token),
          body: jsonEncode({
            'name': ?name,
            if (isActive != null) 'is_active': isActive ? 1 : 0,
          }),
        )
        .timeout(_timeout);
    final data = _decode(res);
    if (res.statusCode != 200) {
      throw ApiException(
        res.statusCode,
        (data['error'] ?? 'Gagal mengubah akun penjual') as String,
      );
    }
    return UserModel.fromJson(Map<String, dynamic>.from(data['data'] as Map));
  }

  Future<List<VendorCartAssignmentModel>> fetchAssignments(String token) async {
    final res = await _client
        .get(_uri('/api/assignments'), headers: _headers(token))
        .timeout(_timeout);
    final data = _decode(res);
    if (res.statusCode != 200) {
      throw ApiException(
        res.statusCode,
        (data['error'] ?? 'Gagal memuat penugasan') as String,
      );
    }
    return (data['data'] as List? ?? const [])
        .map(
          (e) => VendorCartAssignmentModel.fromJson(
            Map<String, dynamic>.from(e as Map),
          ),
        )
        .toList();
  }

  Future<VendorCartAssignmentModel> createAssignment(
    String token, {
    required String userId,
    required String cartId,
  }) async {
    final res = await _client
        .post(
          _uri('/api/assignments'),
          headers: _headers(token),
          body: jsonEncode({'user_id': userId, 'cart_id': cartId}),
        )
        .timeout(_timeout);
    final data = _decode(res);
    if (res.statusCode != 201) {
      throw ApiException(
        res.statusCode,
        (data['error'] ?? 'Gagal menugaskan gerobak') as String,
      );
    }
    return VendorCartAssignmentModel.fromJson(
      Map<String, dynamic>.from(data['data'] as Map),
    );
  }

  Future<List<DailyRecordModel>> fetchRecords(
    String token, {
    String? cartId,
    String? date,
  }) async {
    final query = <String, String>{'cartId': ?cartId, 'date': ?date};
    final uri = _uri('/api/records')
        .replace(queryParameters: query.isEmpty ? null : query);
    final res = await _client
        .get(uri, headers: _headers(token))
        .timeout(_timeout);
    final data = _decode(res);
    if (res.statusCode != 200) {
      throw ApiException(
        res.statusCode,
        (data['error'] ?? 'Gagal memuat catatan harian') as String,
      );
    }
    return (data['data'] as List? ?? const [])
        .map(
          (e) => DailyRecordModel.fromJson(Map<String, dynamic>.from(e as Map)),
        )
        .toList();
  }

  Future<DailyRecordModel> createRecord(
    String token, {
    required String id,
    required String cartId,
    required String businessDate,
    required String session,
    required int salesAmount,
    required int expenseAmount,
    int? actualDeposit,
    String notes = '',
  }) async {
    final res = await _client
        .post(
          _uri('/api/records'),
          headers: _headers(token),
          body: jsonEncode({
            'id': id,
            'cart_id': cartId,
            'business_date': businessDate,
            'session': session,
            'sales_amount': salesAmount,
            'expense_amount': expenseAmount,
            'actual_deposit': actualDeposit,
            'notes': notes,
          }),
        )
        .timeout(_timeout);
    final data = _decode(res);
    if (res.statusCode != 201) {
      throw ApiException(
        res.statusCode,
        (data['error'] ?? 'Gagal menyimpan catatan') as String,
      );
    }
    return DailyRecordModel.fromJson(
      Map<String, dynamic>.from(data['data'] as Map),
    );
  }

  Future<DailyRecordModel> updateRecord(
    String token, {
    required String id,
    required String cartId,
    required String businessDate,
    required String session,
    required int salesAmount,
    required int expenseAmount,
    int? actualDeposit,
    String notes = '',
    required int recordVersion,
  }) async {
    final res = await _client
        .put(
          _uri('/api/records/$id'),
          headers: _headers(token),
          body: jsonEncode({
            'cart_id': cartId,
            'business_date': businessDate,
            'session': session,
            'sales_amount': salesAmount,
            'expense_amount': expenseAmount,
            'actual_deposit': actualDeposit,
            'notes': notes,
            'record_version': recordVersion,
          }),
        )
        .timeout(_timeout);
    final data = _decode(res);
    if (res.statusCode != 200) {
      throw ApiException(
        res.statusCode,
        (data['error'] ?? 'Gagal memperbarui catatan') as String,
      );
    }
    return DailyRecordModel.fromJson(
      Map<String, dynamic>.from(data['data'] as Map),
    );
  }

  Future<DailyRecordModel> voidRecord(
    String token,
    String recordId,
    int recordVersion,
  ) async {
    final res = await _client
        .post(
          _uri('/api/records/$recordId/void'),
          headers: _headers(token),
          body: jsonEncode({'record_version': recordVersion}),
        )
        .timeout(_timeout);
    final data = _decode(res);
    if (res.statusCode != 200) {
      throw ApiException(
        res.statusCode,
        (data['error'] ?? 'Gagal membatalkan catatan') as String,
      );
    }
    return DailyRecordModel.fromJson(
      Map<String, dynamic>.from(data['data'] as Map),
    );
  }

  Future<List<AuditLogModel>> fetchAuditLogs(String token) async {
    final res = await _client
        .get(_uri('/api/audit-logs'), headers: _headers(token))
        .timeout(_timeout);
    final data = _decode(res);
    if (res.statusCode != 200) {
      throw ApiException(
        res.statusCode,
        (data['error'] ?? 'Gagal memuat audit log') as String,
      );
    }
    return (data['data'] as List? ?? const [])
        .map((e) => AuditLogModel.fromJson(Map<String, dynamic>.from(e as Map)))
        .toList();
  }

  Future<VendorCartAssignmentModel> deactivateAssignment(
    String token,
    String assignmentId,
  ) async {
    final res = await _client
        .put(
          _uri('/api/assignments/$assignmentId/deactivate'),
          headers: _headers(token),
        )
        .timeout(_timeout);
    final data = _decode(res);
    if (res.statusCode != 200) {
      throw ApiException(
        res.statusCode,
        (data['error'] ?? 'Gagal menonaktifkan penugasan') as String,
      );
    }
    return VendorCartAssignmentModel.fromJson(
      Map<String, dynamic>.from(data['data'] as Map),
    );
  }

  Future<SyncPullResponse> pullSync(String token) async {
    final res = await _client
        .get(_uri('/api/sync/pull'), headers: _headers(token))
        .timeout(_timeout);
    final data = _decode(res);
    if (res.statusCode != 200) {
      throw ApiException(
        res.statusCode,
        (data['error'] ?? 'Gagal mengambil data sinkronisasi') as String,
      );
    }
    return SyncPullResponse(
      serverTime: (data['serverTime'] ?? '') as String,
      carts: (data['carts'] as List? ?? const [])
          .map((e) => CartModel.fromJson(Map<String, dynamic>.from(e as Map)))
          .toList(),
      dailyRecords: (data['dailyRecords'] as List? ?? const [])
          .map(
            (e) =>
                DailyRecordModel.fromJson(Map<String, dynamic>.from(e as Map)),
          )
          .toList(),
    );
  }

  Future<List<SyncPushItemResult>> pushSync(
    String token,
    List<SyncOperationModel> operations,
    String deviceId,
  ) async {
    final res = await _client
        .post(
          _uri('/api/sync/push'),
          headers: _headers(token),
          body: jsonEncode({
            'operations': operations.map((o) => o.toApiJson(deviceId)).toList(),
          }),
        )
        .timeout(_timeout);
    final data = _decode(res);
    if (res.statusCode != 200) {
      throw ApiException(
        res.statusCode,
        (data['error'] ?? 'Gagal mengirim antrean sinkronisasi') as String,
      );
    }
    return (data['results'] as List? ?? const [])
        .map(
          (e) =>
              SyncPushItemResult.fromJson(Map<String, dynamic>.from(e as Map)),
        )
        .toList();
  }

  Map<String, dynamic> _decode(http.Response res) {
    if (res.body.isEmpty) return {};
    try {
      final decoded = jsonDecode(res.body);
      if (decoded is Map) return Map<String, dynamic>.from(decoded);
      return {};
    } catch (_) {
      return {};
    }
  }
}
