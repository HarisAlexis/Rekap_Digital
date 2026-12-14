import 'dart:async';

import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:flutter/foundation.dart';
import 'package:uuid/uuid.dart';

import '../local/local_store.dart';
import '../models/audit_log_model.dart';
import '../models/cart_model.dart';
import '../models/daily_record_model.dart';
import '../models/sync_operation_model.dart';
import '../services/api_service.dart';
import '../utils/formatters.dart';
import 'auth_provider.dart';

class RecordsProvider extends ChangeNotifier {
  RecordsProvider({
    required AuthProvider auth,
    ApiService? apiService,
    LocalStore? localStore,
    this.enableConnectivityListener = true,
  }) : _auth = auth,
       _api = apiService ?? ApiService(baseUrl: auth.apiBaseUrl),
       _local = localStore ?? createPlatformLocalStore() {
    if (enableConnectivityListener) {
      _connSub = Connectivity().onConnectivityChanged.listen((results) async {
        final hasNet = results.any((r) => r != ConnectivityResult.none);
        if (hasNet && !_simulatedOffline && _auth.isLoggedIn) {
          await syncNow();
        } else if (!hasNet) {
          _isOnline = false;
          _updateAuthIndicator();
          notifyListeners();
        }
      });
    }
  }

  final AuthProvider _auth;
  final ApiService _api;
  final LocalStore _local;
  final bool enableConnectivityListener;
  final Uuid _uuid = const Uuid();
  final String _deviceId =
      '${kIsWeb ? 'web' : defaultTargetPlatform.name}-client';

  StreamSubscription<List<ConnectivityResult>>? _connSub;

  bool _localInitialized = false;
  bool _loading = false;
  bool _isSyncing = false;
  bool _isOnline = true;
  bool _simulatedOffline = false;
  String? _error;
  String? _lastSyncError;
  List<CartModel> _carts = [];
  List<DailyRecordModel> _records = [];
  List<AuditLogModel> _auditLogs = [];
  List<SyncOperationModel> _syncQueue = [];
  List<SyncLogModel> _syncLogs = [];

  bool get loading => _loading;
  bool get isSyncing => _isSyncing;
  bool get isOnline => _isOnline && !_simulatedOffline;
  bool get simulatedOffline => _simulatedOffline;
  String? get error => _error;
  String? get lastSyncError => _lastSyncError;
  List<CartModel> get carts => List.unmodifiable(_carts);
  List<DailyRecordModel> get records => List.unmodifiable(_records);
  List<AuditLogModel> get auditLogs => List.unmodifiable(_auditLogs);
  List<SyncOperationModel> get syncQueue => List.unmodifiable(_syncQueue);
  List<SyncLogModel> get syncLogs => List.unmodifiable(_syncLogs);
  int get pendingCount =>
      _syncQueue.where((q) => q.status != 'conflict').length;
  int get conflictCount =>
      _syncQueue.where((q) => q.status == 'conflict').length;

  @override
  void dispose() {
    _connSub?.cancel();
    super.dispose();
  }

  Future<void> _ensureLocalInit() async {
    if (_localInitialized) return;
    await _local.init();
    _localInitialized = true;
  }

  String _nowJakartaIso() {
    final jakarta = DateTime.now().toUtc().add(const Duration(hours: 7));
    String p2(int n) => n.toString().padLeft(2, '0');
    String p3(int n) => n.toString().padLeft(3, '0');
    return '${jakarta.year}-${p2(jakarta.month)}-${p2(jakarta.day)}'
        'T${p2(jakarta.hour)}:${p2(jakarta.minute)}:${p2(jakarta.second)}.${p3(jakarta.millisecond)}+07:00';
  }

  Future<void> setSimulatedOffline(bool offline) async {
    _simulatedOffline = offline;
    _isOnline = !offline;
    _updateAuthIndicator();
    notifyListeners();
    if (!offline && _auth.isLoggedIn) {
      await syncNow();
    }
  }

  Future<void> _loadFromLocal(String userId) async {
    await _ensureLocalInit();
    _carts = await _local.getCarts(userId);
    _records = await _local.getRecords(userId);
    _syncQueue = _auth.isAdmin ? await _local.getSyncQueue(userId) : [];
    _syncLogs = await _local.getSyncLogs(userId);
  }

  void _updateAuthIndicator({bool justSynced = false}) {
    if (_isSyncing) {
      _auth.setSyncStatus(
        SyncIndicatorStatus.syncing,
        pendingCount: pendingCount,
      );
      return;
    }
    if (!isOnline) {
      _auth.setSyncStatus(
        pendingCount > 0
            ? SyncIndicatorStatus.pending
            : SyncIndicatorStatus.offline,
        pendingCount: pendingCount,
      );
      return;
    }
    if (_lastSyncError != null || conflictCount > 0) {
      _auth.setSyncStatus(
        SyncIndicatorStatus.failed,
        pendingCount: pendingCount,
      );
      return;
    }
    if (pendingCount > 0) {
      _auth.setSyncStatus(
        SyncIndicatorStatus.pending,
        pendingCount: pendingCount,
      );
      return;
    }
    _auth.setSyncStatus(
      justSynced ? SyncIndicatorStatus.synced : SyncIndicatorStatus.online,
      pendingCount: 0,
    );
  }

