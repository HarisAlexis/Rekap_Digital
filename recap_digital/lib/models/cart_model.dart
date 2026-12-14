class CartModel {
  const CartModel({
    required this.id,
    required this.cartCode,
    required this.cartName,
    this.description = '',
    this.isActive = true,
  });

  final String id;
  final String cartCode;
  final String cartName;
  final String description;
  final bool isActive;

  factory CartModel.fromJson(Map<String, dynamic> json) {
    final activeRaw = json['is_active'] ?? json['isActive'];
    return CartModel(
      id: json['id'] as String,
      cartCode: (json['cart_code'] ?? json['cartCode'] ?? '') as String,
      cartName: (json['cart_name'] ?? json['cartName'] ?? '') as String,
      description: (json['description'] ?? '') as String,
      isActive: activeRaw == null
          ? true
          : (activeRaw == true || activeRaw == 1),
    );
  }

  Map<String, dynamic> toJson() => {
    'id': id,
    'cart_code': cartCode,
    'cart_name': cartName,
    'description': description,
    'is_active': isActive ? 1 : 0,
  };
}
