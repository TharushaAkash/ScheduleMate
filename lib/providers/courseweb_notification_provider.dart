import 'package:flutter/foundation.dart';
import '../models/courseweb_notification.dart';
import '../services/courseweb/courseweb_notification_service.dart';
import '../services/courseweb/courseweb_session_service.dart';
import '../services/notification_service.dart';

class CourseWebNotificationProvider extends ChangeNotifier {
  final CourseWebNotificationService _notificationService = CourseWebNotificationService();
  final NotificationService _localNotificationService = NotificationService.instance;

  List<CourseWebNotification> _notifications = [];
  bool _isLoading = false;
  String? _errorMessage;
  String _selectedCategory = 'All';
  String _searchQuery = '';

  List<CourseWebNotification> get allNotifications => _notifications;
  bool get isLoading => _isLoading;
  String? get errorMessage => _errorMessage;
  String get selectedCategory => _selectedCategory;
  String get searchQuery => _searchQuery;

  int get unreadCount => _notifications.where((n) => !n.isRead).length;

  List<String> get availableCategories {
    final cats = {'All'};
    for (final n in _notifications) {
      cats.add(n.category);
    }
    return cats.toList();
  }

  List<CourseWebNotification> get filteredNotifications {
    var list = _notifications;

    if (_selectedCategory != 'All') {
      list = list.where((n) => n.category == _selectedCategory).toList();
    }

    if (_searchQuery.trim().isNotEmpty) {
      final q = _searchQuery.toLowerCase();
      list = list.where((n) {
        final subject = n.subject.toLowerCase();
        final content = (n.fullContent ?? '').toLowerCase();
        final sender = (n.sender ?? '').toLowerCase();
        return subject.contains(q) || content.contains(q) || sender.contains(q);
      }).toList();
    }

    return list;
  }

  void setCategory(String category) {
    _selectedCategory = category;
    notifyListeners();
  }

  void setSearchQuery(String q) {
    _searchQuery = q;
    notifyListeners();
  }

  Future<void> loadLocalNotifications() async {
    _notifications = await _notificationService.getLocalNotifications();
    notifyListeners();

    // Auto-sync fresh notifications in background if authenticated
    try {
      final isLoggedIn = await CourseWebSessionService.instance.isLoggedIn();
      if (isLoggedIn) {
        syncNotifications();
      }
    } catch (_) {}
  }

  Future<void> syncNotifications() async {
    _isLoading = true;
    _errorMessage = null;
    notifyListeners();

    try {
      final result = await _notificationService.syncNotifications();
      _notifications = result.allNotifications;

      // Local alerts for genuinely new items
      for (final n in result.newNotifications) {
        await _localNotificationService.showCourseWebNotificationAlert(n);
      }
    } catch (e) {
      _errorMessage = e.toString();
      _notifications = await _notificationService.getLocalNotifications();
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  Future<void> markRead(int id) async {
    await _notificationService.markAsRead(id);
    final idx = _notifications.indexWhere((n) => n.id == id);
    if (idx != -1) {
      _notifications[idx] = _notifications[idx].copyWith(isRead: true);
      notifyListeners();
    }
  }

  Future<void> markAllRead() async {
    await _notificationService.markAllAsRead();
    for (int i = 0; i < _notifications.length; i++) {
      _notifications[i] = _notifications[i].copyWith(isRead: true);
    }
    notifyListeners();
  }

  Future<void> delete(int id) async {
    await _notificationService.deleteNotification(id);
    _notifications.removeWhere((n) => n.id == id);
    notifyListeners();
  }

  Future<void> deleteAll() async {
    await _notificationService.clearAll();
    _notifications.clear();
    notifyListeners();
  }
}
