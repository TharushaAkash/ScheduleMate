import 'courseweb_calendar_parser.dart';
import 'courseweb_http_client.dart';

/// Fetches calendar pages from CourseWeb and extracts assignment events.
class CourseWebCalendarService {
  final CourseWebHttpClient _client;

  CourseWebCalendarService({CourseWebHttpClient? client})
      : _client = client ?? CourseWebHttpClient();

  /// Fetches assignments from the current month's calendar view.
  Future<List<CalendarAssignmentEvent>> fetchCurrentMonthAssignments() async {
    final now = DateTime.now();
    final timeSeconds = (now.millisecondsSinceEpoch / 1000).round();
    final url = 'https://courseweb.sliit.lk/calendar/view.php?view=month&time=$timeSeconds&course=1';
    final html = await _client.get(url);
    return CourseWebCalendarParser.parse(html);
  }

  /// Fetches assignments for a specific month (given any DateTime within that month).
  Future<List<CalendarAssignmentEvent>> fetchMonthAssignments(DateTime monthDate) async {
    final timeSeconds = (monthDate.millisecondsSinceEpoch / 1000).round();
    final url = 'https://courseweb.sliit.lk/calendar/view.php?view=month&time=$timeSeconds&course=1';
    final html = await _client.get(url);
    return CourseWebCalendarParser.parse(html);
  }

  /// Fetches upcoming assignments view if available on CourseWeb.
  Future<List<CalendarAssignmentEvent>> fetchUpcomingAssignments() async {
    const url = 'https://courseweb.sliit.lk/calendar/view.php?view=upcoming&course=1';
    try {
      final html = await _client.get(url);
      return CourseWebCalendarParser.parse(html);
    } catch (_) {
      return [];
    }
  }

  /// Fetches assignments spanning current month, previous month, and next month to catch all near deadlines.
  Future<List<CalendarAssignmentEvent>> fetchAllNearAssignments() async {
    final now = DateTime.now();
    final prevMonth = DateTime(now.year, now.month - 1, 1);
    final nextMonth = DateTime(now.year, now.month + 1, 1);

    final allEvents = <String, CalendarAssignmentEvent>{};

    try {
      final current = await fetchCurrentMonthAssignments();
      for (final e in current) {
        allEvents[e.moodleEventId] = e;
      }
    } catch (e) {
      // Allow fallback if specific month errors
    }

    try {
      final next = await fetchMonthAssignments(nextMonth);
      for (final e in next) {
        allEvents[e.moodleEventId] = e;
      }
    } catch (_) {}

    try {
      final prev = await fetchMonthAssignments(prevMonth);
      for (final e in prev) {
        allEvents[e.moodleEventId] = e;
      }
    } catch (_) {}

    return allEvents.values.toList();
  }
}
