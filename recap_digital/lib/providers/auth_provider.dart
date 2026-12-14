import 'package:flutter/foundation.dart';

import '../models/user_model.dart';
import '../utils/formatters.dart';

/// Provider identitas lokal tanpa login/server (Mode Standalone Offline).
class AuthProvider extends ChangeNotifier {
  AuthProvider();

  static const _localAdmin = UserModel(
    id: 'local-admin',
    name: 'Admin Pentol Asik',
    username: 'admin',
    role: UserRole.admin,
  );

  bool _initialized = false;
  UserModel _currentUser = _localAdmin;

  bool get initialized => _initialized;
  UserModel get currentUser => _currentUser;
  bool get isLoggedIn => true;
  bool get isAdmin => _currentUser.isAdmin;
  bool get isVendor => _currentUser.isVendor;
  SyncIndicatorStatus get syncStatus => SyncIndicatorStatus.offline;

  Future<void> init() async {
    _initialized = true;
    notifyListeners();
  }

  void switchToAdmin() {
    _currentUser = _localAdmin;
    notifyListeners();
  }

  void switchToVendor(UserModel vendor, List<String> assignedCartIds) {
    _currentUser = UserModel(
      id: vendor.id,
      name: vendor.name,
      username: vendor.username,
      role: UserRole.vendor,
      isActive: vendor.isActive,
      assignedCartIds: assignedCartIds,
    );
    notifyListeners();
  }

  void requireAdmin() {
    if (!isAdmin) {
      throw StateError(
        'Akses ditolak: hanya Admin yang diizinkan melakukan tindakan ini.',
      );
    }
  }
}
