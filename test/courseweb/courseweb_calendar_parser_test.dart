import 'package:flutter_test/flutter_test.dart';
import 'package:gpa_timetable_app/services/courseweb/courseweb_calendar_parser.dart';

void main() {
  group('CourseWebCalendarParser', () {
    const verifiedCalendarHtml = '''
    <table>
      <tbody>
        <tr>
          <td data-day-timestamp="1793471400">
            <div class="day-number-circle">1</div>
            <ul class="events">
              <!-- Actual assignment due event -->
              <li data-region="event-item"
                  data-event-component="mod_assign"
                  data-event-eventtype="due"
                  data-event-folded="true">
                <a data-action="view-event"
                   data-event-id="67082"
                   href="https://courseweb.sliit.lk/mod/assign/view.php?id=496578"
                   title="Lab 09 Submission – Malabe – Y3.S1.WE.SE.0102 is due">
                  <span class="eventname">Lab 09 Submission – Malabe – Y3.S1.WE.SE.0102 is due</span>
                </a>
              </li>

              <!-- Non-assignment event: quiz due (should be ignored) -->
              <li data-region="event-item"
                  data-event-component="mod_quiz"
                  data-event-eventtype="due"
                  data-event-folded="true">
                <a data-action="view-event"
                   data-event-id="99901"
                   href="https://courseweb.sliit.lk/mod/quiz/view.php?id=12345"
                   title="Online Quiz 02 is due">
                  <span class="eventname">Online Quiz 02 is due</span>
                </a>
              </li>

              <!-- Non-assignment event: general site event (should be ignored) -->
              <li data-region="event-item"
                  data-event-component="mod_assign"
                  data-event-eventtype="open"
                  data-event-folded="true">
                <a data-action="view-event"
                   data-event-id="99902"
                   href="https://courseweb.sliit.lk/mod/assign/view.php?id=55555"
                   title="Assignment opened">
                  <span class="eventname">Assignment opened</span>
                </a>
              </li>
            </ul>
          </td>

          <!-- Another day with another assignment and a duplicate event -->
          <td data-day-timestamp="1793557800">
            <div class="day-number-circle">2</div>
            <ul class="events">
              <li data-region="event-item"
                  data-event-component="mod_assign"
                  data-event-eventtype="due"
                  data-event-folded="true">
                <a data-action="view-event"
                   data-event-id="67083"
                   href="https://courseweb.sliit.lk/mod/assign/view.php?id=496579"
                   title="Software Engineering Project Report is due">
                  <span class="eventname">Software Engineering Project Report is due</span>
                </a>
              </li>

              <!-- Duplicate appearance of event 67082 (should be deduplicated) -->
              <li data-region="event-item"
                  data-event-component="mod_assign"
                  data-event-eventtype="due"
                  data-event-folded="true">
                <a data-action="view-event"
                   data-event-id="67082"
                   href="https://courseweb.sliit.lk/mod/assign/view.php?id=496578"
                   title="Lab 09 Submission – Malabe – Y3.S1.WE.SE.0102 is due">
                  <span class="eventname">Lab 09 Submission – Malabe – Y3.S1.WE.SE.0102 is due</span>
                </a>
              </li>

              <!-- Malformed item missing ID (should be skipped safely) -->
              <li data-region="event-item"
                  data-event-component="mod_assign"
                  data-event-eventtype="due">
                <a data-action="view-event" href="" title="Incomplete Item">
                  <span class="eventname">Incomplete</span>
                </a>
              </li>
            </ul>
          </td>
        </tr>
      </tbody>
    </table>
    ''';

    test('extracts verified SLIIT assignments and filters out non-assignment events', () {
      final events = CourseWebCalendarParser.parse(verifiedCalendarHtml);

      // Exactly 2 valid assignments (67082 and 67083), ignoring quiz, open event, duplicate, and malformed
      expect(events.length, 2);

      final first = events[0];
      expect(first.moodleEventId, '67082');
      expect(first.moodleAssignmentId, '496578');
      expect(first.title, 'Lab 09 Submission – Malabe – Y3.S1.WE.SE.0102');
      expect(first.assignmentUrl, 'https://courseweb.sliit.lk/mod/assign/view.php?id=496578');
      expect(first.calendarTimestamp, 1793471400);
      expect(first.courseName, 'Y3.S1.WE.SE.0102');

      final second = events[1];
      expect(second.moodleEventId, '67083');
      expect(second.moodleAssignmentId, '496579');
      expect(second.title, 'Software Engineering Project Report');
      expect(second.calendarTimestamp, 1793557800);
    });

    test('handles empty or malformed HTML gracefully', () {
      expect(CourseWebCalendarParser.parse(''), isEmpty);
      expect(CourseWebCalendarParser.parse('<html><body><div>No calendar here</div></body></html>'), isEmpty);
    });
  });
}
