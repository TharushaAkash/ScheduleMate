import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:workmanager/workmanager.dart';

import '../notification_service.dart';
import 'courseweb_assignment_service.dart';
import 'courseweb_notification_service.dart';
import 'courseweb_session_service.dart';

const String courseWebSyncPeriodicTask = 'com.schedulemate.courseweb.sync_periodic';
const String courseWebSyncUniqueTag = 'courseweb_background_sync';

/// WorkManager top-level callback dispatcher
@pragma('vm:entry-point')
void callbackDispatcher() {
  Workmanager().executeTask((taskName, inputData) async {
    try {
      final syncService = CourseWebSyncService.instance;
      await syncService.syncAll(isBackground: true);
      return true;
    } catch (e) {
      debugPrint('CourseWeb background sync error: $e');
      return false;
    }
  });
}

class CourseWebSyncService {
  CourseWebSyncService._internal();
  static final CourseWebSyncService instance = CourseWebSyncService._internal();

  final CourseWebSessionService _sessionService = CourseWebSessionService.instance;
  final CourseWebAssignmentService _assignmentService = CourseWebAssignmentService();
  final CourseWebNotificationService _notificationService = CourseWebNotificationService();
  final NotificationService _localNotificationService = NotificationService.instance;

  bool _isSyncing = false;
  bool get isSyncing => _isSyncing;

  /// Initializes WorkManager periodic synchronization.
  Future<void> initBackgroundSync() async {
    try {
      await Workmanager().initialize(
        callbackDispatcher,
      );

      // Register periodic task (minimum Android interval is 15 minutes)
      await Workmanager().registerPeriodicTask(
        courseWebSyncPeriodicTask,
        courseWebSyncPeriodicTask,
        tag: courseWebSyncUniqueTag,
        frequency: const Duration(minutes: 60),
        constraints: Constraints(
          networkType: NetworkType.connected,
        ),
        existingWorkPolicy: ExistingPeriodicWorkPolicy.keep,
      );
    } catch (e) {
      debugPrint('Failed to initialize WorkManager: $e');
    }
  }

  /// Cancels WorkManager background sync.
  Future<void> cancelBackgroundSync() async {
    try {
      await Workmanager().cancelByTag(courseWebSyncUniqueTag);
    } catch (_) {}
  }

  /// Executes master synchronization for assignments and notifications.
  /// Operates safely: network or parsing error on one service does not halt the other.
  Future<void> syncAll({bool isBackground = false}) async {
    if (_isSyncing) return;
    _isSyncing = true;

    try {
      final isLoggedIn = await _sessionService.isLoggedIn();
      if (!isLoggedIn) {
        _isSyncing = false;
        return;
      }

      // 1. Sync assignments
      try {
        final assignResult = await _assignmentService.syncAssignments();
        // Schedule or update deadline reminders for all unsubmitted assignments
        for (final assignment in assignResult.assignments) {
          await _localNotificationService.scheduleCourseWebDeadlineReminders(assignment);
        }
      } catch (e) {
        debugPrint('CourseWeb assignment sync error: $e');
      }

      // 2. Sync notifications
      try {
        final notifResult = await _notificationService.syncNotifications();
        // Fire local notification alert for each newly discovered CourseWeb notification
        for (final newNotif in notifResult.newNotifications) {
          await _localNotificationService.showCourseWebNotificationAlert(newNotif);
        }
      } catch (e) {
        debugPrint('CourseWeb notification sync error: $e');
      }
    } finally {
      _isSyncing = false;
    }
  }
}
