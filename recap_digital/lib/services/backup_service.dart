import 'dart:convert';

import '../local/local_store.dart';
import '../models/assignment_model.dart';
import '../models/audit_log_model.dart';
import '../models/cart_model.dart';
import '../models/daily_record_model.dart';
import '../models/user_model.dart';
import '../utils/formatters.dart';
import 'file_saver.dart';

class BackupImportSummary {
  const BackupImportSummary({
    required this.cartsCount,
    required this.recordsCount,
  });

  final int cartsCount;
  final int recordsCount;
}

class BackupService {
  BackupService._();

  static Future<String> buildBackupJson(LocalStore store) async {
    await store.init();
    final carts = await store.getCarts();
    final vendors = await store.getVendors();
    final assignments = await store.getAssignments();
    final records = await store.getRecords();
    final auditLogs = await store.getAuditLogs();

    final payload = {
      'app': 'Rekap Digital',
      'version': 1,
      'exported_at': DateTime.now().toUtc().toIso8601String(),
      'carts': carts.map((c) => c.toJson()).toList(),
      'vendors': vendors.map((v) => v.toJson()).toList(),
      'assignments': assignments.map((a) => a.toJson()).toList(),
      'daily_records': records.map((r) => r.toJson()).toList(),
      'audit_logs': auditLogs.map((a) => a.toJson()).toList(),
    };
    return const JsonEncoder.withIndent('  ').convert(payload);
  }

  static Future<String> exportBackupFile(LocalStore store) async {
    final jsonStr = await buildBackupJson(store);
    final bytes = utf8.encode(jsonStr);
    final filename = 'Backup_Rekap_Digital_${todayJakartaDate()}.json';
    return saveAndShareJsonBytes(bytes, filename);
  }

  static Future<BackupImportSummary> importBackupJson(
    LocalStore store,
    String jsonText,
  ) async {
    final decoded = jsonDecode(jsonText);
    if (decoded is! Map) {
      throw const FormatException('Format berkas backup tidak valid');
    }
    final map = Map<String, dynamic>.from(decoded);
    if (map['carts'] is! List || map['daily_records'] is! List) {
      throw const FormatException(
        'Berkas backup tidak berisi data gerobak atau catatan yang valid',
      );
    }

    await store.init();
    int cartsCount = 0;
    for (final raw in map['carts'] as List) {
      final cart = CartModel.fromJson(Map<String, dynamic>.from(raw as Map));
      await store.upsertCart(cart);
      cartsCount++;
    }

    if (map['vendors'] is List) {
      for (final raw in map['vendors'] as List) {
        await store.upsertVendor(
          UserModel.fromJson(Map<String, dynamic>.from(raw as Map)),
        );
      }
    }

    if (map['assignments'] is List) {
      for (final raw in map['assignments'] as List) {
        await store.upsertAssignment(
          VendorCartAssignmentModel.fromJson(
            Map<String, dynamic>.from(raw as Map),
          ),
        );
      }
    }

    int recordsCount = 0;
    for (final raw in map['daily_records'] as List) {
      final rec = DailyRecordModel.fromJson(
        Map<String, dynamic>.from(raw as Map),
      );
      await store.upsertRecord(rec);
      recordsCount++;
    }

    if (map['audit_logs'] is List) {
      for (final raw in (map['audit_logs'] as List).reversed) {
        await store.addAuditLog(
          AuditLogModel.fromJson(Map<String, dynamic>.from(raw as Map)),
        );
      }
    }

    return BackupImportSummary(
      cartsCount: cartsCount,
      recordsCount: recordsCount,
    );
  }
}

