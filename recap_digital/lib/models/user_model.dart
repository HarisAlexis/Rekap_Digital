enum UserRole {
  admin('admin', 'Admin / Pemilik'),
  vendor('vendor', 'Penjual');

  const UserRole(this.code, this.label);
  final String code;
  final String label;

  static UserRole fromCode(String code) {
    return code == 'admin' ? UserRole.admin : UserRole.vendor;
  }
}

class UserModel {
  const UserModel({
    required this.id,
    required this.name,
    required this.username,
    required this.role,
    this.isActive = true,
    this.assignedCartIds = const [],
  });

  final String id;
  final String name;
  final String username;
  final UserRole role;
  final bool isActive;
  final List<String> assignedCartIds;

  bool get isAdmin => role == UserRole.admin;
  bool get isVendor => role == UserRole.vendor;

  factory UserModel.fromJson(Map<String, dynamic> json) {
    final cartsRaw = json['assignedCartIds'] ?? json['assigned_cart_ids'];
    final cartIds = cartsRaw is List
        ? cartsRaw.map((e) => e.toString()).toList()
        : const <String>[];
    final activeRaw = json['isActive'] ?? json['is_active'];
    return UserModel(
      id: json['id'] as String,
      name: (json['name'] ?? '') as String,
      username: json['username'] as String,
      role: UserRole.fromCode(json['role'] as String),
      isActive: activeRaw == null
          ? true
          : (activeRaw == true || activeRaw == 1),
      assignedCartIds: cartIds,
    );
  }

  Map<String, dynamic> toJson() => {
    'id': id,
    'name': name,
    'username': username,
    'role': role.code,
    'isActive': isActive,
    'assignedCartIds': assignedCartIds,
  };
}
