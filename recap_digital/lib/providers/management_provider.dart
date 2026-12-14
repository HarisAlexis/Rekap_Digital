import 'package:flutter/foundation.dart';
import 'package:uuid/uuid.dart';

import '../local/local_store.dart';
import '../models/assignment_model.dart';
import '../models/cart_model.dart';
import '../models/user_model.dart';
import '../utils/formatters.dart';
import 'auth_provider.dart';

class ManagementProvider extends ChangeNotifier {
  ManagementProvider({required this.auth, required LocalStore localStore})
    : _local = localStore;

  final AuthProvider auth;
  final LocalStore _local;
  final Uuid _uuid = const Uuid();

  bool _localInit = false;
  bool _loading = false;
  String? _error;
  List<CartModel> _carts = [];
  List<UserModel> _vendors = [];
  List<VendorCartAssignmentModel> _assignments = [];

  bool get loading => _loading;
  String? get error => _error;
  List<CartModel> get carts => List.unmodifiable(_carts);
  List<UserModel> get vendors => List.unmodifiable(_vendors);
  List<VendorCartAssignmentModel> get assignments =>
      List.unmodifiable(_assignments);

  Future<void> _ensureSeeded() async {
    if (!_localInit) {
      await _local.init();
      _localInit = true;
    }
    final existingCarts = await _local.getCarts();
    if (existingCarts.isEmpty) {
      await _local.upsertCart(
        const CartModel(
          id: 'cart-01',
          cartCode: 'GRB-01',
          cartName: 'Gerobak Alun-Alun',
          description: 'Area Taman Alun-Alun',
        ),
      );
      await _local.upsertCart(
        const CartModel(
          id: 'cart-02',
          cartCode: 'GRB-02',
          cartName: 'Gerobak Stasiun',
          description: 'Pintu Selatan Stasiun',
        ),
      );
      await _local.upsertCart(
        const CartModel(
          id: 'cart-03',
          cartCode: 'GRB-03',
          cartName: 'Gerobak Pasar Baru',
          description: 'Depan Pasar Baru',
        ),
      );
    }
    final existingVendors = await _local.getVendors();
    if (existingVendors.isEmpty) {
      await _local.upsertVendor(
        const UserModel(
          id: 'vendor-01',
          name: 'Budi Santoso',
          username: 'penjual1',
          role: UserRole.vendor,
        ),
      );
      await _local.upsertVendor(
        const UserModel(
          id: 'vendor-02',
          name: 'Siti Aminah',
          username: 'penjual2',
          role: UserRole.vendor,
        ),
      );
      final today = todayJakartaDate();
      await _local.upsertAssignment(
        VendorCartAssignmentModel(
          id: 'assign-01',
          userId: 'vendor-01',
          cartId: 'cart-01',
          validFrom: today,
        ),
      );
      await _local.upsertAssignment(
        VendorCartAssignmentModel(
          id: 'assign-02',
          userId: 'vendor-02',
          cartId: 'cart-02',
          validFrom: today,
        ),
      );
    }
  }

  Future<void> loadAll() async {
    _loading = true;
    _error = null;
    notifyListeners();
    try {
      await _ensureSeeded();
      _carts = await _local.getCarts();
      _vendors = await _local.getVendors();
      _assignments = await _local.getAssignments();
    } catch (e) {
      _error = e.toString();
    } finally {
      _loading = false;
      notifyListeners();
    }
  }

  Future<void> addCart({
    required String cartCode,
    required String cartName,
    String description = '',
  }) async {
    auth.requireAdmin();
    await _ensureSeeded();
    await _local.upsertCart(
      CartModel(
        id: _uuid.v4(),
        cartCode: cartCode.trim(),
        cartName: cartName.trim(),
        description: description.trim(),
      ),
    );
    await loadAll();
  }

  Future<void> updateCart(
    String cartId, {
    String? cartCode,
    String? cartName,
    String? description,
    bool? isActive,
  }) async {
    auth.requireAdmin();
    await _ensureSeeded();
    final idx = _carts.indexWhere((c) => c.id == cartId);
    if (idx < 0) return;
    final old = _carts[idx];
    await _local.upsertCart(
      CartModel(
        id: old.id,
        cartCode: cartCode ?? old.cartCode,
        cartName: cartName ?? old.cartName,
        description: description ?? old.description,
        isActive: isActive ?? old.isActive,
      ),
    );
    await loadAll();
  }

  Future<void> addVendor({
    required String name,
    required String username,
    required String password,
  }) async {
    auth.requireAdmin();
    await _ensureSeeded();
    await _local.upsertVendor(
      UserModel(
        id: _uuid.v4(),
        name: name.trim(),
        username: username.trim(),
        role: UserRole.vendor,
      ),
    );
    await loadAll();
  }

  Future<void> toggleVendorActive(UserModel vendor) async {
    auth.requireAdmin();
    await _ensureSeeded();
    await _local.upsertVendor(
      UserModel(
        id: vendor.id,
        name: vendor.name,
        username: vendor.username,
        role: vendor.role,
        isActive: !vendor.isActive,
        assignedCartIds: vendor.assignedCartIds,
      ),
    );
    await loadAll();
  }

  Future<void> assignCart({
    required String userId,
    required String cartId,
  }) async {
    auth.requireAdmin();
    await _ensureSeeded();
    await _local.upsertAssignment(
      VendorCartAssignmentModel(
        id: _uuid.v4(),
        userId: userId,
        cartId: cartId,
        validFrom: todayJakartaDate(),
        isActive: true,
      ),
    );
    await loadAll();
  }

  Future<void> deactivateAssignment(String assignmentId) async {
    auth.requireAdmin();
    await _ensureSeeded();
    final idx = _assignments.indexWhere((a) => a.id == assignmentId);
    if (idx < 0) return;
    final old = _assignments[idx];
    await _local.upsertAssignment(
      VendorCartAssignmentModel(
        id: old.id,
        userId: old.userId,
        cartId: old.cartId,
        validFrom: old.validFrom,
        validUntil: todayJakartaDate(),
        isActive: false,
      ),
    );
    await loadAll();
  }
}
