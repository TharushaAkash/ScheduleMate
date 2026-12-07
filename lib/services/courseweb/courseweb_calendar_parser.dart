import 'package:html/dom.dart';
import 'package:html/parser.dart' as html_parser;
import '../../models/courseweb_assignment.dart';

/// Parsed calendar assignment event before assignment view page details are retrieved.
class CalendarAssignmentEvent {
  final String moodleEventId;
  final String moodleAssignmentId;
  final String title;
  final String assignmentUrl;
  final int? calendarTimestamp;
  final DateTime dueDate;
  final String? courseName;

  CalendarAssignmentEvent({
    required this.moodleEventId,
    required this.moodleAssignmentId,
    required this.title,
    required this.assignmentUrl,
    this.calendarTimestamp,
    required this.dueDate,
    this.courseName,
  });

  CourseWebAssignment toAssignment() {
    final now = DateTime.now();
    return CourseWebAssignment(
      moodleEventId: moodleEventId,
      moodleAssignmentId: moodleAssignmentId,
      title: title,
      courseName: courseName,
      assignmentUrl: assignmentUrl,
      calendarTimestamp: calendarTimestamp,
      dueAt: dueDate,
      lastSyncedAt: now,
      createdAt: now,
      updatedAt: now,
    );
  }
}

/// Parses CourseWeb (Moodle) calendar HTML pages.
/// Strictly looks for assignment due events:
/// li[data-region="event-item"][data-event-component="mod_assign"][data-event-eventtype="due"]
class CourseWebCalendarParser {
  static List<CalendarAssignmentEvent> parse(String htmlSource) {
    if (htmlSource.trim().isEmpty) return [];

    final doc = html_parser.parse(htmlSource);
    final results = <CalendarAssignmentEvent>[];
    final seenEventIds = <String>{};

    // Target the verified selector:
    // li[data-region="event-item"][data-event-component="mod_assign"][data-event-eventtype="due"]
    final eventItems = doc.querySelectorAll('li[data-region="event-item"]');

    for (final item in eventItems) {
      // Must be assignment component
      final component = item.attributes['data-event-component'];
      if (component != 'mod_assign') continue;

      // Must be due event
      final eventType = item.attributes['data-event-eventtype'];
      if (eventType != 'due') continue;

      // Locate view-event link
      final link = item.querySelector('a[data-action="view-event"]') ?? item.querySelector('a[href*="mod/assign/view.php"]');
      if (link == null) continue;

      // Extract moodle event ID
      final eventId = link.attributes['data-event-id'] ??
          item.attributes['data-event-id'] ??
          _extractQueryParam(link.attributes['href'] ?? '', 'eventid');
      if (eventId == null || eventId.trim().isEmpty) continue;

      // Deduplicate in current calendar page
      if (seenEventIds.contains(eventId)) continue;

      // Extract assignment URL & assignment ID
      final href = link.attributes['href'] ?? '';
      if (href.trim().isEmpty) continue;

      final assignmentId = _extractQueryParam(href, 'id');
      if (assignmentId == null || assignmentId.trim().isEmpty) continue;

      // Extract title: check .eventname or title attribute
      final eventNameSpan = link.querySelector('.eventname');
      var rawTitle = eventNameSpan?.text.trim() ?? link.attributes['title']?.trim() ?? '';
      if (rawTitle.isEmpty) continue;

      // Clean " is due" suffix if present
      if (rawTitle.toLowerCase().endsWith(' is due')) {
        rawTitle = rawTitle.substring(0, rawTitle.length - ' is due'.length).trim();
      }

      // Extract day timestamp from ancestor <td>
      final dayTimestamp = _findDayTimestamp(item);
      DateTime dueDate;
      if (dayTimestamp != null && dayTimestamp > 0) {
        dueDate = DateTime.fromMillisecondsSinceEpoch(dayTimestamp * 1000);
      } else {
        dueDate = DateTime.now();
      }

      // Try extracting module/course info from title if structured (e.g. "... - Y3.S1.WE.SE.0102")
      final courseName = _extractCourseNameFromTitle(rawTitle);

      results.add(CalendarAssignmentEvent(
        moodleEventId: eventId.trim(),
        moodleAssignmentId: assignmentId.trim(),
        title: rawTitle,
        assignmentUrl: _normalizeUrl(href),
        calendarTimestamp: dayTimestamp,
        dueDate: dueDate,
        courseName: courseName,
      ));

      seenEventIds.add(eventId);
    }

    return results;
  }

  static int? _findDayTimestamp(Element element) {
    Element? curr = element.parent;
    while (curr != null) {
      final tsStr = curr.attributes['data-day-timestamp'];
      if (tsStr != null && tsStr.isNotEmpty) {
        return int.tryParse(tsStr);
      }
      curr = curr.parent;
    }
    return null;
  }

  static String? _extractQueryParam(String url, String paramName) {
    try {
      final uri = Uri.parse(url);
      return uri.queryParameters[paramName];
    } catch (_) {
      final reg = RegExp('[?&]$paramName=([^&#]+)');
      final match = reg.firstMatch(url);
      return match?.group(1);
    }
  }

  static String _normalizeUrl(String href) {
    if (href.startsWith('http://') || href.startsWith('https://')) {
      return href;
    }
    if (href.startsWith('/')) {
      return 'https://courseweb.sliit.lk$href';
    }
    return 'https://courseweb.sliit.lk/$href';
  }

  static String? _extractCourseNameFromTitle(String title) {
    // E.g. "Lab 09 Submission – Malabe – Y3.S1.WE.SE.0102"
    final delimiters = ['–', '-', '|'];
    for (final d in delimiters) {
      if (title.contains(d)) {
        final parts = title.split(d).map((p) => p.trim()).where((p) => p.isNotEmpty).toList();
        if (parts.length >= 2) {
          final lastPart = parts.last;
          if (RegExp(r'Y\d\.S\d|[A-Z]{2,4}\d{4}').hasMatch(lastPart)) {
            return lastPart;
          }
        }
      }
    }
    return null;
  }
}
