import 'dart:convert';
import 'package:flutter/foundation.dart';
import '../database_helper.dart';
import '../../models/courseweb_notification.dart';
import 'courseweb_http_client.dart';
import 'courseweb_notification_parser.dart';

class SyncNotificationResult {
  final int totalDiscovered;
  final int newlyInserted;
  final List<CourseWebNotification> newNotifications;
  final List<CourseWebNotification> allNotifications;

  SyncNotificationResult({
    required this.totalDiscovered,
    required this.newlyInserted,
    required this.newNotifications,
    required this.allNotifications,
  });
}

/// Service that coordinates fetching and synchronizing CourseWeb notifications.
class CourseWebNotificationService {
  final CourseWebHttpClient _client;
  final DatabaseHelper _dbHelper;

  CourseWebNotificationService({
    CourseWebHttpClient? client,
    DatabaseHelper? dbHelper,
  })  : _client = client ?? CourseWebHttpClient(),
        _dbHelper = dbHelper ?? DatabaseHelper.instance;

  static const String notificationCenterUrl =
      'https://courseweb.sliit.lk/message/output/popup/notifications.php';
  static const String alternativeNotificationUrl =
      'https://courseweb.sliit.lk/notification/index.php';
  static const String dashboardUrl =
      'https://courseweb.sliit.lk/my/';

  /// Synchronizes CourseWeb notifications:
  /// 1. Tries Moodle's popup notification web service via AJAX (what the bell icon uses).
  /// 2. Falls back to parsing dashboard HTML notification regions.
  /// 3. Falls back to parsing the notification center and alternative notification pages.
  /// Compares against local SQLite database, inserts new records,
  /// and returns new records for local alerts.
  Future<SyncNotificationResult> syncNotifications() async {
    final List<CourseWebNotification> discovered = [];
    final seenIds = <String>{};

    void addDiscovered(List<CourseWebNotification> items) {
      for (final item in items) {
        if (!seenIds.contains(item.moodleNotificationId)) {
          seenIds.add(item.moodleNotificationId);
          discovered.add(item);
        }
      }
    }

    try {
      // 1. Fetch dashboard to obtain the active Moodle sesskey & inline notifications
      String? dashboardHtml;
      try {
        dashboardHtml = await _client.get(dashboardUrl);
      } catch (e) {
        debugPrint('Failed to load CourseWeb dashboard for notifications: $e');
      }

      // Check for Moodle sesskey in dashboard HTML
      String? sesskey;
      if (dashboardHtml != null && dashboardHtml.isNotEmpty) {
        final sesskeyMatch = RegExp(r'"sesskey"\s*:\s*"([a-zA-Z0-9]+)"').firstMatch(dashboardHtml);
        sesskey = sesskeyMatch?.group(1);
      }

      // 2. Call Moodle AJAX service (message_popup_get_popup_notifications)
      if (sesskey != null && sesskey.isNotEmpty) {
        try {
          final ajaxUrl = 'https://courseweb.sliit.lk/lib/ajax/service.php?sesskey=$sesskey&info=message_popup_get_popup_notifications';
          final payload = jsonEncode([
            {
              "index": 0,
              "methodname": "message_popup_get_popup_notifications",
              "args": {"limit": 50}
            }
          ]);

          final ajaxResponse = await _client.post(ajaxUrl, body: payload);
          if (ajaxResponse.trim().startsWith('[') || ajaxResponse.trim().startsWith('{')) {
            final parsedJson = jsonDecode(ajaxResponse);
            final jsonNotifs = CourseWebNotificationParser.parseJson(parsedJson);
            addDiscovered(jsonNotifs);
          }
        } catch (e) {
          debugPrint('Moodle AJAX popup notification fetch error: $e');
        }
      }

      // 3. Fallback: Parse inline notifications from dashboard HTML
      if (discovered.isEmpty && dashboardHtml != null && dashboardHtml.isNotEmpty) {
        final htmlNotifs = CourseWebNotificationParser.parse(dashboardHtml);
        addDiscovered(htmlNotifs);
      }

      // 4. Fallback: Parse dedicated notification center URL
      if (discovered.isEmpty) {
        try {
          final centerHtml = await _client.get(notificationCenterUrl);
          final centerNotifs = CourseWebNotificationParser.parse(centerHtml);
          addDiscovered(centerNotifs);
        } catch (e) {
          debugPrint('Notification center fetch error: $e');
        }
      }

      // 5. Fallback: Parse alternative notification page URL
      if (discovered.isEmpty) {
        try {
          final altHtml = await _client.get(alternativeNotificationUrl);
          final altNotifs = CourseWebNotificationParser.parse(altHtml);
          addDiscovered(altNotifs);
        } catch (e) {
          debugPrint('Alternative notification page fetch error: $e');
        }
      }
    } catch (e) {
      debugPrint('CourseWeb notification sync error: $e');
    }

    // Persist newly discovered notifications to SQLite
    final newItems = <CourseWebNotification>[];
    for (final notif in discovered) {
      final insertedId = await _dbHelper.insertCourseWebNotificationIfNew(notif);
      if (insertedId > 0) {
        newItems.add(notif.copyWith(id: insertedId));
      }
    }

    final all = await _dbHelper.getCourseWebNotifications();
    return SyncNotificationResult(
      totalDiscovered: discovered.length,
      newlyInserted: newItems.length,
      newNotifications: newItems,
      allNotifications: all,
    );
  }

  Future<List<CourseWebNotification>> getLocalNotifications() async {
    return await _dbHelper.getCourseWebNotifications();
  }

  Future<void> markAsRead(int id) async {
    await _dbHelper.markCourseWebNotificationRead(id);
  }

  Future<void> markAllAsRead() async {
    await _dbHelper.markAllCourseWebNotificationsRead();
  }

  Future<void> deleteNotification(int id) async {
    await _dbHelper.deleteCourseWebNotification(id);
  }

  Future<void> clearAll() async {
    await _dbHelper.clearCourseWebNotifications();
  }
}
