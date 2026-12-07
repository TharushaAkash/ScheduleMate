import 'package:flutter/foundation.dart';
import '../services/courseweb/courseweb_auth_service.dart';
import '../services/courseweb/courseweb_session_service.dart';
import '../services/courseweb/courseweb_sync_service.dart';

class CourseWebAuthProvider extends ChangeNotifier {
  final CourseWebSessionService _sessionService = CourseWebSessionService.instance;
  final CourseWebAuthService _authService = CourseWebAuthService.instance;

  bool _isLoggedIn = false;
  bool _isChecking = true;
  String? _userName;
  DateTime? _lastAuthTime;

  bool get isLoggedIn => _isLoggedIn;
  bool get isChecking => _isChecking;
  String? get userName => _userName;
  DateTime? get lastAuthTime => _lastAuthTime;

  Future<void> init() async {
    _isChecking = true;
    notifyListeners();

    _isLoggedIn = await _sessionService.isLoggedIn();
    if (_isLoggedIn) {
      _userName = await _sessionService.getUserName();
      _lastAuthTime = await _sessionService.getLastAuthTime();
    }

    _isChecking = false;
    notifyListeners();
  }

  /// Verifies active session by pinging protected CourseWeb page.
  Future<bool> verifySession() async {
    final valid = await _authService.verifyAuthentication();
    _isLoggedIn = valid;
    if (valid) {
      _userName = await _sessionService.getUserName();
      _lastAuthTime = await _sessionService.getLastAuthTime();
    }
    notifyListeners();
    return valid;
  }

  /// Called after completing web login.
  Future<void> onLoginSuccess({String? userName}) async {
    _isLoggedIn = true;
    _userName = userName;
    _lastAuthTime = DateTime.now();
    await _sessionService.setLoggedIn(value: true, userName: userName);
    notifyListeners();

    // Trigger initial background sync
    CourseWebSyncService.instance.syncAll();
  }

  Future<void> logout() async {
    await _authService.logout();
    _isLoggedIn = false;
    _userName = null;
    _lastAuthTime = null;
    notifyListeners();
  }
}
