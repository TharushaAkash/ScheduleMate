import 'package:flutter_inappwebview/flutter_inappwebview.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Manages CourseWeb authenticated session cookies and local session state.
/// Ensures authenticated cookies are strictly scoped to courseweb.sliit.lk
/// and never logs or leaks credentials.
class CourseWebSessionService {
  CourseWebSessionService._internal();
  static final CourseWebSessionService instance = CourseWebSessionService._internal();

  static const String domain = 'courseweb.sliit.lk';
  static const String baseUrl = 'https://courseweb.sliit.lk';
  static const String loginUrl = 'https://courseweb.sliit.lk/login/index.php';
  static const String dashboardUrl = 'https://courseweb.sliit.lk/my/';

  static const String _prefKeyLoggedIn = 'courseweb_is_logged_in';
  static const String _prefKeyLastAuth = 'courseweb_last_auth';
  static const String _prefKeyUserName = 'courseweb_user_name';

  /// Retrieves the cookie header string for authenticated HTTP requests.
  /// Scoped exclusively to courseweb.sliit.lk and sliit.lk
  Future<String?> getCookieHeader() async {
    try {
      final cookieManager = CookieManager.instance();
      final cwCookies = await cookieManager.getCookies(url: WebUri('https://courseweb.sliit.lk/'));
      final sliitCookies = await cookieManager.getCookies(url: WebUri('https://sliit.lk/'));

      final allCookies = <String, String>{};
      for (final c in [...sliitCookies, ...cwCookies]) {
        if (c.name.isNotEmpty && c.value != null && c.value.toString().isNotEmpty) {
          allCookies[c.name] = c.value.toString();
        }
      }
      if (allCookies.isEmpty) return null;
      return allCookies.entries.map((e) => '${e.key}=${e.value}').join('; ');
    } catch (_) {
      return null;
    }
  }

  /// Checks if MoodleSession or session cookie is present.
  Future<bool> hasMoodleSessionCookie() async {
    try {
      final cookieManager = CookieManager.instance();
      final cookies = await cookieManager.getCookies(url: WebUri('https://courseweb.sliit.lk/'));
      return cookies.any((c) =>
          c.name.toLowerCase().contains('moodlesession') && (c.value?.isNotEmpty ?? false));
    } catch (_) {
      return false;
    }
  }

  Future<bool> isLoggedIn() async {
    final prefs = await SharedPreferences.getInstance();
    final loggedIn = prefs.getBool(_prefKeyLoggedIn) ?? false;
    if (!loggedIn) return false;
    return await hasMoodleSessionCookie();
  }

  Future<void> setLoggedIn({required bool value, String? userName}) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_prefKeyLoggedIn, value);
    if (value) {
      await prefs.setString(_prefKeyLastAuth, DateTime.now().toIso8601String());
      if (userName != null && userName.isNotEmpty) {
        await prefs.setString(_prefKeyUserName, userName);
      }
    } else {
      await prefs.remove(_prefKeyLastAuth);
      await prefs.remove(_prefKeyUserName);
    }
  }

  Future<String?> getUserName() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getString(_prefKeyUserName);
  }

  Future<DateTime?> getLastAuthTime() async {
    final prefs = await SharedPreferences.getInstance();
    final s = prefs.getString(_prefKeyLastAuth);
    if (s == null) return null;
    return DateTime.tryParse(s);
  }

  /// Clears all CourseWeb cookies and resets local session state.
  Future<void> clearSession() async {
    try {
      await CookieManager.instance().deleteAllCookies();
    } catch (_) {}
    await setLoggedIn(value: false);
  }
}
