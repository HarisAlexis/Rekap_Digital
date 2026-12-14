import '../models/cart_model.dart';
import '../models/daily_record_model.dart';
import '../models/sync_operation_model.dart';
import 'local_store.dart';

class MemoryLocalStore implements LocalStore {
  final Map<String, List<CartModel>> _carts = {};
  final Map<String, Map<String, DailyRecordModel>> _records = {};
  final Map<String, Map<String, SyncOperationModel>> _queue = {};
  final Map<String, List<SyncLogModel>> _logs = {};

  @override
  Future<void> init() async {}

  @override
  Future<void> saveCarts(String ownerUserId, List<CartModel> carts) async {
    _carts[ownerUserId] = List.of(carts);
  }

  @override
  Future<List<CartModel>> getCarts(String ownerUserId) async {
    return List.of(_carts[ownerUserId] ?? const []);
  }

  @override
  Future<void> upsertRecord(String ownerUserId, DailyRecordModel record) async {
    _records.putIfAbsent(ownerUserId, () => {})[record.id] = record;
  }

  @override
  Future<void> replaceSyncedRecords(
    String ownerUserId,
    List<DailyRecordModel> records,
    Set<String> pendingEntityIds,
  ) async {
    final map = _records.putIfAbsent(ownerUserId, () => {});
    map.removeWhere((id, _) => !pendingEntityIds.contains(id));
    for (final r in records) {
      if (!r.isVoid && !pendingEntityIds.contains(r.id)) {
        map[r.id] = r;
      }
    }
  }

  @override
  Future<List<DailyRecordModel>> getRecords(String ownerUserId) async {
    final list = (_records[ownerUserId]?.values ?? const <DailyRecordModel>[])
        .where((r) => !r.isVoid)
        .toList();
    list.sort((a, b) => b.businessDate.compareTo(a.businessDate));
    return list;
  }

  @override
  Future<void> enqueueOperation(SyncOperationModel op) async {
    _queue.putIfAbsent(op.ownerUserId, () => {})[op.id] = op;
  }

  @override
  Future<List<SyncOperationModel>> getSyncQueue(String ownerUserId) async {
    final list = (_queue[ownerUserId]?.values ?? const <SyncOperationModel>[])
        .toList();
    list.sort((a, b) => a.createdAt.compareTo(b.createdAt));
    return list;
  }

  @override
  Future<void> removeSyncOperation(String ownerUserId, String opId) async {
    _queue[ownerUserId]?.remove(opId);
  }

  @override
  Future<void> addSyncLog(String ownerUserId, SyncLogModel log) async {
    final list = _logs.putIfAbsent(ownerUserId, () => []);
    list.insert(0, log);
    if (list.length > 50) list.removeRange(50, list.length);
  }

  @override
  Future<List<SyncLogModel>> getSyncLogs(String ownerUserId) async {
    return List.of(_logs[ownerUserId] ?? const []);
  }

  @override
  Future<void> clearUserData(
    String ownerUserId, {
    bool keepPendingQueue = false,
  }) async {
    _carts.remove(ownerUserId);
    _logs.remove(ownerUserId);
    if (!keepPendingQueue) {
      _records.remove(ownerUserId);
      _queue.remove(ownerUserId);
    } else {
      final pendingIds =
          (_queue[ownerUserId]?.values ?? const <SyncOperationModel>[])
              .map((e) => e.entityId)
              .toSet();
      _records[ownerUserId]?.removeWhere((id, _) => !pendingIds.contains(id));
    }
  }
}
