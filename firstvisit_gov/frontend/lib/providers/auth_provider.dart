import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../core/api_client.dart';
import '../models/models.dart';

class AuthProvider extends ChangeNotifier {
  static const _tokenKey = 'civicease_jwt_token';

  final ApiClient api;
  CitizenUser? _user;
  bool _initialized = false;
  bool _loading = false;
  String? _error;
  String? _devVerificationToken;

  AuthProvider({required this.api});

  CitizenUser? get user => _user;
  bool get isAuthenticated => _user != null && api.token != null;
  bool get initialized => _initialized;
  bool get loading => _loading;
  String? get error => _error;
  String? get devVerificationToken => _devVerificationToken;

  Future<void> init() async {
    final prefs = await SharedPreferences.getInstance();
    final savedToken = prefs.getString(_tokenKey);
    if (savedToken != null && savedToken.isNotEmpty) {
      api.setToken(savedToken);
      try {
        final data = await api.get('/auth/me');
        _user = CitizenUser.fromJson(Map<String, dynamic>.from(data));
      } catch (_) {
        api.setToken(null);
        await prefs.remove(_tokenKey);
      }
    }
    _initialized = true;
    notifyListeners();
  }

  void clearError() {
    _error = null;
    notifyListeners();
  }

  Future<bool> register({
    required String fullName,
    required String email,
    required String password,
    String? phone,
    String? district,
    String preferredLanguage = 'en',
  }) async {
    _loading = true;
    _error = null;
    notifyListeners();
    try {
      final res = await api.post('/auth/register', body: {
        'full_name': fullName,
        'email': email,
        'password': password,
        'phone': phone,
        'district': district,
        'preferred_language': preferredLanguage,
      });
      final token = res['access_token'] as String;
      api.setToken(token);
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(_tokenKey, token);
      _user = CitizenUser.fromJson(Map<String, dynamic>.from(res['user']));
      _devVerificationToken = res['dev_verification_token'] as String?;
      _loading = false;
      notifyListeners();
      return true;
    } catch (e) {
      _error = e.toString();
      _loading = false;
      notifyListeners();
      return false;
    }
  }

  Future<bool> login({
    required String email,
    required String password,
  }) async {
    _loading = true;
    _error = null;
    notifyListeners();
    try {
      final res = await api.post('/auth/login', body: {
        'email': email,
        'password': password,
      });
      final token = res['access_token'] as String;
      api.setToken(token);
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(_tokenKey, token);
      _user = CitizenUser.fromJson(Map<String, dynamic>.from(res['user']));
      _devVerificationToken = res['dev_verification_token'] as String?;
      _loading = false;
      notifyListeners();
      return true;
    } catch (e) {
      _error = e.toString();
      _loading = false;
      notifyListeners();
      return false;
    }
  }

  Future<String> verifyEmail(String token) async {
    final res = await api.post('/auth/verify-email', body: {'token': token});
    await refreshProfile();
    _devVerificationToken = null;
    notifyListeners();
    return res['message']?.toString() ?? 'Email verified!';
  }

  Future<Map<String, dynamic>> resendVerification() async {
    final res = await api.post('/auth/resend-verification');
    _devVerificationToken = res['dev_verification_token'] as String?;
    notifyListeners();
    return Map<String, dynamic>.from(res);
  }

  Future<Map<String, dynamic>> forgotPassword(String email) async {
    final res = await api.post('/auth/forgot-password', body: {'email': email});
    return Map<String, dynamic>.from(res);
  }

  Future<String> resetPassword(String token, String newPassword) async {
    final res = await api.post('/auth/reset-password', body: {
      'token': token,
      'new_password': newPassword,
    });
    return res['message']?.toString() ?? 'Password reset successfully.';
  }

  Future<void> refreshProfile() async {
    if (api.token == null) return;
    final data = await api.get('/auth/me');
    _user = CitizenUser.fromJson(Map<String, dynamic>.from(data));
    notifyListeners();
  }

  Future<bool> updateProfile({
    String? fullName,
    String? phone,
    String? district,
    String? preferredLanguage,
    bool? browserNotificationsEnabled,
  }) async {
    try {
      final res = await api.put('/auth/me', body: {
        'full_name': ?fullName,
        'phone': ?phone,
        'district': ?district,
        'preferred_language': ?preferredLanguage,
        'browser_notifications_enabled': ?browserNotificationsEnabled,
      });
      _user = CitizenUser.fromJson(Map<String, dynamic>.from(res));
      notifyListeners();
      return true;
    } catch (e) {
      _error = e.toString();
      notifyListeners();
      return false;
    }
  }

  Future<String> changePassword(String currentPassword, String newPassword) async {
    final res = await api.post('/auth/change-password', body: {
      'current_password': currentPassword,
      'new_password': newPassword,
    });
    return res['message']?.toString() ?? 'Password changed.';
  }

  Future<Map<String, dynamic>> requestAccountDeletion({
    required String confirmEmail,
    String? reason,
    bool deleteImmediately = false,
  }) async {
    final res = await api.post('/auth/request-deletion', body: {
      'confirm_email': confirmEmail,
      'reason': reason,
      'delete_immediately': deleteImmediately,
    });
    final map = Map<String, dynamic>.from(res);
    if (map['deleted'] == true) {
      await clearSessionLocal();
    } else {
      await refreshProfile();
    }
    return map;
  }

  Future<void> logout() async {
    try {
      if (api.token != null) {
        await api.post('/auth/logout');
      }
    } catch (_) {}
    await clearSessionLocal();
  }

  Future<void> clearSessionLocal() async {
    api.setToken(null);
    _user = null;
    _devVerificationToken = null;
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(_tokenKey);
    notifyListeners();
  }
}
