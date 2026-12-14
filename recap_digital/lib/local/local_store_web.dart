import 'package:idb_shim/idb_browser.dart';

import '../models/cart_model.dart';
import '../models/daily_record_model.dart';
import '../models/sync_operation_model.dart';
import 'local_store.dart';

class IndexedDbLocalStore implements LocalStore {
  static const _dbName = 'pentol_asik_digital_v1';
  static const _storeName = 'kv_store';
  Database? _db;

  @override
  Future<void> init() async {
    if (_db != null) return;
    final factory = getIdbFactory();
    if (factory == null) {
      throw StateError('IndexedDB tidak tersedia pada browser ini');
    }
    _db = await factory.open(
      _dbName,
      version: 1,
      onUpgradeNeeded: (event) {
        final db = event.database;
        if (!db.objectStoreNames.contains(_storeName)) {
          db.createObjectStore(_storeName);
        }
      },
    );
  }

  Database get _database {
    final db = _db;
    if (db == null) {
      throw StateError('IndexedDbLocalStore belum diinisialisasi');
    }
    return db;
  }

  String _k(String ownerUserId, String bucket) => '${ownerUserId}__$bucket';

  Future<List<Map<String, dynamic>>> _readList(String key) async {
    final txn = _database.transaction(_storeName, idbModeReadOnly);
    final raw = await txn.objectStore(_storeName).getObject(key);
    await txn.completed;
    if (raw is List) {
      return raw.map((e) => Map<String, dynamic>.from(e as Map)).toList();
    }
    return [];
  }

  Future<void> _writeList(String key, List<Map<String, dynamic>> items) async {
    final txn = _database.transaction(_storeName, idbModeReadWrite);
    await txn.objectStore(_storeName).put(items, key);
    await txn.completed;
  }

  @override
  Future<void> saveCarts(String ownerUserId, List<CartModel> carts) async {
    await _writeList(
      _k(ownerUserId, 'carts'),
      carts.map((c) => c.toJson()).toList(),
    );
  }

  @override
  Future<List<CartModel>> getCarts(String ownerUserId) async {
    final rows = await _readList(_k(ownerUserId, 'carts'));
    return rows.map(CartModel.fromJson).toList();
  }

  @override
  Future<void> upsertRecord(String ownerUserId, DailyRecordModel record) async {
    final list = await _readList(_k(ownerUserId, 'records'));
    final idx = list.indexWhere((e) => e['id'] == record.id);
    if (idx >= 0) {
      list[idx] = record.toJson();
    } else {
      list.insert(0, record.toJson());
    }
    await _writeList(_k(ownerUserId, 'records'), list);
  }

  @override
  Future<void> replaceSyncedRecords(
    String ownerUserId,
    List<DailyRecordModel> records,
    Set<String> pendingEntityIds,
  ) async {
    final existing = await _readList(_k(ownerUserId, 'records'));
    final keptPending = existing
        .where((e) => pendingEntityIds.contains(e['id']))
        .toList();
    final merged = [
      ...keptPending,
      ...records
          .where((r) => !r.isVoid && !pendingEntityIds.contains(r.id))
          .map((r) => r.toJson()),
    ];
    await _writeList(_k(ownerUserId, 'records'), merged);
  }

  @override
  Future<List<DailyRecordModel>> getRecords(String ownerUserId) async {
    final rows = await _readList(_k(ownerUserId, 'records'));
    final list = rows
        .map(DailyRecordModel.fromJson)
        .where((r) => !r.isVoid)
        .toList();
    list.sort((a, b) => b.businessDate.compareTo(a.businessDate));
    return list;
  }

  @override
  Future<void> enqueueOperation(SyncOperationModel op) async {
    final list = await _readList(_k(op.ownerUserId, 'sync_queue'));
    final map = {
      'id': op.id,
      'owner_user_id': op.ownerUserId,
      'operation_type': op.operationType,
      'entity_id': op.entityId,
      'payload': op.payload,
      'base_version': op.baseVersion,
      'created_at': op.createdAt,
      'status': op.status,
      'retry_count': op.retryCount,
      'last_error': op.lastError,
    };
    final idx = list.indexWhere((e) => e['id'] == op.id);
    if (idx >= 0) {
      list[idx] = map;
    } else {
      list.add(map);
    }
    await _writeList(_k(op.ownerUserId, 'sync_queue'), list);
  }

  @override
  Future<List<SyncOperationModel>> getSyncQueue(String ownerUserId) async {
    final rows = await _readList(_k(ownerUserId, 'sync_queue'));
    return rows
        .map(
          (r) => SyncOperationModel(
            id: r['id'] as String,
            ownerUserId: r['owner_user_id'] as String,
            operationType: r['operation_type'] as String,
            entityId: r['entity_id'] as String,
            payload: Map<String, dynamic>.from(r['payload'] as Map),
            baseVersion: (r['base_version'] as num?)?.toInt(),
            createdAt: r['created_at'] as String,
            status: r['status'] as String,
            retryCount: (r['retry_count'] as num).toInt(),
            lastError: (r['last_error'] ?? '') as String,
          ),
        )
        .toList();
  }

  @override
  Future<void> removeSyncOperation(String ownerUserId, String opId) async {
    final list = await _readList(_k(ownerUserId, 'sync_queue'));
    list.removeWhere((e) => e['id'] == opId);
    await _writeList(_k(ownerUserId, 'sync_queue'), list);
  }

  @override
  Future<void> addSyncLog(String ownerUserId, SyncLogModel log) async {
    final list = await _readList(_k(ownerUserId, 'sync_logs'));
    list.insert(0, log.toJson());
    if (list.length > 50) list.removeRange(50, list.length);
    await _writeList(_k(ownerUserId, 'sync_logs'), list);
  }

  @override
  Future<List<SyncLogModel>> getSyncLogs(String ownerUserId) async {
    final rows = await _readList(_k(ownerUserId, 'sync_logs'));
    return rows.map(SyncLogModel.fromJson).toList();
  }

  @override
  Future<void> clearUserData(
    String ownerUserId, {
    bool keepPendingQueue = false,
  }) async {
    await _writeList(_k(ownerUserId, 'carts'), []);
    await _writeList(_k(ownerUserId, 'sync_logs'), []);
    if (!keepPendingQueue) {
      await _writeList(_k(ownerUserId, 'records'), []);
      await _writeList(_k(ownerUserId, 'sync_queue'), []);
    }
  }
}

LocalStore createLocalStoreImpl() => IndexedDbLocalStore();
