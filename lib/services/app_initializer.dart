import 'package:flutter/foundation.dart';
import 'package:flutter_dotenv/flutter_dotenv.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import '../providers/app_notification_provider.dart';
import 'backup_service.dart';
import 'courseweb/courseweb_sync_service.dart';
import 'notification_service.dart';

@pragma('vm:entry-point')
Future<void> firebaseMessagingBackgroundHandler(RemoteMessage message) async {
  try {
    await Firebase.initializeApp();
    debugPrint("Handling a background message: ${message.messageId}");
    if (message.notification != null) {
      await AppNotificationProvider.saveMessageToPrefs(
        message.messageId ?? DateTime.now().millisecondsSinceEpoch.toString(),
        message.notification!.title ?? 'New Message',
        message.notification!.body ?? '',
      );
    }
  } catch (e) {
    debugPrint("Background message handler error: $e");
  }
}

class AppInitializer {
  static bool _hasInitialized = false;

  /// Performs background app initializations without blocking the first frame paint.
  static Future<void> initialize() async {
    if (_hasInitialized) return;
    _hasInitialized = true;

    // 1. Environment variables
    try {
      await dotenv.load(fileName: ".env");
    } catch (e) {
      debugPrint("dotenv load warning: $e");
    }

    // 2. Firebase & Cloud Messaging
    try {
      await Firebase.initializeApp();
      FirebaseMessaging.onBackgroundMessage(firebaseMessagingBackgroundHandler);

      // Subscribe to topic in background without blocking
      FirebaseMessaging.instance.subscribeToTopic('all').catchError((e) {
        debugPrint("FCM subscribeToTopic warning: $e");
      });

      FirebaseMessaging.onMessage.listen((RemoteMessage message) async {
        final senderId = message.data['senderId'];
        final currentUser = BackupService.instance.currentUser;
        if (currentUser != null && senderId == currentUser.id) return;

        if (message.notification != null) {
          await AppNotificationProvider.saveMessageToPrefs(
            message.messageId ?? DateTime.now().millisecondsSinceEpoch.toString(),
            message.notification!.title ?? 'New Message',
            message.notification!.body ?? '',
          );
          AppNotificationProvider.updateStream.add(null);
          NotificationService.instance.showFCMNotification(message);
        }
      });
    } catch (e) {
      debugPrint("Firebase init warning: $e");
    }

    // 3. Notification Service
    try {
      await NotificationService.instance.init();
    } catch (e) {
      debugPrint("NotificationService init warning: $e");
    }

    // 4. Backup Service
    try {
      await BackupService.instance.init();
    } catch (e) {
      debugPrint("BackupService init warning: $e");
    }

    // 5. CourseWeb Sync Worker
    try {
      await CourseWebSyncService.instance.initBackgroundSync();
    } catch (e) {
      debugPrint("CourseWebSyncService init warning: $e");
    }
  }
}
