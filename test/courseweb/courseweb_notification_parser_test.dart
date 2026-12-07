import 'package:flutter_test/flutter_test.dart';
import 'package:gpa_timetable_app/services/courseweb/courseweb_notification_parser.dart';

void main() {
  group('CourseWebNotificationParser', () {
    const verifiedNotificationHtml = '''
    <div class="notification-area">
      <div data-region="notification" data-notification-id="88102" class="notification unread">
        <h4 class="notification-message">End Semester Examination Timetable - 2026</h4>
        <div class="notification-text">
          The final examination schedule for Semester 2 has now been officially published on the portal. Please verify your hall allocations.
        </div>
        <small class="sender">Faculty of Computing Examination Unit</small>
        <span class="coursename">FOC - Examination Notices</span>
        <time datetime="2026-10-15T09:30:00">15 Oct 2026, 9:30 AM</time>
        <a href="https://courseweb.sliit.lk/mod/forum/discuss.php?d=112233">View full notice</a>
      </div>

      <div data-region="notification" data-notification-id="88103" class="notification">
        <h4 class="notification-message">Lab Practical Guidelines Y3.S1</h4>
        <div class="notification-text">
          Please download the attached document for the upcoming networking laboratory assessment.
        </div>
        <small class="sender">Dr. Samantha Silva</small>
        <span class="coursename">SE3020 - Distributed Systems</span>
        <time datetime="2026-10-14T14:15:00">14 Oct 2026, 2:15 PM</time>
        <a href="https://courseweb.sliit.lk/mod/forum/discuss.php?d=112234">View guidelines</a>
      </div>

      <!-- Duplicate notification ID (should be deduplicated) -->
      <div data-region="notification" data-notification-id="88102" class="notification">
        <h4 class="notification-message">Duplicate notice</h4>
      </div>
    </div>
    ''';

    test('extracts notification centre items, category, and unread state', () {
      final list = CourseWebNotificationParser.parse(verifiedNotificationHtml);

      expect(list.length, 2);

      final examNotif = list[0];
      expect(examNotif.moodleNotificationId, '88102');
      expect(examNotif.subject, 'End Semester Examination Timetable - 2026');
      expect(examNotif.category, 'Examination');
      expect(examNotif.isRead, isFalse);
      expect(examNotif.sender, 'Faculty of Computing Examination Unit');
      expect(examNotif.courseName, 'FOC - Examination Notices');
      expect(examNotif.originalUrl, 'https://courseweb.sliit.lk/mod/forum/discuss.php?d=112233');

      final labNotif = list[1];
      expect(labNotif.moodleNotificationId, '88103');
      expect(labNotif.subject, 'Lab Practical Guidelines Y3.S1');
      expect(labNotif.category, 'Lab / Practical');
      expect(labNotif.isRead, isTrue);
      expect(labNotif.sender, 'Dr. Samantha Silva');
    });

    test('parses Moodle AJAX message_popup_get_popup_notifications JSON payload', () {
      final sampleAjaxJson = [
        {
          "error": false,
          "data": {
            "notifications": [
              {
                "id": 99881,
                "subject": "Assignment 01 submission received",
                "text": "You have submitted your assignment submission for Assignment 01",
                "timecreated": 1762776000,
                "read": false,
                "contexturl": "https://courseweb.sliit.lk/mod/assign/view.php?id=5544"
              }
            ],
            "unreadcount": 1
          }
        }
      ];

      final list = CourseWebNotificationParser.parseJson(sampleAjaxJson);
      expect(list.length, 1);
      expect(list.first.moodleNotificationId, '99881');
      expect(list.first.subject, 'Assignment 01 submission received');
      expect(list.first.isRead, isFalse);
      expect(list.first.originalUrl, 'https://courseweb.sliit.lk/mod/assign/view.php?id=5544');
    });

    test('handles empty HTML gracefully', () {
      expect(CourseWebNotificationParser.parse(''), isEmpty);
    });
  });
}
