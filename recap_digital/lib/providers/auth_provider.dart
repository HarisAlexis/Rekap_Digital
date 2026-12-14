import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../config/app_config.dart';
import '../models/user_model.dart';
import '../services/api_service.dart';
import '../utils/formatters.dart';

/// Provider autentikasi dan hak akses berbasis sesi server (Fase 3).
class AuthProvider extends ChangeNotifier {
  AuthProvider({ApiService? apiService})
    : _api = apiService ?? ApiService(baseUrl: AppConfig.defaultApiBaseUrl());

  static const _prefTokenKey = 'pentol_auth_token';
  static const _prefUserKey = 'pentol_auth_user';
  static const _prefApiUrlKey = 'pentol_api_url';

  final ApiService _api;
  SharedPreferences? _prefs;

  bool _initialized = false;
  UserModel? _currentUser;
  String? _token;
  SyncIndicatorStatus _syncStatus = SyncIndicatorStatus.online;
  int _pendingQueueCount = 0;

  bool get initialized => _initialized;
  UserModel? get currentUser => _currentUser;
  String? get token => _token;
  String get apiBaseUrl => _api.baseUrl;
  bool get isLoggedIn => _currentUser != null && _token != null;
  bool get isAdmin => _currentUser?.isAdmin ?? false;
  bool get isVendor => _currentUser?.isVendor ?? false;
  SyncIndicatorStatus get syncStatus => _syncStatus;
  int get pendingQueueCount => _pendingQueueCount;

  Future<void> init() async {
    if (_initialized) return;
    _prefs = await SharedPreferences.getInstance();

    final savedUrl = _prefs?.getString(_prefApiUrlKey);
    if (savedUrl != null && savedUrl.isNotEmpty) {
      _api.updateBaseUrl(savedUrl);
    }

    final savedToken = _prefs?.getString(_prefTokenKey);
    final savedUserJson = _prefs?.getString(_prefUserKey);
    if (savedToken != null && savedUserJson != null) {
      try {
        _token = savedToken;
        _currentUser = UserModel.fromJson(
          Map<String, dynamic>.from(jsonDecode(savedUserJson) as Map),
        );
      } catch (_) {
        _token = null;
        _currentUser = null;
      }
    }

    _initialized = true;
    notifyListeners();

    if (isLoggedIn) {
      await refreshSessionFromServer();
    }
  }

  Future<void> setApiBaseUrl(String url) async {
    _api.updateBaseUrl(url);
    await _prefs?.setString(_prefApiUrlKey, _api.baseUrl);
    notifyListeners();
  }

  /// Login ke Backend API. Role dan assignedCartIds selalu berasal dari server.
  Future<String?> login(String username, String password) async {
    final u = username.trim();
    if (u.isEmpty || password.isEmpty) {
      return 'Nama pengguna dan kata sandi wajib diisi.';
    }
    try {
      final session = await _api.login(u, password);
      _token = session.token;
      _currentUser = session.user;
      _syncStatus = SyncIndicatorStatus.online;
      await _prefs?.setString(_prefTokenKey, session.token);
      await _prefs?.setString(_prefUserKey, jsonEncode(session.user.toJson()));
      notifyListeners();
      return null;
    } on ApiException catch (e) {
      return e.message;
    } catch (_) {
      return 'Tidak dapat terhubung ke server API (${_api.baseUrl}). Periksa koneksi atau alamat server.';
    }
  }

  /// Memverifikasi ulang token & hak akses ke server (/api/auth/me).
  Future<void> refreshSessionFromServer() async {
    if (_token == null) return;
    try {
      final freshUser = await _api.fetchMe(_token!);
      _currentUser = freshUser;
      _syncStatus = SyncIndicatorStatus.online;
      await _prefs?.setString(_prefUserKey, jsonEncode(freshUser.toJson()));
      notifyListeners();
    } on ApiException catch (e) {
      if (e.statusCode == 401 || e.statusCode == 403) {
        await logout();
      }
    } catch (_) {
      _syncStatus = SyncIndicatorStatus.offline;
      notifyListeners();
    }
  }

  /// Guard sisi klien (pelengkap guard wajib di Backend API).
  void requireAdmin() {
    if (!isLoggedIn || !isAdmin) {
      throw StateError(
        'Akses ditolak: hanya Admin yang diizinkan melakukan tindakan ini.',
      );
    }
  }

  /// Memeriksa apakah penjual boleh membaca data gerobak tertentu.
  bool canAccessCart(String cartId) {
    if (!isLoggedIn) return false;
    if (isAdmin) return true;
    return _currentUser!.assignedCartIds.contains(cartId);
  }

  void setSyncStatus(SyncIndicatorStatus status, {int pendingCount = 0}) {
    _syncStatus = status;
    _pendingQueueCount = pendingCount;
    notifyListeners();
  }

  Future<void> logout() async {
    _token = null;
    _currentUser = null;
    _pendingQueueCount = 0;
    await _prefs?.remove(_prefTokenKey);
    await _prefs?.remove(_prefUserKey);
    notifyListeners();
  }
}
