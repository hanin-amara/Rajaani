import 'package:shared_preferences/shared_preferences.dart';

// Persists the JWT tokens on the device so the user doesn't have to log
// in again every time they reopen the app. For a school project,
// SharedPreferences is simple and enough — for a production app you'd
// use flutter_secure_storage instead, since SharedPreferences isn't encrypted.
class TokenStorage {
  static const _accessKey = 'rajaani_access_token';
  static const _refreshKey = 'rajaani_refresh_token';

  static Future<void> save({
    required String accessToken,
    required String refreshToken,
  }) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_accessKey, accessToken);
    await prefs.setString(_refreshKey, refreshToken);
  }

  static Future<String?> getAccessToken() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getString(_accessKey);
  }

  static Future<String?> getRefreshToken() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getString(_refreshKey);
  }

  static Future<void> clear() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(_accessKey);
    await prefs.remove(_refreshKey);
  }
}