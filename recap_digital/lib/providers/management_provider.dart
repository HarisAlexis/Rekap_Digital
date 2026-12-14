import 'package:flutter/foundation.dart';

import '../models/assignment_model.dart';
import '../models/cart_model.dart';
import '../models/user_model.dart';
import '../services/api_service.dart';
import 'auth_provider.dart';

class ManagementProvider extends ChangeNotifier {
  ManagementProvider({required AuthProvider auth, ApiService? apiService})
    : _auth = auth,
      _api = apiService ?? ApiService(baseUrl: auth.apiBaseUrl);

  final AuthProvider _auth;
  final ApiService _api;

  bool _loading = false;
  String? _error;
  List<CartModel> _carts = [];
  List<UserModel> _users = [];
  List<VendorCartAssignmentModel> _assignments = [];

  bool get loading => _loading;
  String? get error => _error;
  List<CartModel> get carts => List.unmodifiable(_carts);
  List<UserModel> get vendors =>
      List.unmodifiable(_users.where((u) => u.isVendor));
  List<VendorCartAssignmentModel> get assignments =>
      List.unmodifiable(_assignments);

  Future<void> loadAll() async {
    _auth.requireAdmin();
    final token = _auth.token;
    if (token == null) return;
    _api.updateBaseUrl(_auth.apiBaseUrl);

    _loading = true;
    _error = null;
    notifyListeners();
    try {
      final results = await Future.wait([
        _api.fetchCarts(token),
        _api.fetchUsers(token),
        _api.fetchAssignments(token),
      ]);
      _carts = results[0] as List<CartModel>;
      _users = results[1] as List<UserModel>;
      _assignments = results[2] as List<VendorCartAssignmentModel>;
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
    _auth.requireAdmin();
    _api.updateBaseUrl(_auth.apiBaseUrl);
    await _api.createCart(
      _auth.token!,
      cartCode: cartCode,
      cartName: cartName,
      description: description,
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
    _auth.requireAdmin();
    _api.updateBaseUrl(_auth.apiBaseUrl);
    await _api.updateCart(
      _auth.token!,
      cartId,
      cartCode: cartCode,
      cartName: cartName,
      description: description,
      isActive: isActive,
    );
    await loadAll();
  }

  Future<void> addVendor({
    required String name,
    required String username,
    required String password,
  }) async {
    _auth.requireAdmin();
    _api.updateBaseUrl(_auth.apiBaseUrl);
    await _api.createVendorUser(
      _auth.token!,
      name: name,
      username: username,
      password: password,
    );
    await loadAll();
  }

  Future<void> toggleVendorActive(UserModel vendor) async {
    _auth.requireAdmin();
    _api.updateBaseUrl(_auth.apiBaseUrl);
    await _api.updateUser(_auth.token!, vendor.id, isActive: !vendor.isActive);
    await loadAll();
  }

  Future<void> assignCart({
    required String userId,
    required String cartId,
  }) async {
    _auth.requireAdmin();
    _api.updateBaseUrl(_auth.apiBaseUrl);
    await _api.createAssignment(_auth.token!, userId: userId, cartId: cartId);
    await loadAll();
  }

  Future<void> deactivateAssignment(String assignmentId) async {
    _auth.requireAdmin();
    _api.updateBaseUrl(_auth.apiBaseUrl);
    await _api.deactivateAssignment(_auth.token!, assignmentId);
    await loadAll();
  }
}
