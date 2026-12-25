import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../services/api/kara_api_client.dart';

class AppProvider extends ChangeNotifier {
  static const _keyTheme = 'theme_dark';
  static const _keyToken = 'auth_token';
  static const _keyPhone = 'auth_phone';
  static const _keyGuest = 'auth_guest';
  static const _keyAdminToken = 'kara_admin_token';
  static const _keyIsAdmin = 'kara_is_admin';
  static const _keyBaseUrl = 'api_base_url';
  static const _keyBaseUrlAsked = 'api_base_url_asked';
  // The app is sold to customers who each run their own server, so the API address is not
  // fixed at build time: the app asks for it on the first run (the installer prints it).
  static const _defaultBaseUrl = '';

  late SharedPreferences _prefs;
  late KaraApiClient api;

  bool _isDark = true;
  String? _token;
  String? _adminToken;
  bool _isAdmin = false;
  String? _phone;
  bool _isGuest = false;
  int _tabIndex = 0;

  int get tabIndex => _tabIndex;
  bool get isDark => _isDark;
  bool get isLoggedIn => _token != null && _token!.isNotEmpty;
  bool get isAdmin => _isAdmin || (_adminToken != null && _adminToken!.isNotEmpty);

  /// True when the visitor signed in without an account. A guest can look at the public
  /// parts of the app only; the parts that need an account ask for a sign-in.
  bool get isGuest => _isGuest;
  String? get phone => _phone;
  String? get token => _token;
  String get baseUrl => _prefs.getString(_keyBaseUrl) ?? _defaultBaseUrl;

  /// True until the customer has entered their server address once.
  bool get needsServerAddress =>
      (_prefs.getString(_keyBaseUrl) ?? '').isEmpty &&
      !(_prefs.getBool(_keyBaseUrlAsked) ?? false);

  /// Normalises what the customer typed: a missing scheme becomes https, and a trailing
  /// slash is removed (the API paths already start with `/api`).
  static String normalizeBaseUrl(String raw) {
    var url = raw.trim();
    if (url.isEmpty) return '';
    if (!url.startsWith('http://') && !url.startsWith('https://')) {
      url = 'https://$url';
    }
    while (url.endsWith('/')) {
      url = url.substring(0, url.length - 1);
    }
    return url;
  }

  Future<void> init() async {
    _prefs = await SharedPreferences.getInstance();
    _isDark = _prefs.getBool(_keyTheme) ?? true;
    _token = _prefs.getString(_keyToken);
    _adminToken = _prefs.getString(_keyAdminToken);
    _isAdmin = _prefs.getBool(_keyIsAdmin) ?? false;
    _phone = _prefs.getString(_keyPhone);
    _isGuest = _prefs.getBool(_keyGuest) ?? false;
    final baseUrl = _prefs.getString(_keyBaseUrl) ?? _defaultBaseUrl;
    api = KaraApiClient(baseUrl: baseUrl);
    if (_token != null) api.token = _token;
    if (_adminToken != null) api.adminToken = _adminToken;
  }

  Future<void> setIsAdmin(bool value) async {
    if (_isAdmin == value) return;
    _isAdmin = value;
    await _prefs.setBool(_keyIsAdmin, value);
    notifyListeners();
  }

  Future<void> setAdminSession(String token) async {
    _adminToken = token;
    _isAdmin = true;
    api.adminToken = token;
    await _prefs.setString(_keyAdminToken, token);
    await _prefs.setBool(_keyIsAdmin, true);
    notifyListeners();
  }

  Future<void> clearAdminSession() async {
    _adminToken = null;
    api.adminToken = null;
    await _prefs.remove(_keyAdminToken);
    notifyListeners();
  }

  void goTab(int index) {
    if (_tabIndex != index) {
      _tabIndex = index;
      notifyListeners();
    }
  }

  void toggleTheme() {
    _isDark = !_isDark;
    _prefs.setBool(_keyTheme, _isDark);
    notifyListeners();
  }

  Future<void> setToken(String token, String phone) async {
    _token = token;
    _phone = phone;
    _isGuest = false;
    api.token = token;
    await _prefs.setString(_keyToken, token);
    await _prefs.setString(_keyPhone, phone);
    await _prefs.setBool(_keyGuest, false);
    notifyListeners();
  }

  /// Continue without an account. The pass only opens the public parts of the app.
  Future<void> setGuest(String token) async {
    _token = token;
    _phone = null;
    _isGuest = true;
    api.token = token;
    await _prefs.setString(_keyToken, token);
    await _prefs.remove(_keyPhone);
    await _prefs.setBool(_keyGuest, true);
    notifyListeners();
  }

  Future<void> logout() async {
    _token = null;
    _phone = null;
    _isGuest = false;
    _isAdmin = false;
    api.token = null;
    await _prefs.remove(_keyToken);
    await _prefs.remove(_keyPhone);
    await _prefs.setBool(_keyGuest, false);
    await _prefs.setBool(_keyIsAdmin, false);
    notifyListeners();
  }

  Future<void> setBaseUrl(String url) async {
    final normalized = normalizeBaseUrl(url);
    await _prefs.setString(_keyBaseUrl, normalized);
    await _prefs.setBool(_keyBaseUrlAsked, true);
    api = KaraApiClient(baseUrl: normalized);
    if (_token != null) api.token = _token;
    if (_adminToken != null) api.adminToken = _adminToken;
    notifyListeners();
  }
}
