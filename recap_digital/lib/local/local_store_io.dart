import 'package:path/path.dart' as p;
import 'package:sqflite/sqflite.dart';

import '../models/assignment_model.dart';
import '../models/audit_log_model.dart';
import '../models/cart_model.dart';
import '../models/daily_record_model.dart';
import '../models/user_model.dart';
import 'local_store.dart';

class SqliteLocalStore implements LocalStore {
  Database? _db;

  @override
  Future<void> init() async {
    if (_db != null) return;
    final dbDir = await getDatabasesPath();
    final dbPath = p.join(dbDir, 'pentol_asik_offline_v2.db');
    _db = await openDatabase(
      dbPath,
      version: 1,
      onCreate: (db, version) async {
        await db.execute('''
          CREATE TABLE carts (
            id TEXT PRIMARY KEY,
            cart_code TEXT NOT NULL,
            cart_name TEXT NOT NULL,
            description TEXT NOT NULL,
            is_active INTEGER NOT NULL
          )
        ''');
        await db.execute('''
          CREATE TABLE vendors (
            id TEXT PRIMARY KEY,
            name TEXT NOT NULL,
            username TEXT NOT NULL,
            role TEXT NOT NULL,
            is_active INTEGER NOT NULL
          )
        ''');
        await db.execute('''
          CREATE TABLE assignments (
            id TEXT PRIMARY KEY,
            user_id TEXT NOT NULL,
            cart_id TEXT NOT NULL,
            valid_from TEXT NOT NULL,
            valid_until TEXT,
            is_active INTEGER NOT NULL
          )
        ''');
        await db.execute('''
          CREATE TABLE daily_records (
            id TEXT PRIMARY KEY,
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
            is_late INTEGER NOT NULL DEFAULT 0
          )
        ''');
        await db.execute('''
          CREATE TABLE audit_logs (
            id TEXT PRIMARY KEY,
            actor_user_id TEXT NOT NULL,
            entity_type TEXT NOT NULL,
            entity_id TEXT NOT NULL,
            action TEXT NOT NULL,
            before_json TEXT,
            after_json TEXT,
            created_at TEXT NOT NULL,
            source TEXT NOT NULL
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
  Future<List<CartModel>> getCarts() async {
    final rows = await _database.query('carts', orderBy: 'cart_code ASC');
    return rows.map(CartModel.fromJson).toList();
  }

  @override
  Future<void> upsertCart(CartModel cart) async {
    await _database.insert(
      'carts',
      cart.toJson(),
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }

  @override
  Future<List<UserModel>> getVendors() async {
    final rows = await _database.query('vendors', orderBy: 'name ASC');
    return rows.map(UserModel.fromJson).toList();
  }

  @override
  Future<void> upsertVendor(UserModel vendor) async {
    await _database.insert('vendors', {
      'id': vendor.id,
      'name': vendor.name,
      'username': vendor.username,
      'role': vendor.role.code,
      'is_active': vendor.isActive ? 1 : 0,
    }, conflictAlgorithm: ConflictAlgorithm.replace);
  }

  @override
  Future<List<VendorCartAssignmentModel>> getAssignments() async {
    final rows = await _database.query(
      'assignments',
      orderBy: 'valid_from DESC',
    );
    return rows.map(VendorCartAssignmentModel.fromJson).toList();
  }

  @override
  Future<void> upsertAssignment(VendorCartAssignmentModel assignment) async {
    await _database.insert(
      'assignments',
      assignment.toJson(),
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }

  @override
  Future<List<DailyRecordModel>> getRecords() async {
    final rows = await _database.query(
      'daily_records',
      where: 'is_void = 0',
      orderBy: 'business_date DESC, session DESC',
    );
    return rows.map(DailyRecordModel.fromJson).toList();
  }

  @override
  Future<void> upsertRecord(DailyRecordModel record) async {
    final map = record.toJson();
    map['is_late'] = record.isLate ? 1 : 0;
    await _database.insert(
      'daily_records',
      map,
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }

  @override
  Future<List<AuditLogModel>> getAuditLogs() async {
    final rows = await _database.query(
      'audit_logs',
      orderBy: 'created_at DESC',
      limit: 100,
    );
    return rows.map(AuditLogModel.fromJson).toList();
  }

  @override
  Future<void> addAuditLog(AuditLogModel log) async {
    await _database.insert(
      'audit_logs',
      log.toJson(),
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }
}

LocalStore createLocalStoreImpl() => SqliteLocalStore();
