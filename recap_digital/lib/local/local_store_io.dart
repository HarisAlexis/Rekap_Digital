import 'dart:convert';

import 'package:path/path.dart' as p;
import 'package:sqflite/sqflite.dart';

import '../models/cart_model.dart';
import '../models/daily_record_model.dart';
import '../models/sync_operation_model.dart';
import 'local_store.dart';

class SqliteLocalStore implements LocalStore {
  Database? _db;

  @override
  Future<void> init() async {
    if (_db != null) return;
    final dbDir = await getDatabasesPath();
    final dbPath = p.join(dbDir, 'pentol_asik_local.db');
    _db = await openDatabase(
      dbPath,
      version: 1,
      onCreate: (db, version) async {
        await db.execute('''
          CREATE TABLE carts_cache (
            owner_user_id TEXT NOT NULL,
            id TEXT NOT NULL,
            cart_code TEXT NOT NULL,
            cart_name TEXT NOT NULL,
            description TEXT NOT NULL,
            is_active INTEGER NOT NULL,
            PRIMARY KEY (owner_user_id, id)
          )
        ''');
        await db.execute('''
          CREATE TABLE records_cache (
            owner_user_id TEXT NOT NULL,
            id TEXT NOT NULL,
            cart_id TEXT NOT NULL,
            business_date TEXT NOT NULL,
            session TEXT NOT NULL,
            sales_amount INTEGER NOT NULL,
            expense_amount INTEGER NOT NULL,
            expected_deposit INTEGER NOT NULL,
            actual_deposit INTEGER,
            difference_amount INTEGER,
            deposited_at TEXT,
            notes TEXT NOT NULL,
            record_version INTEGER NOT NULL,
            is_void INTEGER NOT NULL,
            is_late INTEGER NOT NULL DEFAULT 0,
            PRIMARY KEY (owner_user_id, id)
          )
        ''');
        await db.execute('''
          CREATE TABLE sync_operations_queue (
            id TEXT PRIMARY KEY,
            owner_user_id TEXT NOT NULL,
            operation_type TEXT NOT NULL,
            entity_id TEXT NOT NULL,
            payload_json TEXT NOT NULL,
            base_version INTEGER,
            created_at TEXT NOT NULL,
            status TEXT NOT NULL,
            retry_count INTEGER NOT NULL,
            last_error TEXT NOT NULL
          )
        ''');
        await db.execute('''
          CREATE TABLE sync_logs (
            id TEXT PRIMARY KEY,
            owner_user_id TEXT NOT NULL,
            timestamp TEXT NOT NULL,
            status TEXT NOT NULL,
            message TEXT NOT NULL
          )
        ''');
      },
    );
  }

  Database get _database {
    final db = _db;
    if (db == null) throw StateError('SqliteLocalStore belum diinisialisasi');
    return db;
  }

  @override
  Future<void> saveCarts(String ownerUserId, List<CartModel> carts) async {
    final batch = _database.batch();
    batch.delete(
      'carts_cache',
      where: 'owner_user_id = ?',
      whereArgs: [ownerUserId],
    );
    for (final c in carts) {
      batch.insert('carts_cache', {
        'owner_user_id': ownerUserId,
        ...c.toJson(),
      });
    }
    await batch.commit(noResult: true);
  }

  @override
  Future<List<CartModel>> getCarts(String ownerUserId) async {
    final rows = await _database.query(
      'carts_cache',
      where: 'owner_user_id = ?',
      whereArgs: [ownerUserId],
      orderBy: 'cart_code ASC',
    );
    return rows.map(CartModel.fromJson).toList();
  }

  @override
  Future<void> upsertRecord(String ownerUserId, DailyRecordModel record) async {
    final map = record.toJson();
    map['is_late'] = record.isLate ? 1 : 0;
    await _database.insert('records_cache', {
      'owner_user_id': ownerUserId,
      ...map,
    }, conflictAlgorithm: ConflictAlgorithm.replace);
  }

