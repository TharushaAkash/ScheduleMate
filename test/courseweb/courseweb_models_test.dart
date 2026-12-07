import 'package:flutter_test/flutter_test.dart';
import 'package:gpa_timetable_app/models/courseweb_assignment.dart';
import 'package:gpa_timetable_app/models/courseweb_notification.dart';
import 'package:gpa_timetable_app/services/courseweb/courseweb_group_filter.dart';

void main() {
  group('CourseWebGroupFilter Campus & Batch Filtering', () {
    test('filters assignments according to selected campus', () {
      const malabeTask = 'Lab 09 Submission – Malabe – Y3.S1.WE.SE.0102';
      const kandyTask = 'Lab 09 Submission – Kandy UNI – Y3.S1.WE.SE.0102';
      const northernTask = 'Lab 09 Submission – Northern UNI – Y3.S1.WE.SE.0102';
      const coursewideTask = 'Final Project Documentation Submission';

      // 1. When Malabe is selected:
      expect(CourseWebGroupFilter.isRelevant(malabeTask, campus: 'Malabe'), isTrue);
      expect(CourseWebGroupFilter.isRelevant(kandyTask, campus: 'Malabe'), isFalse);
      expect(CourseWebGroupFilter.isRelevant(northernTask, campus: 'Malabe'), isFalse);
      expect(CourseWebGroupFilter.isRelevant(coursewideTask, campus: 'Malabe'), isTrue);

      // 2. When Kandy is selected:
      expect(CourseWebGroupFilter.isRelevant(kandyTask, campus: 'Kandy'), isTrue);
      expect(CourseWebGroupFilter.isRelevant(malabeTask, campus: 'Kandy'), isFalse);

      // 3. When Northern is selected:
      expect(CourseWebGroupFilter.isRelevant(northernTask, campus: 'Northern'), isTrue);
      expect(CourseWebGroupFilter.isRelevant(malabeTask, campus: 'Northern'), isFalse);

      // 4. When All is selected:
      expect(CourseWebGroupFilter.isRelevant(malabeTask, campus: 'All'), isTrue);
      expect(CourseWebGroupFilter.isRelevant(kandyTask, campus: 'All'), isTrue);
      expect(CourseWebGroupFilter.isRelevant(northernTask, campus: 'All'), isTrue);
    });
  });

  group('CourseWebAssignment Model', () {
    test('computes submission status and deadline flags accurately', () {
      final now = DateTime.now();

      final submitted = CourseWebAssignment(
        moodleEventId: '101',
        moodleAssignmentId: '201',
        title: 'Networking Lab',
        assignmentUrl: 'https://courseweb.sliit.lk/mod/assign/view.php?id=201',
        dueAt: now.subtract(const Duration(days: 2)),
        submissionStatus: 'Submitted for grading',
        gradingStatus: 'Graded',
        lastSyncedAt: now,
        createdAt: now,
        updatedAt: now,
      );

      expect(submitted.isSubmitted, isTrue);
      expect(submitted.isGraded, isTrue);
      expect(submitted.isOverdue, isFalse);

      final overdue = CourseWebAssignment(
        moodleEventId: '102',
        moodleAssignmentId: '202',
        title: 'SE Project',
        assignmentUrl: 'https://courseweb.sliit.lk/mod/assign/view.php?id=202',
        dueAt: now.subtract(const Duration(hours: 5)),
        submissionStatus: 'No submissions have been made yet',
        gradingStatus: 'Not graded',
        lastSyncedAt: now,
        createdAt: now,
        updatedAt: now,
      );

      expect(overdue.isSubmitted, isFalse);
      expect(overdue.isGraded, isFalse);
      expect(overdue.isOverdue, isTrue);

      final dueSoon = CourseWebAssignment(
        moodleEventId: '103',
        moodleAssignmentId: '203',
        title: 'Quiz 01',
        assignmentUrl: 'https://courseweb.sliit.lk/mod/assign/view.php?id=203',
        dueAt: now.add(const Duration(hours: 12)),
        submissionStatus: 'No submissions have been made yet',
        gradingStatus: 'Not graded',
        lastSyncedAt: now,
        createdAt: now,
        updatedAt: now,
      );

      expect(dueSoon.isDueSoon, isTrue);
      expect(dueSoon.isOverdue, isFalse);
    });

    test('serializes to and from Map accurately', () {
      final now = DateTime.now();
      final a = CourseWebAssignment(
        id: 42,
        moodleEventId: 'evt_1',
        moodleAssignmentId: 'assign_1',
        title: 'Assignment Title',
        courseName: 'IT3020',
        assignmentUrl: 'https://courseweb.sliit.lk/assign',
        calendarTimestamp: 12345678,
        dueAt: now,
        submissionStatus: 'Submitted for grading',
        gradingStatus: 'Not graded',
        isRead: true,
        lastSyncedAt: now,
        createdAt: now,
        updatedAt: now,
      );

      final map = a.toMap();
      final revived = CourseWebAssignment.fromMap(map);

      expect(revived.id, 42);
      expect(revived.moodleEventId, 'evt_1');
      expect(revived.moodleAssignmentId, 'assign_1');
      expect(revived.title, 'Assignment Title');
      expect(revived.courseName, 'IT3020');
      expect(revived.isRead, isTrue);
      expect(revived.isSubmitted, isTrue);
    });
  });

  group('CourseWebNotification Model', () {
    test('categorizes based on keywords and provides snippet', () {
      final now = DateTime.now();
      final exam = CourseWebNotification(
        moodleNotificationId: 'notif_1',
        subject: 'Final Exam Seating Arrangements',
        fullContent: '<p>Please check your exam hall and seat number before entering.</p>',
        lastSyncedAt: now,
        createdAt: now,
      );

      expect(exam.category, 'Examination');
      expect(exam.snippet, 'Please check your exam hall and seat number before entering.');

      final fac = CourseWebNotification(
        moodleNotificationId: 'notif_2',
        subject: 'Dean Welcome Address',
        courseName: 'FOC - Faculty Notices',
        fullContent: 'Welcome to the new academic semester!',
        lastSyncedAt: now,
        createdAt: now,
      );

      expect(fac.category, 'Faculty Notice');
    });
  });
}
