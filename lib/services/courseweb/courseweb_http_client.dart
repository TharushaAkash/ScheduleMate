import 'dart:async';
import 'dart:io';
import 'package:http/http.dart' as http;
import 'courseweb_session_service.dart';

class CourseWebAuthException implements Exception {
  final String message;
  CourseWebAuthException(this.message);
  @override
  String toString() => 'CourseWebAuthException: $message';
}

class CourseWebNetworkException implements Exception {
  final String message;
  CourseWebNetworkException(this.message);
  @override
  String toString() => 'CourseWebNetworkException: $message';
}

class CourseWebHttpException implements Exception {
  final int statusCode;
  final String message;
  CourseWebHttpException(this.statusCode, this.message);
  @override
  String toString() => 'CourseWebHttpException ($statusCode): $message';
}

/// Secure HTTP client for CourseWeb requests.
/// Strict SSL certificate verification, domain scoping, and session expiry detection.
class CourseWebHttpClient {
  final http.Client _client;
  final CourseWebSessionService _sessionService;

  CourseWebHttpClient({
    http.Client? client,
    CourseWebSessionService? sessionService,
  })  : _client = client ?? http.Client(),
        _sessionService = sessionService ?? CourseWebSessionService.instance;

  static const String userAgent =
      'Mozilla/5.0 (Linux; Android 10; K) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/128.0.0.0 Mobile Safari/537.36';

  /// Performs an authenticated GET request to CourseWeb.
  Future<String> get(String urlString, {Map<String, String>? extraHeaders}) async {
    final uri = Uri.parse(urlString);

    // Validate that authenticated requests are ONLY dispatched to courseweb.sliit.lk
    if (!uri.host.toLowerCase().contains(CourseWebSessionService.domain)) {
      throw CourseWebAuthException('Security violation: Attempted to send CourseWeb session to untrusted domain ${uri.host}');
    }

    final cookie = await _sessionService.getCookieHeader();
    if (cookie == null || cookie.isEmpty) {
      throw CourseWebAuthException('No active CourseWeb session found. Please log in.');
    }

    final headers = {
      'User-Agent': userAgent,
      'Accept': 'text/html,application/xhtml+xml,application/xml;q=0.9,*/*;q=0.8',
      'Accept-Language': 'en-US,en;q=0.9',
      'Cookie': cookie,
      ...?extraHeaders,
    };

    http.Response response;
    try {
      response = await _client.get(uri, headers: headers).timeout(
        const Duration(seconds: 25),
      );
    } on SocketException catch (e) {
      throw CourseWebNetworkException('Network connection failed: ${e.message}');
    } on TimeoutException {
      throw CourseWebNetworkException('CourseWeb request timed out.');
    } catch (e) {
      throw CourseWebNetworkException('Request error: $e');
    }

    // Check for redirection to login
    if (response.isRedirect) {
      final location = response.headers['location'] ?? '';
      if (location.contains('/login/')) {
        await _sessionService.setLoggedIn(value: false);
        throw CourseWebAuthException('CourseWeb session has expired (Redirected to login).');
      }
    }

    // Check if response body is the login page
    final body = response.body;
    if (_isLoginPage(body, response.request?.url.toString() ?? urlString)) {
      await _sessionService.setLoggedIn(value: false);
      throw CourseWebAuthException('CourseWeb session has expired. Please log in again.');
    }

    if (response.statusCode >= 400) {
      throw CourseWebHttpException(response.statusCode, 'CourseWeb returned HTTP error ${response.statusCode}');
    }

    return body;
  }

  /// Performs an authenticated POST request to CourseWeb (e.g. for Moodle AJAX web services).
  Future<String> post(
    String urlString, {
    dynamic body,
    Map<String, String>? extraHeaders,
  }) async {
    final uri = Uri.parse(urlString);

    if (!uri.host.toLowerCase().contains(CourseWebSessionService.domain)) {
      throw CourseWebAuthException('Security violation: Attempted to send CourseWeb session to untrusted domain ${uri.host}');
    }

    final cookie = await _sessionService.getCookieHeader();
    if (cookie == null || cookie.isEmpty) {
      throw CourseWebAuthException('No active CourseWeb session found. Please log in.');
    }

    final headers = {
      'User-Agent': userAgent,
      'Accept': 'application/json, text/javascript, */*; q=0.01',
      'Content-Type': 'application/json',
      'Cookie': cookie,
      ...?extraHeaders,
    };

    http.Response response;
    try {
      response = await _client.post(
        uri,
        headers: headers,
        body: body,
      ).timeout(const Duration(seconds: 25));
    } on SocketException catch (e) {
      throw CourseWebNetworkException('Network connection failed: ${e.message}');
    } on TimeoutException {
      throw CourseWebNetworkException('CourseWeb request timed out.');
    } catch (e) {
      throw CourseWebNetworkException('Request error: $e');
    }

    return response.body;
  }

  /// Inspects if response content represents a Moodle login page rather than authenticated content.
  bool _isLoginPage(String body, String url) {
    if (url.contains('/login/index.php')) return true;
    final lower = body.toLowerCase();
    // Check for Moodle login form elements
    if (lower.contains('id="login"') && lower.contains('name="username"') && lower.contains('name="password"')) {
      return true;
    }
    if (lower.contains('login with your sliit account') && lower.contains('loginbtn')) {
      return true;
    }
    return false;
  }

  void close() {
    _client.close();
  }
}
