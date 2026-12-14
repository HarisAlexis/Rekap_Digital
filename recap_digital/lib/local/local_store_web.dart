import 'dart:async';
import 'dart:convert';

import 'package:idb_shim/idb_browser.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../models/assignment_model.dart';
import '../models/audit_log_model.dart';
import '../models/cart_model.dart';
import '../models/daily_record_model.dart';
import '../models/user_model.dart';
import 'local_store.dart';

class IndexedDbLocalStore implements LocalStore {
  static const _dbName = 'pentol_asik_offline_v3';
  static const _storeName = 'kv_json_store';
  Database? _db;
  SharedPreferences? _prefsFallback;
  Future<void> _writeChain = Future.value();

  @override
  Future<void> init() async {
    if (_db != null || _prefsFallback != null) return;
    try {
      final factory = getIdbFactory();
      if (factory != null) {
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
        return;
      }
    } catch (_) {
      // Fallback ke SharedPreferences jika IndexedDB diblokir browser
    }
    _prefsFallback = await SharedPreferences.getInstance();
  }

  Future<T> _synchronized<T>(Future<T> Function() action) {
    final completer = Completer<T>();
    _writeChain = _writeChain.then((_) async {
      try {
        completer.complete(await action());
      } catch (e, st) {
        completer.completeError(e, st);
      }
    });
    return completer.future;
  }

  Future<List<Map<String, dynamic>>> _readList(String key) async {
    await init();
    Object? raw;
    if (_db != null) {
      final txn = _db!.transaction(_storeName, idbModeReadOnly);
      raw = await txn.objectStore(_storeName).getObject(key);
      await txn.completed;
    } else {
      raw = _prefsFallback?.getString('idb_$key');
    }

    if (raw is String && raw.isNotEmpty) {
      final decoded = jsonDecode(raw);
      if (decoded is List) {
        return decoded.map((e) => Map<String, dynamic>.from(e as Map)).toList();
      }
    } else if (raw is List) {
      return raw.map((e) => Map<String, dynamic>.from(e as Map)).toList();
    }
    return [];
  }

  Future<void> _writeList(String key, List<Map<String, dynamic>> items) async {
    await init();
    final encoded = jsonEncode(items);
    if (_db != null) {
      final txn = _db!.transaction(_storeName, idbModeReadWrite);
      await txn.objectStore(_storeName).put(encoded, key);
      await txn.completed;
    } else {
      await _prefsFallback?.setString('idb_$key', encoded);
    }
  }

  Future<void> _upsertItem(String key, Map<String, dynamic> item) {
    return _synchronized(() async {
      final list = await _readList(key);
      final idx = list.indexWhere((e) => e['id'] == item['id']);
      if (idx >= 0) {
        list[idx] = item;
      } else {
        list.insert(0, item);
      }
      await _writeList(key, list);
    });
  }

  @override
  Future<List<CartModel>> getCarts() async {
    final list = (await _readList('carts')).map(CartModel.fromJson).toList();
    list.sort((a, b) => a.cartCode.compareTo(b.cartCode));
    return list;
  }

  @override
  Future<void> upsertCart(CartModel cart) =>
      _upsertItem('carts', cart.toJson());

  @override
  Future<List<UserModel>> getVendors() async {
    return (await _readList('vendors')).map(UserModel.fromJson).toList();
  }

  @override
  Future<void> upsertVendor(UserModel vendor) =>
      _upsertItem('vendors', vendor.toJson());

  @override
  Future<List<VendorCartAssignmentModel>> getAssignments() async {
    return (await _readList('assignments'))
        .map(VendorCartAssignmentModel.fromJson)
        .toList();
  }

  @override
  Future<void> upsertAssignment(VendorCartAssignmentModel assignment) =>
      _upsertItem('assignments', assignment.toJson());

  @override
  Future<List<DailyRecordModel>> getRecords() async {
    final list = (await _readList('daily_records'))
        .map(DailyRecordModel.fromJson)
        .where((r) => !r.isVoid)
        .toList();
    list.sort((a, b) => b.businessDate.compareTo(a.businessDate));
    return list;
  }

  @override
  Future<void> upsertRecord(DailyRecordModel record) =>
      _upsertItem('daily_records', record.toJson());

  @override
  Future<List<AuditLogModel>> getAuditLogs() async {
    return (await _readList('audit_logs')).map(AuditLogModel.fromJson).toList();
  }

  @override
  Future<void> addAuditLog(AuditLogModel log) {
    return _synchronized(() async {
      final list = await _readList('audit_logs');
      list.insert(0, log.toJson());
      if (list.length > 100) list.removeRange(100, list.length);
      await _writeList('audit_logs', list);
    });
  }
}

LocalStore createLocalStoreImpl() => IndexedDbLocalStore();
