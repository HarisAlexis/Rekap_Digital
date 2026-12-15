import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:uuid/uuid.dart';

import '../local/local_store.dart';
import '../models/audit_log_model.dart';
import '../models/cart_model.dart';
import '../models/daily_record_model.dart';
import '../utils/formatters.dart';
import 'auth_provider.dart';

class RecordsProvider extends ChangeNotifier {
  RecordsProvider({required this.auth, required LocalStore localStore})
    : _local = localStore;

  final AuthProvider auth;
  final LocalStore _local;
  final Uuid _uuid = const Uuid();

  bool _localInit = false;
  bool _loading = false;
  String? _error;
  List<CartModel> _carts = [];
  List<DailyRecordModel> _records = [];
  List<AuditLogModel> _auditLogs = [];

  bool get loading => _loading;
  String? get error => _error;
  LocalStore get localStore => _local;
  List<CartModel> get carts {
    if (auth.isVendor) {
      return List.unmodifiable(
        _carts.where((c) => auth.currentUser.assignedCartIds.contains(c.id)),
      );
    }
    return List.unmodifiable(_carts);
  }

  List<DailyRecordModel> get records {
    if (auth.isVendor) {
      return List.unmodifiable(
        _records.where(
          (r) => auth.currentUser.assignedCartIds.contains(r.cartId),
        ),
      );
    }
    return List.unmodifiable(_records);
  }

  List<AuditLogModel> get auditLogs => List.unmodifiable(_auditLogs);

  String _nowJakartaIso() {
    final jakarta = DateTime.now().toUtc().add(const Duration(hours: 7));
    String p2(int n) => n.toString().padLeft(2, '0');
    String p3(int n) => n.toString().padLeft(3, '0');
    return '${jakarta.year}-${p2(jakarta.month)}-${p2(jakarta.day)}'
        'T${p2(jakarta.hour)}:${p2(jakarta.minute)}:${p2(jakarta.second)}.${p3(jakarta.millisecond)}+07:00';
  }

  bool _computeIsLate(
    String businessDate,
    WorkSession session,
    String? depositedAt,
  ) {
    if (depositedAt == null) return false;
    final cutoff = session == WorkSession.session1 ? '14:00:00' : '20:00:00';
    final cutoffDt = DateTime.tryParse('${businessDate}T$cutoff+07:00');
    final depDt = DateTime.tryParse(depositedAt);
    if (cutoffDt == null || depDt == null) return false;
    return depDt.isAfter(cutoffDt);
  }

  Future<void> _ensureInitialized() async {
    if (!_localInit) {
      await _local.init();
      _localInit = true;
    }
    final carts = await _local.getCarts();
    if (carts.isEmpty) {
      await _local.upsertCart(
        const CartModel(
          id: 'cart-01',
          cartCode: 'GRB-01',
          cartName: 'Gerobak Alun-Alun',
          description: 'Area Taman Alun-Alun',
        ),
      );
      await _local.upsertCart(
        const CartModel(
          id: 'cart-02',
          cartCode: 'GRB-02',
          cartName: 'Gerobak Stasiun',
          description: 'Pintu Selatan Stasiun',
        ),
      );
      await _local.upsertCart(
        const CartModel(
          id: 'cart-03',
          cartCode: 'GRB-03',
          cartName: 'Gerobak Pasar Baru',
          description: 'Depan Pasar Baru',
        ),
      );
    }
  }

  Future<void> loadData() async {
    _loading = true;
    _error = null;
    notifyListeners();
    try {
      await _ensureInitialized();
      _carts = await _local.getCarts();
      _records = await _local.getRecords();
      _auditLogs = await _local.getAuditLogs();
    } catch (e) {
      _error = e.toString();
    } finally {
      _loading = false;
      notifyListeners();
    }
  }

  bool hasActiveSlot(String cartId, String businessDate, WorkSession session) {
    return _records.any(
      (r) =>
          !r.isVoid &&
          r.cartId == cartId &&
          r.businessDate == businessDate &&
          r.session == session,
    );
  }