  Future<void> loadData() async {
    final user = _auth.currentUser;
    if (!_auth.isLoggedIn || user == null) return;
    _api.updateBaseUrl(_auth.apiBaseUrl);

    _loading = true;
    _error = null;
    notifyListeners();

    try {
      await _loadFromLocal(user.id);
      _loading = false;
      notifyListeners();
      await syncNow();
    } catch (e) {
      _error = e.toString();
      _loading = false;
      notifyListeners();
    }
  }

  Future<void> syncNow() async {
    final user = _auth.currentUser;
    final token = _auth.token;
    if (!_auth.isLoggedIn || user == null || token == null || _isSyncing) {
      return;
    }
    _api.updateBaseUrl(_auth.apiBaseUrl);

    if (_simulatedOffline) {
      _isOnline = false;
      _updateAuthIndicator();
      notifyListeners();
      return;
    }

    _isSyncing = true;
    _lastSyncError = null;
    _updateAuthIndicator();
    notifyListeners();

    try {
      await _ensureLocalInit();
      final reachable = await _api.checkHealth();
      if (!reachable) {
        _isOnline = false;
        _lastSyncError = 'Server tidak terjangkau (mode offline)';
        await _local.addSyncLog(
          user.id,
          SyncLogModel(
            id: _uuid.v4(),
            timestamp: _nowJakartaIso(),
            status: 'failed',
            message: 'Sinkronisasi tertunda: koneksi offline',
          ),
        );
        await _loadFromLocal(user.id);
        return;
      }
      _isOnline = true;

      // 1. Push antrean mutasi lokal (khusus Admin)
      if (user.isAdmin) {
        final queue = await _local.getSyncQueue(user.id);
        final toPush = queue.where((q) => q.status != 'conflict').toList();
        if (toPush.isNotEmpty) {
          final results = await _api.pushSync(token, toPush, _deviceId);
          int syncedCount = 0;
          int conflictNow = 0;
          for (final res in results) {
            final op = toPush.firstWhere(
              (q) => q.id == res.operationId,
              orElse: () => toPush.first,
            );
            if (res.status == 'synced' || res.status == 'already_synced') {
              await _local.removeSyncOperation(user.id, res.operationId);
              if (res.serverRecord != null && !res.serverRecord!.isVoid) {
                await _local.upsertRecord(user.id, res.serverRecord!);
              }
              syncedCount++;
            } else if (res.status == 'conflict') {
              conflictNow++;
              await _local.enqueueOperation(
                op.copyWith(
                  status: 'conflict',
                  retryCount: op.retryCount + 1,
                  lastError: res.reason ?? 'Konflik data di server',
                ),
              );
              await _local.addSyncLog(
                user.id,
                SyncLogModel(
                  id: _uuid.v4(),
                  timestamp: _nowJakartaIso(),
                  status: 'conflict',
                  message: res.reason ?? 'Konflik sinkronisasi',
                ),
              );
            } else {
              await _local.enqueueOperation(
                op.copyWith(
                  status: 'failed',
                  retryCount: op.retryCount + 1,
                  lastError: res.reason ?? 'Operasi ditolak server',
                ),
              );
              _lastSyncError = res.reason ?? 'Sebagian operasi gagal';
            }
          }
          if (syncedCount > 0) {
            await _local.addSyncLog(
              user.id,
              SyncLogModel(
                id: _uuid.v4(),
                timestamp: _nowJakartaIso(),
                status: 'success',
                message: '$syncedCount operasi berhasil disinkronkan',
              ),
            );
          }
          if (conflictNow > 0) {
            _lastSyncError =
                '$conflictNow operasi konflik (server tidak ditimpa)';
          }
        }
      }

      // 2. Pull snapshot terbaru sesuai role dari server
      final pull = await _api.pullSync(token);
      final remainingQueue = user.isAdmin
          ? await _local.getSyncQueue(user.id)
          : <SyncOperationModel>[];
      final pendingIds = remainingQueue.map((e) => e.entityId).toSet();

      await _local.saveCarts(user.id, pull.carts);
      await _local.replaceSyncedRecords(user.id, pull.dailyRecords, pendingIds);

      if (user.isAdmin) {
        _auditLogs = await _api.fetchAuditLogs(token);
      } else {
        _auditLogs = [];
      }

      await _local.addSyncLog(
        user.id,
        SyncLogModel(
          id: _uuid.v4(),
          timestamp: _nowJakartaIso(),
          status: _lastSyncError == null ? 'success' : 'conflict',
          message: _lastSyncError ?? 'Sinkronisasi data selesai',
        ),
      );

      await _loadFromLocal(user.id);
    } catch (e) {
      _lastSyncError = e.toString();
      await _local.addSyncLog(
        user.id,
        SyncLogModel(
          id: _uuid.v4(),
          timestamp: _nowJakartaIso(),
          status: 'failed',
          message: 'Sinkronisasi gagal: $e',
        ),
      );
      await _loadFromLocal(user.id);
    } finally {
      _isSyncing = false;
      _updateAuthIndicator(justSynced: _lastSyncError == null && isOnline);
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
    _auth.requireAdmin();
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

    final user = _auth.currentUser!;
    await _ensureLocalInit();
    final now = _nowJakartaIso();
    final expected = salesAmount - expenseAmount;
    final diff = actualDeposit == null ? null : actualDeposit - expected;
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
      depositedAt: actualDeposit == null ? null : now,
      notes: notes.trim(),
      recordVersion: 1,
      isVoid: false,
    );

    await _local.upsertRecord(user.id, record);
    await _local.enqueueOperation(
      SyncOperationModel(
        id: _uuid.v4(),
        ownerUserId: user.id,
        operationType: 'create',
        entityId: record.id,
        payload: {
          'id': record.id,
          'cart_id': record.cartId,
          'business_date': record.businessDate,
          'session': record.session.code,
          'sales_amount': record.salesAmount,
          'expense_amount': record.expenseAmount,
          'actual_deposit': record.actualDeposit,
          'deposited_at': record.depositedAt,
          'notes': record.notes,
          'created_at': now,
        },
        createdAt: now,
      ),
    );
    await _loadFromLocal(user.id);
    _updateAuthIndicator();
    notifyListeners();

    if (isOnline) {
      await syncNow();
    }
  }

