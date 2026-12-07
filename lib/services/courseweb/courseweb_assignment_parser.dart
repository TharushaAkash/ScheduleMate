import 'package:html/dom.dart';
import 'package:html/parser.dart' as html_parser;
import 'package:intl/intl.dart';

/// Parsed assignment page details from https://courseweb.sliit.lk/mod/assign/view.php?id=...
class ParsedAssignmentDetails {
  final String title;
  final String assignmentId;
  final DateTime? dueDate;
  final String? rawDueDate;
  final DateTime? openedAt;
  final String? submissionStatus;
  final String? gradingStatus;
  final String? timeRemaining;
  final String? courseName;

  ParsedAssignmentDetails({
    required this.title,
    required this.assignmentId,
    this.dueDate,
    this.rawDueDate,
    this.openedAt,
    this.submissionStatus,
    this.gradingStatus,
    this.timeRemaining,
    this.courseName,
  });
}

/// Dedicated parser for CourseWeb assignment view pages.
class CourseWebAssignmentParser {
  /// Parses the HTML of a CourseWeb assignment page.
  static ParsedAssignmentDetails parse(String htmlSource, {required String assignmentId}) {
    final doc = html_parser.parse(htmlSource);

    // 1. Title
    final title = _extractTitle(doc);

    // 2. Course Name (from breadcrumbs or page header)
    final courseName = _extractCourseName(doc);

    // 3. Exact Due Date / Time
    String? rawDueDate;
    DateTime? dueDate;

    // Look for verified <div><strong>Due:</strong> Sunday, 1 November 2026, 12:00 AM</div>
    final dueDivs = doc.querySelectorAll('div');
    for (final div in dueDivs) {
      final strong = div.querySelector('strong');
      if (strong != null && strong.text.trim().toLowerCase().contains('due:')) {
        final text = div.text.replaceFirst(strong.text, '').trim();
        if (text.isNotEmpty) {
          rawDueDate = text;
          dueDate = parseCourseWebDate(text);
          break;
        }
      }
    }

    // 4. Submission Table Extraction
    String? submissionStatus;
    String? gradingStatus;
    String? timeRemaining;

    final tableRows = doc.querySelectorAll('tr, .generaltable tr');
    for (final row in tableRows) {
      final cells = row.querySelectorAll('th, td');
      if (cells.length >= 2) {
        final headerText = cells[0].text.trim().toLowerCase();
        final valueText = cells[1].text.trim();

        if (headerText.contains('submission status')) {
          submissionStatus = valueText;
        } else if (headerText.contains('grading status')) {
          gradingStatus = valueText;
        } else if (headerText.contains('due date') && dueDate == null) {
          rawDueDate = valueText;
          dueDate = parseCourseWebDate(valueText);
        } else if (headerText.contains('time remaining')) {
          timeRemaining = valueText;
        }
      }
    }

    // Fallback search for submission status if not in standard table
    if (submissionStatus == null) {
      final fullText = doc.body?.text ?? '';
      if (fullText.contains('No submissions have been made yet')) {
        submissionStatus = 'No submissions have been made yet';
      } else if (fullText.contains('Submitted for grading')) {
        submissionStatus = 'Submitted for grading';
      }
    }

    if (gradingStatus == null) {
      final fullText = doc.body?.text ?? '';
      if (fullText.contains('Not graded')) {
        gradingStatus = 'Not graded';
      } else if (fullText.contains('Graded')) {
        gradingStatus = 'Graded';
      }
    }

    return ParsedAssignmentDetails(
      title: title,
      assignmentId: assignmentId,
      dueDate: dueDate,
      rawDueDate: rawDueDate,
      submissionStatus: submissionStatus,
      gradingStatus: gradingStatus,
      timeRemaining: timeRemaining,
      courseName: courseName,
    );
  }

  /// Checks if an extracted title is a generic Moodle structural/navigation label.
  static bool isGenericTitle(String? title) {
    if (title == null) return true;
    final t = title.trim().toLowerCase();
    return t.isEmpty ||
        t == 'blocks' ||
        t == 'main content' ||
        t == 'navigation' ||
        t == 'administration' ||
        t == 'assignment' ||
        t == 'skip to main content' ||
        t == 'course content' ||
        t == 'site announcements' ||
        t == 'announcements' ||
        t == 'general';
  }

