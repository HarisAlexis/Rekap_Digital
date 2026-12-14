class VendorCartAssignmentModel {
  const VendorCartAssignmentModel({
    required this.id,
    required this.userId,
    required this.cartId,
    required this.validFrom,
    this.validUntil,
    this.isActive = true,
  });

  final String id;
  final String userId;
  final String cartId;
  final String validFrom;
  final String? validUntil;
  final bool isActive;

  factory VendorCartAssignmentModel.fromJson(Map<String, dynamic> json) {
    final activeRaw = json['is_active'] ?? json['isActive'];
    return VendorCartAssignmentModel(
      id: json['id'] as String,
      userId: (json['user_id'] ?? json['userId'] ?? '') as String,
      cartId: (json['cart_id'] ?? json['cartId'] ?? '') as String,
      validFrom: (json['valid_from'] ?? json['validFrom'] ?? '') as String,
      validUntil: (json['valid_until'] ?? json['validUntil']) as String?,
      isActive: activeRaw == null
          ? true
          : (activeRaw == true || activeRaw == 1),
    );
  }

  Map<String, dynamic> toJson() => {
    'id': id,
    'user_id': userId,
    'cart_id': cartId,
    'valid_from': validFrom,
    'valid_until': validUntil,
    'is_active': isActive ? 1 : 0,
  };
}
