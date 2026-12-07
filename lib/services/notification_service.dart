import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:intl/intl.dart';
import 'package:timezone/timezone.dart' as tz;
import 'package:timezone/data/latest_all.dart' as tz_data;
import 'package:flutter_timezone/flutter_timezone.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:firebase_messaging/firebase_messaging.dart';

import '../models/timetable_entry.dart';
import '../models/courseweb_assignment.dart';
import '../models/courseweb_notification.dart';

class NotificationService {
  NotificationService._internal();
  static final NotificationService instance = NotificationService._internal();

  final FlutterLocalNotificationsPlugin _plugin =
      FlutterLocalNotificationsPlugin();

  static const _channelId = 'class_reminders';
  static const _channelName = 'Class Reminders';
  static const _announcementChannelId = 'lms_announcements';
  static const _announcementChannelName = 'LMS Announcements';
  static const _fcmChannelId = 'fcm_updates';
  static const _fcmChannelName = 'App Updates';
  static const _assignmentChannelId = 'assignment_reminders';
  static const _assignmentChannelName = 'Assignment Reminders';
  static const _courseWebDeadlineChannelId = 'courseweb_deadlines';
  static const _courseWebDeadlineChannelName = 'CourseWeb Deadlines';
  static const _courseWebNotificationChannelId = 'courseweb_notifications';
  static const _courseWebNotificationChannelName = 'CourseWeb Notifications';

  Future<void> init() async {
    tz_data.initializeTimeZones();
    try {
      final timeZoneName = await FlutterTimezone.getLocalTimezone();
      tz.setLocalLocation(tz.getLocation(timeZoneName.toString()));
    } catch (e) {
      // Fallback to Sri Lanka IST
      try {
        tz.setLocalLocation(tz.getLocation('Asia/Colombo'));
      } catch (_) {}
    }

    const androidInit = AndroidInitializationSettings('@mipmap/ic_launcher');
    const iosInit = DarwinInitializationSettings(
      requestAlertPermission: true,
      requestBadgePermission: true,
      requestSoundPermission: true,
    );
    const initSettings =
        InitializationSettings(android: androidInit, iOS: iosInit);
    await _plugin.initialize(
      initSettings,
      onDidReceiveNotificationResponse: (NotificationResponse response) {},
    );

    final androidImpl = _plugin
        .resolvePlatformSpecificImplementation<
            AndroidFlutterLocalNotificationsPlugin>();

    const androidChannel = AndroidNotificationChannel(
      _channelId,
      _channelName,
      description: 'Reminders 30 minutes before each scheduled class',
      importance: Importance.high,
    );
    await androidImpl?.createNotificationChannel(androidChannel);

    // Request notification permission on Android 13+
    await androidImpl?.requestNotificationsPermission();
    // Request exact alarm permission (Android 12+)
    await androidImpl?.requestExactAlarmsPermission();

    const announcementChannel = AndroidNotificationChannel(
      _announcementChannelId,
      _announcementChannelName,
      description: 'New announcements imported from CourseWeb',
      importance: Importance.high,
    );
    await androidImpl?.createNotificationChannel(announcementChannel);
    
    const fcmChannel = AndroidNotificationChannel(
      _fcmChannelId,
      _fcmChannelName,
      description: 'Important updates and messages from developers',
      importance: Importance.high,
    );
    await androidImpl?.createNotificationChannel(fcmChannel);

    const assignmentChannel = AndroidNotificationChannel(
      _assignmentChannelId,
      _assignmentChannelName,
      description: 'Reminders for assignment milestones',
      importance: Importance.high,
    );
    await androidImpl?.createNotificationChannel(assignmentChannel);

    const cwDeadlineChannel = AndroidNotificationChannel(
      _courseWebDeadlineChannelId,
      _courseWebDeadlineChannelName,
      description: 'Deadlines and reminders for CourseWeb assignments',
      importance: Importance.high,
    );
    await androidImpl?.createNotificationChannel(cwDeadlineChannel);

    const cwNotifChannel = AndroidNotificationChannel(
      _courseWebNotificationChannelId,
      _courseWebNotificationChannelName,
      description: 'Official CourseWeb notifications and exam notices',
      importance: Importance.high,
    );
    await androidImpl?.createNotificationChannel(cwNotifChannel);

    await _plugin
        .resolvePlatformSpecificImplementation<
            IOSFlutterLocalNotificationsPlugin>()
        ?.requestPermissions(alert: true, badge: true, sound: true);
  }

