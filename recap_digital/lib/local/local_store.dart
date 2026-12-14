import '../models/assignment_model.dart';
import '../models/audit_log_model.dart';
import '../models/cart_model.dart';
import '../models/daily_record_model.dart';
import '../models/user_model.dart';
import 'local_store_stub.dart'
    if (dart.library.io) 'local_store_io.dart'
    if (dart.library.js_interop) 'local_store_web.dart'
    as impl;

abstract class LocalStore {
  Future<void> init();

  Future<List<CartModel>> getCarts();
  Future<void> upsertCart(CartModel cart);

  Future<List<UserModel>> getVendors();
  Future<void> upsertVendor(UserModel vendor);

  Future<List<VendorCartAssignmentModel>> getAssignments();
  Future<void> upsertAssignment(VendorCartAssignmentModel assignment);

  Future<List<DailyRecordModel>> getRecords();
  Future<void> upsertRecord(DailyRecordModel record);

  Future<List<AuditLogModel>> getAuditLogs();
  Future<void> addAuditLog(AuditLogModel log);
}

LocalStore createPlatformLocalStore() => impl.createLocalStoreImpl();
