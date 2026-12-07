import 'package:flutter_test/flutter_test.dart';
import 'package:gpa_timetable_app/services/courseweb/courseweb_assignment_parser.dart';

void main() {
  group('CourseWebAssignmentParser', () {
    const verifiedAssignmentHtml = '''
    <!DOCTYPE html>
    <html>
      <head><title>Lab 09 Submission</title></head>
      <body>
        <ol class="breadcrumb">
          <li><a href="https://courseweb.sliit.lk/my/">Home</a></li>
          <li><a href="https://courseweb.sliit.lk/course/view.php?id=1234">SE3020 - Distributed Systems</a></li>
          <li><span>Lab 09 Submission</span></li>
        </ol>

        <h2 class="activityname">Lab 09 Submission – Malabe – Y3.S1.WE.SE.0102</h2>

        <!-- Verified Due div -->
        <div>
          <strong>Due:</strong>
          Sunday, 1 November 2026, 12:00 AM
        </div>

        <table class="generaltable submissionstatustable">
          <tbody>
            <tr>
              <th>Submission status</th>
              <td>No submissions have been made yet</td>
            </tr>
            <tr>
              <th>Grading status</th>
              <td>Not graded</td>
            </tr>
            <tr>
              <th>Due date</th>
              <td>Sunday, 1 November 2026, 12:00 AM</td>
            </tr>
            <tr>
              <th>Time remaining</th>
              <td>Assignment is overdue by: 9 days 9 hours</td>
            </tr>
          </tbody>
        </table>
      </body>
    </html>
    ''';

    const submittedAssignmentHtml = '''
    <!DOCTYPE html>
    <html>
      <body>
        <h2>Assignment 01 - Cloud Architecture</h2>
        <div>
          <strong>Due:</strong>
          Monday, 14 July 2026, 11:59 PM
        </div>
        <table class="generaltable">
          <tr>
            <th>Submission status</th>
            <td>Submitted for grading</td>
          </tr>
          <tr>
            <th>Grading status</th>
            <td>Graded</td>
          </tr>
        </table>
      </body>
    </html>
    ''';

    test('extracts exact due date, submission status, and grading status from verified SLIIT page', () {
      final details = CourseWebAssignmentParser.parse(
        verifiedAssignmentHtml,
        assignmentId: '496578',
      );

      expect(details.title, 'Lab 09 Submission – Malabe – Y3.S1.WE.SE.0102');
      expect(details.assignmentId, '496578');
      expect(details.submissionStatus, 'No submissions have been made yet');
      expect(details.gradingStatus, 'Not graded');
      expect(details.courseName, 'SE3020 - Distributed Systems');
      expect(details.dueDate, DateTime(2026, 11, 1, 0, 0));
    });

    test('identifies submitted and graded assignment status', () {
      final details = CourseWebAssignmentParser.parse(
        submittedAssignmentHtml,
        assignmentId: '98765',
      );

      expect(details.submissionStatus, 'Submitted for grading');
      expect(details.gradingStatus, 'Graded');
      expect(details.dueDate, DateTime(2026, 7, 14, 23, 59));
    });

    test('ignores Moodle sidebar Blocks heading and extracts authentic activity title', () {
      const htmlWithBlocksSidebar = '''
      <!DOCTYPE html>
      <html>
        <head><title>CourseWeb: Lab 04 - Microservices</title></head>
        <body>
          <div id="block-region-side-pre">
            <h2 class="sr-only">Blocks</h2>
            <div class="block">Navigation</div>
          </div>
          <div id="region-main">
            <div role="main">
              <div class="page-header-headings">
                <h1>Lab 04 - Microservices</h1>
              </div>
            </div>
          </div>
        </body>
      </html>
      ''';

      final details = CourseWebAssignmentParser.parse(htmlWithBlocksSidebar, assignmentId: '1234');
      expect(details.title, 'Lab 04 - Microservices');
      expect(CourseWebAssignmentParser.isGenericTitle('Blocks'), isTrue);
      expect(CourseWebAssignmentParser.isGenericTitle('Lab 04 - Microservices'), isFalse);
    });

    test('parses various date formats reliably', () {
      expect(
        CourseWebAssignmentParser.parseCourseWebDate('Sunday, 1 November 2026, 12:00 AM'),
        DateTime(2026, 11, 1, 0, 0),
      );
      expect(
        CourseWebAssignmentParser.parseCourseWebDate('Monday, 14 July 2026, 11:59 PM'),
        DateTime(2026, 7, 14, 23, 59),
      );
      expect(
        CourseWebAssignmentParser.parseCourseWebDate('Friday, 23 October 2026, 9:30 AM'),
        DateTime(2026, 10, 23, 9, 30),
      );
    });
  });
}