  Future<void> createRecord({
    required String cartId,
    required String businessDate,
    required WorkSession session,
    required int salesAmount,
    required int expenseAmount,
    int? actualDeposit,
    String notes = '',
  }) async {
    auth.requireAdmin();
    if (salesAmount < 0 || expenseAmount < 0) {
      throw ArgumentError('Penjualan dan pengeluaran tidak boleh negatif');
    }
    if (actualDeposit != null && actualDeposit < 0) {
      throw ArgumentError('Setoran aktual tidak boleh negatif');
    }
    if (hasActiveSlot(cartId, businessDate, session)) {
      throw StateError(
        'Catatan ganda ditolak: gerobak, tanggal, dan sesi ini sudah tercatat.',
      );
    }

    await _ensureInitialized();
    final now = _nowJakartaIso();
    final expected = salesAmount - expenseAmount;
    final diff = actualDeposit == null ? null : actualDeposit - expected;
    final depositedAt = actualDeposit == null ? null : now;
    final record = DailyRecordModel(
      id: _uuid.v4(),
      cartId: cartId,
      businessDate: businessDate,
      session: session,
      salesAmount: salesAmount,
      expenseAmount: expenseAmount,
      expectedDeposit: expected,
      actualDeposit: actualDeposit,
      differenceAmount: diff,
      depositedAt: depositedAt,
      notes: notes.trim(),
      recordVersion: 1,
      isVoid: false,
      isLate: _computeIsLate(businessDate, session, depositedAt),
    );

    await _local.upsertRecord(record);
    await _local.addAuditLog(
      AuditLogModel(
        id: _uuid.v4(),
        actorUserId: auth.currentUser.id,
        entityType: 'daily_records',
        entityId: record.id,
        action: 'create',
        beforeJson: null,
        afterJson: jsonEncode(record.toJson()),
        createdAt: now,
        source: 'offline_local',
      ),
    );
    await loadData();
  }

  Future<void> updateRecord({
    required DailyRecordModel existing,
    required int salesAmount,
    required int expenseAmount,
    int? actualDeposit,
    String notes = '',
  }) async {
    auth.requireAdmin();
    await _ensureInitialized();
    final now = _nowJakartaIso();
    final expected = salesAmount - expenseAmount;
    final diff = actualDeposit == null ? null : actualDeposit - expected;
    final depositedAt = actualDeposit == null
        ? null
        : (existing.depositedAt ?? now);

    final updated = DailyRecordModel(
      id: existing.id,
      cartId: existing.cartId,
      businessDate: existing.businessDate,
      session: existing.session,
      salesAmount: salesAmount,
      expenseAmount: expenseAmount,
      expectedDeposit: expected,
      actualDeposit: actualDeposit,
      differenceAmount: diff,
      depositedAt: depositedAt,
      notes: notes.trim(),
      recordVersion: existing.recordVersion + 1,
      isVoid: false,
      isLate: _computeIsLate(
        existing.businessDate,
        existing.session,
        depositedAt,
      ),
    );

    await _local.upsertRecord(updated);
    await _local.addAuditLog(
      AuditLogModel(
        id: _uuid.v4(),
        actorUserId: auth.currentUser.id,
        entityType: 'daily_records',
        entityId: updated.id,
        action: 'update',
        beforeJson: jsonEncode(existing.toJson()),
        afterJson: jsonEncode(updated.toJson()),
        createdAt: now,
        source: 'offline_local',
      ),
    );
    await loadData();
  }

  Future<void> voidRecord(DailyRecordModel record) async {
    auth.requireAdmin();
    await _ensureInitialized();
    final now = _nowJakartaIso();

    final voided = DailyRecordModel(
      id: record.id,
      cartId: record.cartId,
      businessDate: record.businessDate,
      session: record.session,
      salesAmount: record.salesAmount,
      expenseAmount: record.expenseAmount,
      expectedDeposit: record.expectedDeposit,
      actualDeposit: record.actualDeposit,
      differenceAmount: record.differenceAmount,
      depositedAt: record.depositedAt,
      notes: record.notes,
      recordVersion: record.recordVersion + 1,
      isVoid: true,
      isLate: record.isLate,
    );

    await _local.upsertRecord(voided);
    await _local.addAuditLog(
      AuditLogModel(
        id: _uuid.v4(),
        actorUserId: auth.currentUser.id,
        entityType: 'daily_records',
        entityId: record.id,
        action: 'void',
        beforeJson: jsonEncode(record.toJson()),
        afterJson: jsonEncode(voided.toJson()),
        createdAt: now,
        source: 'offline_local',
      ),
    );
    await loadData();
  }
}
