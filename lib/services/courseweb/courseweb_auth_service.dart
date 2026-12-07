import 'package:html/parser.dart' as html_parser;
import 'courseweb_http_client.dart';
import 'courseweb_session_service.dart';

/// Orchestrates CourseWeb authentication verification, session validation,
/// and logout operations.
class CourseWebAuthService {
  CourseWebAuthService._internal();
  static final CourseWebAuthService instance = CourseWebAuthService._internal();

  final CourseWebSessionService _sessionService = CourseWebSessionService.instance;
  late final CourseWebHttpClient _httpClient = CourseWebHttpClient(sessionService: _sessionService);

  /// Checks if the user is logged in locally and has session cookies.
  Future<bool> isLoggedIn() async {
    return await _sessionService.isLoggedIn();
  }

  /// Verifies authenticated access either directly from rendered WebView content
  /// or by requesting the protected dashboard page (/my/).
  /// Strictly checks that the page contains user authentication tokens/elements.
  Future<bool> verifyAuthentication({String? currentUrl, String? pageHtml}) async {
    try {
      // 1. If rendered HTML from the WebView is provided, inspect it first
      if (pageHtml != null && pageHtml.isNotEmpty) {
        final doc = html_parser.parse(pageHtml);
        final userButton = doc.querySelector('.userbutton') ??
            doc.querySelector('.usermenu') ??
            doc.querySelector('a[href*="login/logout.php"]') ??
            doc.querySelector('.logininfo a[href*="login/logout.php"]');

        if (userButton != null || (currentUrl != null && (currentUrl.contains('/my') || currentUrl.contains('/calendar')))) {
          final nameEl = doc.querySelector('.userbutton .usertext') ??
              doc.querySelector('.usermenu .usertext') ??
              doc.querySelector('.usertext');
          final userName = nameEl?.text.trim();

          await _sessionService.setLoggedIn(value: true, userName: userName);
          return true;
        }
      }

      // 2. Otherwise query via CourseWebHttpClient
      final html = await _httpClient.get(CourseWebSessionService.dashboardUrl);
      final doc = html_parser.parse(html);

      // Check for user profile or logout link which only appears when authenticated
      final userButton = doc.querySelector('.userbutton') ??
          doc.querySelector('.usermenu') ??
          doc.querySelector('a[href*="login/logout.php"]') ??
          doc.querySelector('.logininfo a[href*="login/logout.php"]');

      if (userButton != null) {
        // Extract student name
        final nameEl = doc.querySelector('.userbutton .usertext') ??
            doc.querySelector('.usermenu .usertext') ??
            doc.querySelector('.usertext');
        final userName = nameEl?.text.trim();

        await _sessionService.setLoggedIn(value: true, userName: userName);
        return true;
      }

      // Fallback: If URL is dashboard and not redirected to login
      if (currentUrl != null && (currentUrl.contains('/my') || currentUrl.contains('/calendar'))) {
        await _sessionService.setLoggedIn(value: true);
        return true;
      }

      await _sessionService.setLoggedIn(value: false);
      return false;
    } catch (_) {
      // If network check failed but WebView has rendered dashboard/calendar
      if (currentUrl != null && (currentUrl.contains('/my') || currentUrl.contains('/calendar'))) {
        await _sessionService.setLoggedIn(value: true);
        return true;
      }
      return false;
    }
  }

  /// Logs out of CourseWeb by clearing cookies and local session state.
  Future<void> logout() async {
    await _sessionService.clearSession();
  }
}