  @override
  Future<void> replaceSyncedRecords(
    String ownerUserId,
    List<DailyRecordModel> records,
    Set<String> pendingEntityIds,
  ) async {
    final existingRows = await _database.query(
      'records_cache',
      columns: ['id'],
      where: 'owner_user_id = ?',
      whereArgs: [ownerUserId],
    );
    final batch = _database.batch();
    for (final row in existingRows) {
      final id = row['id'] as String;
      if (!pendingEntityIds.contains(id)) {
        batch.delete(
          'records_cache',
          where: 'owner_user_id = ? AND id = ?',
          whereArgs: [ownerUserId, id],
        );
      }
    }
    for (final r in records) {
      if (!r.isVoid && !pendingEntityIds.contains(r.id)) {
        final map = r.toJson();
        map['is_late'] = r.isLate ? 1 : 0;
        batch.insert('records_cache', {
          'owner_user_id': ownerUserId,
          ...map,
        }, conflictAlgorithm: ConflictAlgorithm.replace);
      }
    }
    await batch.commit(noResult: true);
  }

  @override
  Future<List<DailyRecordModel>> getRecords(String ownerUserId) async {
    final rows = await _database.query(
      'records_cache',
      where: 'owner_user_id = ? AND is_void = 0',
      whereArgs: [ownerUserId],
      orderBy: 'business_date DESC, session DESC',
    );
    return rows.map(DailyRecordModel.fromJson).toList();
  }

  @override
  Future<void> enqueueOperation(SyncOperationModel op) async {
    await _database.insert('sync_operations_queue', {
      'id': op.id,
      'owner_user_id': op.ownerUserId,
      'operation_type': op.operationType,
      'entity_id': op.entityId,
      'payload_json': jsonEncode(op.payload),
      'base_version': op.baseVersion,
      'created_at': op.createdAt,
      'status': op.status,
      'retry_count': op.retryCount,
      'last_error': op.lastError,
    }, conflictAlgorithm: ConflictAlgorithm.replace);
  }

  @override
  Future<List<SyncOperationModel>> getSyncQueue(String ownerUserId) async {
    final rows = await _database.query(
      'sync_operations_queue',
      where: 'owner_user_id = ?',
      whereArgs: [ownerUserId],
      orderBy: 'created_at ASC',
    );
    return rows
        .map(
          (r) => SyncOperationModel(
            id: r['id'] as String,
            ownerUserId: r['owner_user_id'] as String,
            operationType: r['operation_type'] as String,
            entityId: r['entity_id'] as String,
            payload: Map<String, dynamic>.from(
              jsonDecode(r['payload_json'] as String) as Map,
            ),
            baseVersion: r['base_version'] as int?,
            createdAt: r['created_at'] as String,
            status: r['status'] as String,
            retryCount: r['retry_count'] as int,
            lastError: r['last_error'] as String,
          ),
        )
        .toList();
  }

  @override
  Future<void> removeSyncOperation(String ownerUserId, String opId) async {
    await _database.delete(
      'sync_operations_queue',
      where: 'owner_user_id = ? AND id = ?',
      whereArgs: [ownerUserId, opId],
    );
  }

  @override
  Future<void> addSyncLog(String ownerUserId, SyncLogModel log) async {
    await _database.insert('sync_logs', {
      'id': log.id,
      'owner_user_id': ownerUserId,
      'timestamp': log.timestamp,
      'status': log.status,
      'message': log.message,
    }, conflictAlgorithm: ConflictAlgorithm.replace);
  }

  @override
  Future<List<SyncLogModel>> getSyncLogs(String ownerUserId) async {
    final rows = await _database.query(
      'sync_logs',
      where: 'owner_user_id = ?',
      whereArgs: [ownerUserId],
      orderBy: 'timestamp DESC',
      limit: 50,
    );
    return rows.map(SyncLogModel.fromJson).toList();
  }

  @override
  Future<void> clearUserData(
    String ownerUserId, {
    bool keepPendingQueue = false,
  }) async {
    final batch = _database.batch();
    batch.delete(
      'carts_cache',
      where: 'owner_user_id = ?',
      whereArgs: [ownerUserId],
    );
    batch.delete(
      'sync_logs',
      where: 'owner_user_id = ?',
      whereArgs: [ownerUserId],
    );
    if (!keepPendingQueue) {
      batch.delete(
        'records_cache',
        where: 'owner_user_id = ?',
        whereArgs: [ownerUserId],
      );
      batch.delete(
        'sync_operations_queue',
        where: 'owner_user_id = ?',
        whereArgs: [ownerUserId],
      );
    }
    await batch.commit(noResult: true);
  }
}

LocalStore createLocalStoreImpl() => SqliteLocalStore();
