import '../database_helper.dart';
import '../../models/courseweb_assignment.dart';
import 'courseweb_assignment_parser.dart';
import 'courseweb_calendar_service.dart';
import 'courseweb_group_filter.dart';
import 'courseweb_http_client.dart';

class SyncAssignmentResult {
  final int totalDiscovered;
  final int newlyInserted;
  final int updated;
  final List<CourseWebAssignment> assignments;

  SyncAssignmentResult({
    required this.totalDiscovered,
    required this.newlyInserted,
    required this.updated,
    required this.assignments,
  });
}

/// Service that coordinates assignment discovery from calendar and detailed status synchronization.
class CourseWebAssignmentService {
  final CourseWebHttpClient _client;
  final CourseWebCalendarService _calendarService;
  final DatabaseHelper _dbHelper;

  CourseWebAssignmentService({
    CourseWebHttpClient? client,
    CourseWebCalendarService? calendarService,
    DatabaseHelper? dbHelper,
  })  : _client = client ?? CourseWebHttpClient(),
        _calendarService = calendarService ?? CourseWebCalendarService(client: client),
        _dbHelper = dbHelper ?? DatabaseHelper.instance;

  /// Performs a full synchronization of CourseWeb assignments:
  /// 1. Discovers assignments from calendar views (current, next, previous months)
  /// 2. For each assignment, requests the assignment view page to retrieve exact deadline and submission status
  /// 3. Saves / updates records in SQLite database
  Future<SyncAssignmentResult> syncAssignments() async {
    // 1. Discover events from calendar
    final allEvents = await _calendarService.fetchAllNearAssignments();
    if (allEvents.isEmpty) {
      final existing = await _dbHelper.getCourseWebAssignments();
      return SyncAssignmentResult(
        totalDiscovered: 0,
        newlyInserted: 0,
        updated: 0,
        assignments: existing,
      );
    }

    // 2. Filter events by the student's active batch/group and campus
    final activeGroupInfo = await CourseWebGroupFilter.getActiveNotifiedGroup();
    final sem = activeGroupInfo['semester'];
    final grp = activeGroupInfo['group'];
    final sub = activeGroupInfo['subGroup'];
    final campus = activeGroupInfo['campus'];

    final events = allEvents.where((e) =>
      CourseWebGroupFilter.isRelevant(
        e.title,
        semester: sem,
        group: grp,
        subGroup: sub,
        campus: campus,
      ),
    ).toList();

    int insertedCount = 0;
    int updatedCount = 0;
    final now = DateTime.now();

    for (final event in events) {
      final existing = await _dbHelper.getCourseWebAssignmentByEventId(event.moodleEventId);

      // Fetch assignment page details
      ParsedAssignmentDetails? details;
      try {
        final html = await _client.get(event.assignmentUrl);
        details = CourseWebAssignmentParser.parse(html, assignmentId: event.moodleAssignmentId);
      } catch (_) {
        // If page is currently inaccessible, use calendar data
      }

      final exactDueDate = details?.dueDate ?? event.dueDate;

      // Determine final title: event.title from the calendar is always authentic.
      // Never allow generic Moodle structural words like 'Blocks' or 'Navigation'.
      String finalTitle = event.title;
      if (details != null &&
          details.title.isNotEmpty &&
          !CourseWebAssignmentParser.isGenericTitle(details.title)) {
        finalTitle = details.title;
      }

      final finalCourseName = details?.courseName ?? event.courseName ?? existing?.courseName;

      final updatedAssignment = CourseWebAssignment(
        id: existing?.id,
        moodleEventId: event.moodleEventId,
        moodleAssignmentId: event.moodleAssignmentId,
        title: finalTitle,
        courseName: finalCourseName,
        courseId: existing?.courseId,
        assignmentUrl: event.assignmentUrl,
        calendarTimestamp: event.calendarTimestamp,
        openedAt: details?.openedAt ?? existing?.openedAt,
        dueAt: exactDueDate,
        submissionStatus: details?.submissionStatus ?? existing?.submissionStatus,
        gradingStatus: details?.gradingStatus ?? existing?.gradingStatus,
        isRead: existing?.isRead ?? false,
        lastSyncedAt: now,
        createdAt: existing?.createdAt ?? now,
        updatedAt: now,
      );

      await _dbHelper.upsertCourseWebAssignment(updatedAssignment);
      if (existing == null) {
        insertedCount++;
      } else {
        updatedCount++;
      }
    }

    final all = await _dbHelper.getCourseWebAssignments();
    return SyncAssignmentResult(
      totalDiscovered: events.length,
      newlyInserted: insertedCount,
      updated: updatedCount,
      assignments: all,
    );
  }

  /// Refreshes details for a single assignment.
  Future<CourseWebAssignment?> refreshAssignmentDetails(CourseWebAssignment assignment) async {
    try {
      final html = await _client.get(assignment.assignmentUrl);
      final details = CourseWebAssignmentParser.parse(html, assignmentId: assignment.moodleAssignmentId);
      final now = DateTime.now();

      final cleanTitle = (details.title.isNotEmpty && !CourseWebAssignmentParser.isGenericTitle(details.title))
          ? details.title
          : assignment.title;

      final updated = assignment.copyWith(
        title: cleanTitle,
        courseName: details.courseName ?? assignment.courseName,
        dueAt: details.dueDate ?? assignment.dueAt,
        submissionStatus: details.submissionStatus ?? assignment.submissionStatus,
        gradingStatus: details.gradingStatus ?? assignment.gradingStatus,
        lastSyncedAt: now,
        updatedAt: now,
      );

      await _dbHelper.upsertCourseWebAssignment(updated);
      return updated;
    } catch (_) {
      return null;
    }
  }

  /// Purges corrupted 'Blocks' assignment records from previous parsing runs.
  Future<void> cleanupCorruptedAssignments() async {
    await _dbHelper.deleteCorruptedCourseWebAssignments();
  }

  /// Retrieves local assignments from database.
  Future<List<CourseWebAssignment>> getLocalAssignments() async {
    return await _dbHelper.getCourseWebAssignments();
  }
}
