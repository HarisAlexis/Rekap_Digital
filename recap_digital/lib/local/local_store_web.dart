import 'dart:async';
import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

import '../models/assignment_model.dart';
import '../models/audit_log_model.dart';
import '../models/cart_model.dart';
import '../models/daily_record_model.dart';
import '../models/user_model.dart';
import 'local_store.dart';

/// Penyimpanan lokal Web berbasis SharedPreferences (localStorage) yang persisten
/// di seluruh reload/tutup browser dan bebas dari bug transaksi IndexedDB.
class WebLocalStore implements LocalStore {
  static const _prefix = 'rekap_digital_v1_';
  SharedPreferences? _prefs;
  Future<void> _writeChain = Future.value();

  @override
  Future<void> init() async {
    _prefs ??= await SharedPreferences.getInstance();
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
    final raw = _prefs!.getString('$_prefix$key');
    if (raw == null || raw.isEmpty) return [];
    try {
      final decoded = jsonDecode(raw);
      if (decoded is List) {
        return decoded.map((e) => Map<String, dynamic>.from(e as Map)).toList();
      }
    } catch (_) {}
    return [];
  }

  Future<void> _writeList(String key, List<Map<String, dynamic>> items) async {
    await init();
    await _prefs!.setString('$_prefix$key', jsonEncode(items));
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

LocalStore createLocalStoreImpl() => WebLocalStore();
