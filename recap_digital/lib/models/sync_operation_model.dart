class SyncOperationModel {
  const SyncOperationModel({
    required this.id,
    required this.ownerUserId,
    required this.operationType,
    required this.entityId,
    required this.payload,
    this.baseVersion,
    required this.createdAt,
    this.status = 'pending',
    this.retryCount = 0,
    this.lastError = '',
  });

  final String id; // UUID / idempotency key
  final String ownerUserId;
  final String operationType; // 'create' | 'update' | 'void'
  final String entityId;
  final Map<String, dynamic> payload;
  final int? baseVersion;
  final String createdAt;
  final String status; // 'pending' | 'failed' | 'conflict'
  final int retryCount;
  final String lastError;

  Map<String, dynamic> toApiJson(String deviceId) => {
    'id': id,
    'deviceId': deviceId,
    'operationType': operationType,
    'payload': payload,
    'baseVersion': ?baseVersion,
  };

  SyncOperationModel copyWith({
    String? status,
    int? retryCount,
    String? lastError,
  }) {
    return SyncOperationModel(
      id: id,
      ownerUserId: ownerUserId,
      operationType: operationType,
      entityId: entityId,
      payload: payload,
      baseVersion: baseVersion,
      createdAt: createdAt,
      status: status ?? this.status,
      retryCount: retryCount ?? this.retryCount,
      lastError: lastError ?? this.lastError,
    );
  }
}

class SyncLogModel {
  const SyncLogModel({
    required this.id,
    required this.timestamp,
    required this.status,
    required this.message,
  });

  final String id;
  final String timestamp;
  final String status; // 'success' | 'failed' | 'conflict'
  final String message;

  factory SyncLogModel.fromJson(Map<String, dynamic> json) => SyncLogModel(
    id: json['id'] as String,
    timestamp: json['timestamp'] as String,
    status: json['status'] as String,
    message: json['message'] as String,
  );

  Map<String, dynamic> toJson() => {
    'id': id,
    'timestamp': timestamp,
    'status': status,
    'message': message,
  };
}
