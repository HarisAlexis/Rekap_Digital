class AuditLogModel {
  const AuditLogModel({
    required this.id,
    required this.actorUserId,
    required this.entityType,
    required this.entityId,
    required this.action,
    this.beforeJson,
    this.afterJson,
    required this.createdAt,
    required this.source,
  });

  final String id;
  final String actorUserId;
  final String entityType;
  final String entityId;
  final String action;
  final String? beforeJson;
  final String? afterJson;
  final String createdAt;
  final String source;

  factory AuditLogModel.fromJson(Map<String, dynamic> json) {
    return AuditLogModel(
      id: json['id'] as String,
      actorUserId: (json['actor_user_id'] ?? '') as String,
      entityType: (json['entity_type'] ?? '') as String,
      entityId: (json['entity_id'] ?? '') as String,
      action: (json['action'] ?? '') as String,
      beforeJson: json['before_json'] as String?,
      afterJson: json['after_json'] as String?,
      createdAt: (json['created_at'] ?? '') as String,
      source: (json['source'] ?? 'offline_local') as String,
    );
  }

  Map<String, dynamic> toJson() => {
    'id': id,
    'actor_user_id': actorUserId,
    'entity_type': entityType,
    'entity_id': entityId,
    'action': action,
    'before_json': beforeJson,
    'after_json': afterJson,
    'created_at': createdAt,
    'source': source,
  };
}