  /// Returns true if the app can schedule exact alarms on this device.
  Future<bool> canScheduleExactAlarms() async {
    final androidImpl = _plugin
        .resolvePlatformSpecificImplementation<
            AndroidFlutterLocalNotificationsPlugin>();
    if (androidImpl == null) return false;
    return await androidImpl.canScheduleExactNotifications() ?? false;
  }

  /// Schedules a repeating weekly notification before [entry] starts.
  Future<tz.TZDateTime?> scheduleClassReminder(
      TimetableEntry entry, int minutes, int notificationId) async {
    final startParts = entry.startTime.split(':');
    if (startParts.length != 2) return null;
    final hour = int.tryParse(startParts[0]);
    final minute = int.tryParse(startParts[1]);
    if (hour == null || minute == null) return null;

    final weekday = _weekdayNumber(entry.day);
    if (weekday == null) return null;

    final now = tz.TZDateTime.now(tz.local);
    var classTime = tz.TZDateTime(
        tz.local, now.year, now.month, now.day, hour, minute);
    while (classTime.weekday != weekday) {
      classTime = classTime.add(const Duration(days: 1));
    }
    var reminderTime = classTime.subtract(Duration(minutes: minutes));
    if (reminderTime.isBefore(now)) {
      reminderTime = reminderTime.add(const Duration(days: 7));
    }

    final title = minutes == 0
        ? '${entry.moduleName} is starting now!'
        : '${entry.moduleName} starts in $minutes minutes';

    final weekdays = ['', 'Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];
    final dayLabel = weekdays[reminderTime.weekday];
    final fireHH = reminderTime.hour.toString().padLeft(2, '0');
    final fireMM = reminderTime.minute.toString().padLeft(2, '0');
    final fireLabel = '$dayLabel $fireHH:$fireMM';

    await _plugin.zonedSchedule(
      notificationId,
      title,
      '${entry.moduleCode.isNotEmpty ? '${entry.moduleCode} • ' : ''}'
          '${entry.venue.isNotEmpty ? 'Venue: ${entry.venue} • ' : ''}'
          'Class at ${entry.startTime} | Alarm: $fireLabel',
      reminderTime,
      const NotificationDetails(
        android: AndroidNotificationDetails(
          _channelId,
          _channelName,
          importance: Importance.high,
          priority: Priority.high,
        ),
        iOS: DarwinNotificationDetails(),
      ),
      androidScheduleMode: await canScheduleExactAlarms()
          ? AndroidScheduleMode.alarmClock
          : AndroidScheduleMode.exactAllowWhileIdle,
      uiLocalNotificationDateInterpretation:
          UILocalNotificationDateInterpretation.absoluteTime,
      matchDateTimeComponents: DateTimeComponents.dayOfWeekAndTime,
    );

    return reminderTime;
  }

  /// Schedules all timetable class reminders.
  Future<String> scheduleAll(List<TimetableEntry> entries) async {
    await cancelAll();

    final prefs = await SharedPreferences.getInstance();
    final reminderMinutes = prefs.getInt('notification_time') ?? 30;

    int scheduled = 0;
    final List<String> skipped = [];
    final List<String> alarmLines = [];

    for (final e in entries) {
      final weekday = _weekdayNumber(e.day);
      if (weekday == null) {
        skipped.add('${e.day} ${e.startTime} [unknown day]');
        continue;
      }

      if (e.startTime == '00:00' || e.startTime.isEmpty) {
        skipped.add('${e.day} [invalid time "${e.startTime}"]');
        continue;
      }

      final mainTime =
          await scheduleClassReminder(e, reminderMinutes, e.notificationId);
      if (reminderMinutes != 5) {
        await scheduleClassReminder(e, 5, e.notificationId + 100000);
      }
      await scheduleClassReminder(e, 0, e.notificationId + 200000);

      scheduled++;
      if (mainTime != null) {
        final hh = mainTime.hour.toString().padLeft(2, '0');
        final mm = mainTime.minute.toString().padLeft(2, '0');
        final wd = ['','Mon','Tue','Wed','Thu','Fri','Sat','Sun'];
        final alarmDay = wd[mainTime.weekday];
        alarmLines.add('${e.day.substring(0, 3)} ${e.startTime} -> alarm $alarmDay $hh:$mm');
      }
    }

    final tzName = tz.local.name;
    final exactOk = await canScheduleExactAlarms();
    final modeLabel = exactOk ? '[OK] AlarmClock' : '[!] ExactWhileIdle (grant Alarms permission!)';
    final skippedText =
        skipped.isEmpty ? '' : '\nSkipped: ${skipped.join(', ')}';
    final alarmSummary = alarmLines.take(5).join('\n');
    final moreText = alarmLines.length > 5
        ? '\n+${alarmLines.length - 5} more…'
        : '';
    final fullBody =
        'Mode: $modeLabel\nTZ: $tzName | ${reminderMinutes}min reminders\n$alarmSummary$moreText$skippedText';

    await _plugin.show(
      7999,
      'Scheduled $scheduled / ${entries.length} classes ✅',
      fullBody,
      NotificationDetails(
        android: AndroidNotificationDetails(
          _channelId,
          _channelName,
          importance: Importance.defaultImportance,
          priority: Priority.defaultPriority,
          styleInformation: BigTextStyleInformation(fullBody),
        ),
        iOS: const DarwinNotificationDetails(),
      ),
    );

    return 'Scheduled $scheduled classes | $modeLabel\n'
        '${reminderMinutes}min + 5min + at-start reminders\n'
        '${alarmLines.take(3).join("\n")}'
        '${alarmLines.length > 3 ? "\n+${alarmLines.length - 3} more" : ''}';
  }

  Future<void> showFCMNotification(RemoteMessage message) async {
    final title = message.notification?.title ?? 'New Message';
    final body = message.notification?.body ?? '';
    await _plugin.show(
      message.messageId.hashCode,
      title,
      body,
      const NotificationDetails(
        android: AndroidNotificationDetails(
          _fcmChannelId,
          _fcmChannelName,
          importance: Importance.high,
          priority: Priority.high,
        ),
        iOS: DarwinNotificationDetails(),
      ),
    );
  }

  Future<void> scheduleAssignmentReminder(int id, String title, String body, DateTime deadline) async {
    var reminderTime = tz.TZDateTime.from(deadline, tz.local).subtract(const Duration(hours: 24));
    final now = tz.TZDateTime.now(tz.local);
    if (deadline.isBefore(DateTime.now())) return;
    if (reminderTime.isBefore(now)) {
      reminderTime = now.add(const Duration(minutes: 15)); 
    }

    await _plugin.zonedSchedule(
      id,
      title,
      body,
      reminderTime,
      const NotificationDetails(
        android: AndroidNotificationDetails(
          _assignmentChannelId,
          _assignmentChannelName,
          importance: Importance.high,
          priority: Priority.high,
          styleInformation: BigTextStyleInformation(''),
        ),
        iOS: DarwinNotificationDetails(),
      ),
      androidScheduleMode: await canScheduleExactAlarms()
          ? AndroidScheduleMode.alarmClock
          : AndroidScheduleMode.exactAllowWhileIdle,
      uiLocalNotificationDateInterpretation: UILocalNotificationDateInterpretation.absoluteTime,
    );
  }

  // ---------- CourseWeb Deadlines & Notification Alerts ----------

  /// Schedules deadline reminders (24h, 12h, 6h, 1h) for CourseWeb assignment.
  /// Automatically skips already submitted assignments.
  Future<void> scheduleCourseWebDeadlineReminders(CourseWebAssignment assignment) async {
    if (assignment.id == null) return;

    // If verified submitted or overdue, cancel any existing reminders
    if (assignment.isSubmitted) {
      await cancelCourseWebDeadlineReminders(assignment.id!);
      return;
    }

    final now = DateTime.now();
    if (assignment.dueAt.isBefore(now)) {
      await cancelCourseWebDeadlineReminders(assignment.id!);
      return;
    }

    final offsets = [
      const Duration(hours: 24),
      const Duration(hours: 12),
      const Duration(hours: 6),
      const Duration(hours: 1),
    ];
    final labels = ['24 hours', '12 hours', '6 hours', '1 hour'];

    for (int i = 0; i < offsets.length; i++) {
      final notifId = 800000 + (assignment.id! * 10) + i;
      final reminderTime = assignment.dueAt.subtract(offsets[i]);

      if (reminderTime.isAfter(now)) {
        final tzReminder = tz.TZDateTime.from(reminderTime, tz.local);
        final formattedDue = DateFormat('EEE, d MMM h:mm a').format(assignment.dueAt);
        final coursePrefix = (assignment.courseName != null && assignment.courseName!.isNotEmpty)
            ? '${assignment.courseName} • '
            : '';

        await _plugin.zonedSchedule(
          notifId,
          'Deadline in ${labels[i]}: ${assignment.title}',
          '${coursePrefix}Due at $formattedDue',
          tzReminder,
          const NotificationDetails(
            android: AndroidNotificationDetails(
              _courseWebDeadlineChannelId,
              _courseWebDeadlineChannelName,
              importance: Importance.high,
              priority: Priority.high,
              styleInformation: BigTextStyleInformation(''),
            ),
            iOS: DarwinNotificationDetails(),
          ),
          androidScheduleMode: await canScheduleExactAlarms()
              ? AndroidScheduleMode.alarmClock
              : AndroidScheduleMode.exactAllowWhileIdle,
          uiLocalNotificationDateInterpretation:
              UILocalNotificationDateInterpretation.absoluteTime,
        );
      } else {
        // Cancel reminder for past intervals
        await _plugin.cancel(notifId);
      }
    }
  }

  /// Cancels all 4 deadline reminders for a specific CourseWeb assignment.
  Future<void> cancelCourseWebDeadlineReminders(int assignmentId) async {
    for (int i = 0; i < 4; i++) {
      final notifId = 800000 + (assignmentId * 10) + i;
      await _plugin.cancel(notifId);
    }
  }

  /// Sends a local notification alert when a new CourseWeb notification is discovered.
  Future<void> showCourseWebNotificationAlert(CourseWebNotification n) async {
    final notifId = 700000 + (n.moodleNotificationId.hashCode % 100000).abs();
    final body = n.snippet.isNotEmpty ? n.snippet : 'New university notice on CourseWeb';
    await _plugin.show(
      notifId,
      'CourseWeb: ${n.subject}',
      body,
      const NotificationDetails(
        android: AndroidNotificationDetails(
          _courseWebNotificationChannelId,
          _courseWebNotificationChannelName,
          importance: Importance.high,
          priority: Priority.high,
          styleInformation: BigTextStyleInformation(''),
        ),
        iOS: DarwinNotificationDetails(),
      ),
    );
  }

  Future<void> cancelNotification(int id) async {
    await _plugin.cancel(id);
  }

  Future<void> cancelAll() async => _plugin.cancelAll();

  int? _weekdayNumber(String day) {
    const map = {
      'Monday': DateTime.monday,
      'Tuesday': DateTime.tuesday,
      'Wednesday': DateTime.wednesday,
      'Thursday': DateTime.thursday,
      'Friday': DateTime.friday,
      'Saturday': DateTime.saturday,
      'Sunday': DateTime.sunday,
    };
    return map[day];
  }
}
