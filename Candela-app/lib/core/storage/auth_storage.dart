import 'package:shared_preferences/shared_preferences.dart';

class AuthStorage {
  static const String _keyToken = 'candela_bearer_token';
  static const String _keyUserData = 'candela_user_json';
  static const String _keyRememberMe = 'candela_remember_me';

  static String? _sessionToken;

  static Future<void> saveToken(String token, {bool persist = true}) async {
    _sessionToken = persist ? null : token;
    final prefs = await SharedPreferences.getInstance();
    if (persist) {
      await prefs.setString(_keyToken, token);
    } else {
      await prefs.remove(_keyToken);
      await prefs.remove(_keyUserData);
    }
  }

  static Future<String?> getToken() async {
    final prefs = await SharedPreferences.getInstance();
    return _sessionToken ?? prefs.getString(_keyToken);
  }

  static Future<void> saveUserData(String jsonString) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_keyUserData, jsonString);
  }

  static Future<String?> getUserData() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getString(_keyUserData);
  }

  static Future<void> saveRememberMe(bool remember) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_keyRememberMe, remember);
  }

  static Future<bool> getRememberMe() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getBool(_keyRememberMe) ?? true;
  }

  static Future<void> clearToken() async {
    _sessionToken = null;
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(_keyToken);
  }

  static Future<void> removeToken() async {
    await clearToken();
  }

  static Future<void> clearSession() async {
    _sessionToken = null;
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(_keyToken);
    await prefs.remove(_keyUserData);
  }
}