  Future<void> updateRecord({
    required DailyRecordModel existing,
    required int salesAmount,
    required int expenseAmount,
    int? actualDeposit,
    String notes = '',
  }) async {
    _auth.requireAdmin();
    final user = _auth.currentUser!;
    await _ensureLocalInit();
    final now = _nowJakartaIso();
    final expected = salesAmount - expenseAmount;
    final diff = actualDeposit == null ? null : actualDeposit - expected;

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
      depositedAt: actualDeposit == null ? null : (existing.depositedAt ?? now),
      notes: notes.trim(),
      recordVersion: existing.recordVersion,
      isVoid: false,
    );

    await _local.upsertRecord(user.id, updated);
    await _local.enqueueOperation(
      SyncOperationModel(
        id: _uuid.v4(),
        ownerUserId: user.id,
        operationType: 'update',
        entityId: updated.id,
        baseVersion: existing.recordVersion,
        payload: {
          'id': updated.id,
          'cart_id': updated.cartId,
          'business_date': updated.businessDate,
          'session': updated.session.code,
          'sales_amount': updated.salesAmount,
          'expense_amount': updated.expenseAmount,
          'actual_deposit': updated.actualDeposit,
          'deposited_at': updated.depositedAt,
          'notes': updated.notes,
        },
        createdAt: now,
      ),
    );
    await _loadFromLocal(user.id);
    _updateAuthIndicator();
    notifyListeners();

    if (isOnline) {
      await syncNow();
    }
  }

  Future<void> voidRecord(DailyRecordModel record) async {
    _auth.requireAdmin();
    final user = _auth.currentUser!;
    await _ensureLocalInit();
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
      recordVersion: record.recordVersion,
      isVoid: true,
    );

    await _local.upsertRecord(user.id, voided);
    await _local.enqueueOperation(
      SyncOperationModel(
        id: _uuid.v4(),
        ownerUserId: user.id,
        operationType: 'void',
        entityId: record.id,
        baseVersion: record.recordVersion,
        payload: {'id': record.id},
        createdAt: now,
      ),
    );
    await _loadFromLocal(user.id);
    _updateAuthIndicator();
    notifyListeners();

    if (isOnline) {
      await syncNow();
    }
  }

  Future<void> resolveConflictUseServer(SyncOperationModel op) async {
    _auth.requireAdmin();
    final user = _auth.currentUser!;
    await _local.removeSyncOperation(user.id, op.id);
    _lastSyncError = null;
    await syncNow();
  }

  Future<void> clearCacheOnLogout({bool forceClearPending = false}) async {
    final user = _auth.currentUser;
    if (user != null) {
      await _ensureLocalInit();
      await _local.clearUserData(
        user.id,
        keepPendingQueue: user.isAdmin && !forceClearPending,
      );
    }
    _carts = [];
    _records = [];
    _auditLogs = [];
    _syncQueue = [];
    _syncLogs = [];
    _lastSyncError = null;
    notifyListeners();
  }
}
