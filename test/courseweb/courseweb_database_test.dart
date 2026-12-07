import 'package:flutter_test/flutter_test.dart';
import 'package:gpa_timetable_app/models/courseweb_assignment.dart';
import 'package:gpa_timetable_app/models/courseweb_notification.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('CourseWeb Database Schema and Operations', () {
    test('assignment schema map matches sqlite columns and types', () {
      final now = DateTime.now();
      final a = CourseWebAssignment(
        id: 1,
        moodleEventId: 'ev_123',
        moodleAssignmentId: 'assign_456',
        title: 'Network Security Lab',
        courseName: 'IT3040',
        assignmentUrl: 'https://courseweb.sliit.lk/mod/assign/view.php?id=456',
        calendarTimestamp: 1793471400,
        openedAt: now.subtract(const Duration(days: 7)),
        dueAt: now.add(const Duration(days: 3)),
        submissionStatus: 'No submissions have been made yet',
        gradingStatus: 'Not graded',
        isRead: false,
        lastSyncedAt: now,
        createdAt: now,
        updatedAt: now,
      );

      final map = a.toMap();
      expect(map['moodle_event_id'], 'ev_123');
      expect(map['moodle_assignment_id'], 'assign_456');
      expect(map['title'], 'Network Security Lab');
      expect(map['course_name'], 'IT3040');
      expect(map['is_read'], 0);
      expect(map['submission_status'], 'No submissions have been made yet');
      expect(map['grading_status'], 'Not graded');

      final fromMap = CourseWebAssignment.fromMap(map);
      expect(fromMap.moodleEventId, a.moodleEventId);
      expect(fromMap.moodleAssignmentId, a.moodleAssignmentId);
      expect(fromMap.title, a.title);
      expect(fromMap.isRead, isFalse);
    });

    test('notification schema map matches sqlite columns and types', () {
      final now = DateTime.now();
      final n = CourseWebNotification(
        id: 1,
        moodleNotificationId: 'notif_999',
        subject: 'Faculty of Computing Notice',
        fullContent: 'Lectures for tomorrow will be conducted online.',
        sender: 'Dean Office',
        courseName: 'FOC Notices',
        originalUrl: 'https://courseweb.sliit.lk/notice/1',
        notificationCreatedAt: now,
        isRead: false,
        lastSyncedAt: now,
        createdAt: now,
      );

      final map = n.toMap();
      expect(map['moodle_notification_id'], 'notif_999');
      expect(map['subject'], 'Faculty of Computing Notice');
      expect(map['full_content'], 'Lectures for tomorrow will be conducted online.');
      expect(map['sender'], 'Dean Office');
      expect(map['is_read'], 0);

      final fromMap = CourseWebNotification.fromMap(map);
      expect(fromMap.moodleNotificationId, n.moodleNotificationId);
      expect(fromMap.subject, n.subject);
      expect(fromMap.isRead, isFalse);
    });
  });
}
