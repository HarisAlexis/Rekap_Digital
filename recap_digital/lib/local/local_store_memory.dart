import '../models/assignment_model.dart';
import '../models/audit_log_model.dart';
import '../models/cart_model.dart';
import '../models/daily_record_model.dart';
import '../models/user_model.dart';
import 'local_store.dart';

class MemoryLocalStore implements LocalStore {
  final Map<String, CartModel> _carts = {};
  final Map<String, UserModel> _vendors = {};
  final Map<String, VendorCartAssignmentModel> _assignments = {};
  final Map<String, DailyRecordModel> _records = {};
  final List<AuditLogModel> _auditLogs = [];

  @override
  Future<void> init() async {}

  @override
  Future<List<CartModel>> getCarts() async {
    final list = _carts.values.toList();
    list.sort((a, b) => a.cartCode.compareTo(b.cartCode));
    return list;
  }

  @override
  Future<void> upsertCart(CartModel cart) async {
    _carts[cart.id] = cart;
  }

  @override
  Future<List<UserModel>> getVendors() async => _vendors.values.toList();

  @override
  Future<void> upsertVendor(UserModel vendor) async {
    _vendors[vendor.id] = vendor;
  }

  @override
  Future<List<VendorCartAssignmentModel>> getAssignments() async =>
      _assignments.values.toList();

  @override
  Future<void> upsertAssignment(VendorCartAssignmentModel assignment) async {
    _assignments[assignment.id] = assignment;
  }

  @override
  Future<List<DailyRecordModel>> getRecords() async {
    final list = _records.values.where((r) => !r.isVoid).toList();
    list.sort((a, b) => b.businessDate.compareTo(a.businessDate));
    return list;
  }

  @override
  Future<void> upsertRecord(DailyRecordModel record) async {
    _records[record.id] = record;
  }

  @override
  Future<List<AuditLogModel>> getAuditLogs() async => List.of(_auditLogs);

  @override
  Future<void> addAuditLog(AuditLogModel log) async {
    _auditLogs.insert(0, log);
    if (_auditLogs.length > 100) _auditLogs.removeRange(100, _auditLogs.length);
  }
}
