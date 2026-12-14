import '../models/cart_model.dart';
import '../models/daily_record_model.dart';
import '../models/sync_operation_model.dart';
import 'local_store_stub.dart'
    if (dart.library.io) 'local_store_io.dart'
    if (dart.library.js_interop) 'local_store_web.dart'
    as impl;

abstract class LocalStore {
  Future<void> init();

  Future<void> saveCarts(String ownerUserId, List<CartModel> carts);
  Future<List<CartModel>> getCarts(String ownerUserId);

  Future<void> upsertRecord(String ownerUserId, DailyRecordModel record);
  Future<void> replaceSyncedRecords(
    String ownerUserId,
    List<DailyRecordModel> records,
    Set<String> pendingEntityIds,
  );
  Future<List<DailyRecordModel>> getRecords(String ownerUserId);

  Future<void> enqueueOperation(SyncOperationModel op);
  Future<List<SyncOperationModel>> getSyncQueue(String ownerUserId);
  Future<void> removeSyncOperation(String ownerUserId, String opId);

  Future<void> addSyncLog(String ownerUserId, SyncLogModel log);
  Future<List<SyncLogModel>> getSyncLogs(String ownerUserId);

  Future<void> clearUserData(
    String ownerUserId, {
    bool keepPendingQueue = false,
  });
}

LocalStore createPlatformLocalStore() => impl.createLocalStoreImpl();