  static String _extractTitle(Document doc) {
    // 1. Check verified Moodle activity title selectors (excluding sr-only / accesshide / hidden)
    final candidateSelectors = [
      'h2.activityname',
      'h1.activityname',
      '.page-header-headings h1',
      '.page-header-headings h2',
      '.activity-header h1',
      '.activity-header h2',
      '#region-main h2',
      'div[role="main"] h2',
      '#region-main h1',
      'div[role="main"] h1',
      'ol.breadcrumb li:last-child',
      '.breadcrumb li:last-child',
      'h2',
      'h1',
    ];

    for (final selector in candidateSelectors) {
      final elements = doc.querySelectorAll(selector);
      for (final el in elements) {
        // Exclude screen-reader only elements and hidden sidebar block headings
        final className = (el.attributes['class'] ?? '').toLowerCase();
        if (className.contains('sr-only') ||
            className.contains('accesshide') ||
            className.contains('d-none') ||
            className.contains('hidden')) {
          continue;
        }

        var text = el.text.trim();
        // Remove "Assignment" badge prefix if repeated
        if (text.toLowerCase().startsWith('assignment') && text.length > 'assignment'.length) {
          final remaining = text.substring('assignment'.length).trim();
          if (remaining.isNotEmpty) text = remaining;
        }

        if (!isGenericTitle(text)) {
          return text;
        }
      }
    }

    // 2. Fallback to <title> tag if no heading matched
    final titleEl = doc.querySelector('title');
    if (titleEl != null) {
      var titleText = titleEl.text.trim();
      if (titleText.contains('|')) {
        titleText = titleText.split('|').first.trim();
      }
      if (titleText.contains(':')) {
        final parts = titleText.split(':').map((p) => p.trim()).where((p) => p.isNotEmpty).toList();
        for (final p in parts) {
          if (!isGenericTitle(p) && !p.toLowerCase().startsWith('course')) {
            return p;
          }
        }
      } else if (!isGenericTitle(titleText)) {
        return titleText;
      }
    }

    return '';
  }

  static String? _extractCourseName(Document doc) {
    // Check breadcrumbs
    final breadcrumbLinks = doc.querySelectorAll('.breadcrumb a, ol.breadcrumb li a');
    for (final a in breadcrumbLinks) {
      final href = a.attributes['href'] ?? '';
      if (href.contains('/course/view.php')) {
        final text = a.text.trim();
        if (text.isNotEmpty && !text.toLowerCase().contains('home') && !text.toLowerCase().contains('my courses')) {
          return text;
        }
      }
    }
    return null;
  }

  /// Parses CourseWeb dates using Asia/Colombo (+05:30) context.
  /// Examples:
  /// "Sunday, 1 November 2026, 12:00 AM"
  /// "Monday, 14 July 2026, 11:59 PM"
  /// "1 November 2026, 12:00 AM"
  static DateTime? parseCourseWebDate(String text) {
    final cleaned = text.replaceAll(RegExp(r'\s+'), ' ').trim();
    if (cleaned.isEmpty) return null;

    final formats = [
      "EEEE, d MMMM yyyy, h:mm a",
      "EEEE, d MMMM yyyy, hh:mm a",
      "EEEE, d MMM yyyy, h:mm a",
      "d MMMM yyyy, h:mm a",
      "d MMMM yyyy, hh:mm a",
      "d MMM yyyy, h:mm a",
      "yyyy-MM-dd HH:mm:ss",
      "yyyy-MM-dd HH:mm",
    ];

    for (final fmt in formats) {
      try {
        final parsed = DateFormat(fmt, 'en_US').parseLoose(cleaned);
        // CourseWeb dates are in Asia/Colombo time (+05:30)
        return DateTime(
          parsed.year,
          parsed.month,
          parsed.day,
          parsed.hour,
          parsed.minute,
          parsed.second,
        );
      } catch (_) {}
    }

    // Regex fallback for non-standard formats: e.g. "Sunday, 1 November 2026, 12:00 AM"
    final regex = RegExp(
      r'(?:([A-Za-z]+),\s+)?(\d{1,2})\s+([A-Za-z]+)\s+(\d{4})(?:,\s+(\d{1,2}):(\d{2})\s*(AM|PM)?)?',
      caseSensitive: false,
    );
    final match = regex.firstMatch(cleaned);
    if (match != null) {
      try {
        final day = int.parse(match.group(2)!);
        final monthStr = match.group(3)!;
        final year = int.parse(match.group(4)!);

        var hour = match.group(5) != null ? int.parse(match.group(5)!) : 0;
        final minute = match.group(6) != null ? int.parse(match.group(6)!) : 0;
        final ampm = match.group(7)?.toUpperCase();

        if (ampm == 'PM' && hour < 12) hour += 12;
        if (ampm == 'AM' && hour == 12) hour = 0;

        final month = _monthNumber(monthStr);
        if (month != null) {
          return DateTime(year, month, day, hour, minute);
        }
      } catch (_) {}
    }

    return null;
  }

  static int? _monthNumber(String monthStr) {
    const months = {
      'jan': 1, 'january': 1,
      'feb': 2, 'february': 2,
      'mar': 3, 'march': 3,
      'apr': 4, 'april': 4,
      'may': 5,
      'jun': 6, 'june': 6,
      'jul': 7, 'july': 7,
      'aug': 8, 'august': 8,
      'sep': 9, 'september': 9,
      'oct': 10, 'october': 10,
      'nov': 11, 'november': 11,
      'dec': 12, 'december': 12,
    };
    return months[monthStr.toLowerCase()];
  }
}
