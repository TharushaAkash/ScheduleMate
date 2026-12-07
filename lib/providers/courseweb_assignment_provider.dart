import 'package:flutter/foundation.dart';
import 'package:intl/intl.dart';
import '../models/courseweb_assignment.dart';
import '../services/courseweb/courseweb_assignment_service.dart';
import '../services/courseweb/courseweb_group_filter.dart';
import '../services/notification_service.dart';

enum CourseWebAssignmentFilter {
  all,
  upcoming,
  dueSoon,
  overdue,
  submitted,
  graded,
}

class CourseWebAssignmentProvider extends ChangeNotifier {
  final CourseWebAssignmentService _assignmentService = CourseWebAssignmentService();
  final NotificationService _notificationService = NotificationService.instance;

  List<CourseWebAssignment> _assignments = [];
  bool _isLoading = false;
  String? _errorMessage;
  CourseWebAssignmentFilter _currentFilter = CourseWebAssignmentFilter.upcoming;
  String _searchQuery = '';
  String? _activeSemester;
  String? _activeGroup;
  String? _activeSubGroup;
  String _selectedCampus = 'All';

  // Weekly view state
  bool _isWeekFilterEnabled = true; // Default: show current week
  DateTime _focusWeekDate = DateTime.now();

  List<CourseWebAssignment> get allAssignments => _assignments;
  bool get isLoading => _isLoading;
  String? get errorMessage => _errorMessage;
  CourseWebAssignmentFilter get currentFilter => _currentFilter;
  String get searchQuery => _searchQuery;
  String? get activeSemester => _activeSemester;
  String? get activeGroup => _activeGroup;
  String? get activeSubGroup => _activeSubGroup;
  String get selectedCampus => _selectedCampus;

  bool get isWeekFilterEnabled => _isWeekFilterEnabled;
  DateTime get focusWeekDate => _focusWeekDate;

  /// Monday 00:00:00 of focus week
  DateTime get weekStart {
    final d = DateTime(_focusWeekDate.year, _focusWeekDate.month, _focusWeekDate.day);
    return d.subtract(Duration(days: d.weekday - 1));
  }

  /// Sunday 23:59:59 of focus week
  DateTime get weekEnd {
    return weekStart.add(const Duration(days: 6, hours: 23, minutes: 59, seconds: 59));
  }

  String get weekRangeLabel {
    final startFmt = DateFormat('d MMM').format(weekStart);
    final endFmt = DateFormat('d MMM').format(weekEnd);
    return '$startFmt – $endFmt';
  }

  bool get isCurrentWeek {
    final now = DateTime.now();
    return now.isAfter(weekStart.subtract(const Duration(seconds: 1))) &&
           now.isBefore(weekEnd.add(const Duration(seconds: 1)));
  }

  List<CourseWebAssignment> get _baseList {
    if (!_isWeekFilterEnabled) return _assignments;
    final start = weekStart;
    final end = weekEnd;
    return _assignments.where((a) =>
      a.dueAt.isAfter(start.subtract(const Duration(seconds: 1))) &&
      a.dueAt.isBefore(end.add(const Duration(seconds: 1)))
    ).toList();
  }

  int get totalCount => _baseList.length;
  int get upcomingCount => _baseList.where((a) => !a.isSubmitted && !a.isOverdue).length;
  int get dueSoonCount => _baseList.where((a) => a.isDueSoon).length;
  int get overdueCount => _baseList.where((a) => a.isOverdue).length;
  int get submittedCount => _baseList.where((a) => a.isSubmitted).length;
  int get gradedCount => _baseList.where((a) => a.isGraded).length;

  List<CourseWebAssignment> get filteredAssignments {
    var list = _baseList;

    // Filter by category
    switch (_currentFilter) {
      case CourseWebAssignmentFilter.upcoming:
        list = list.where((a) => !a.isSubmitted && !a.isOverdue).toList();
        break;
      case CourseWebAssignmentFilter.dueSoon:
        list = list.where((a) => a.isDueSoon).toList();
        break;
      case CourseWebAssignmentFilter.overdue:
        list = list.where((a) => a.isOverdue).toList();
        break;
      case CourseWebAssignmentFilter.submitted:
        list = list.where((a) => a.isSubmitted).toList();
        break;
      case CourseWebAssignmentFilter.graded:
        list = list.where((a) => a.isGraded).toList();
        break;
      case CourseWebAssignmentFilter.all:
        break;
    }

    // Filter by search query
    if (_searchQuery.trim().isNotEmpty) {
      final q = _searchQuery.toLowerCase();
      list = list.where((a) {
        final title = a.title.toLowerCase();
        final course = (a.courseName ?? '').toLowerCase();
        return title.contains(q) || course.contains(q);
      }).toList();
    }

    // Sort by nearest deadline first
    list.sort((a, b) => a.dueAt.compareTo(b.dueAt));
    return list;
  }

  void setFilter(CourseWebAssignmentFilter filter) {
    _currentFilter = filter;
    notifyListeners();
  }

  void setSearchQuery(String q) {
    _searchQuery = q;
    notifyListeners();
  }

  void nextWeek() {
    _focusWeekDate = _focusWeekDate.add(const Duration(days: 7));
    notifyListeners();
  }

  void previousWeek() {
    _focusWeekDate = _focusWeekDate.subtract(const Duration(days: 7));
    notifyListeners();
  }

  void resetToCurrentWeek() {
    _focusWeekDate = DateTime.now();
    _isWeekFilterEnabled = true;
    notifyListeners();
  }

  void toggleWeekFilter() {
    _isWeekFilterEnabled = !_isWeekFilterEnabled;
    notifyListeners();
  }

  Future<void> setSelectedCampus(String campus) async {
    _selectedCampus = campus;
    await CourseWebGroupFilter.setSelectedCampus(campus);
    await loadLocalAssignments();
    syncAssignments();
  }

  Future<void> _refreshActiveGroup() async {
    final groupInfo = await CourseWebGroupFilter.getActiveNotifiedGroup();
    _activeSemester = groupInfo['semester'];
    _activeGroup = groupInfo['group'];
    _activeSubGroup = groupInfo['subGroup'];
    _selectedCampus = groupInfo['campus'] ?? 'All';
  }

  Future<void> loadLocalAssignments() async {
    await _refreshActiveGroup();
    final raw = await _assignmentService.getLocalAssignments();
    final hasCorrupted = raw.any((a) => a.title.trim().toLowerCase() == 'blocks');

    if (hasCorrupted) {
      // Clean up previous 'Blocks' corrupted entries and immediately refresh
      await _assignmentService.cleanupCorruptedAssignments();
      final cleaned = await _assignmentService.getLocalAssignments();
      _assignments = cleaned.where((a) =>
        CourseWebGroupFilter.isRelevant(
          a.title,
          semester: _activeSemester,
          group: _activeGroup,
          subGroup: _activeSubGroup,
          campus: _selectedCampus,
        ),
      ).toList();
      notifyListeners();
      syncAssignments();
      return;
    }

    _assignments = raw.where((a) =>
      CourseWebGroupFilter.isRelevant(
        a.title,
        semester: _activeSemester,
        group: _activeGroup,
        subGroup: _activeSubGroup,
        campus: _selectedCampus,
      ),
    ).toList();
    notifyListeners();
  }

  Future<void> syncAssignments() async {
    _isLoading = true;
    _errorMessage = null;
    notifyListeners();

    try {
      await _refreshActiveGroup();
      final result = await _assignmentService.syncAssignments();
      _assignments = result.assignments.where((a) =>
        CourseWebGroupFilter.isRelevant(
          a.title,
          semester: _activeSemester,
          group: _activeGroup,
          subGroup: _activeSubGroup,
          campus: _selectedCampus,
        ),
      ).toList();

      // Update notifications
      for (final a in _assignments) {
        await _notificationService.scheduleCourseWebDeadlineReminders(a);
      }
    } catch (e) {
      _errorMessage = e.toString();
      final raw = await _assignmentService.getLocalAssignments();
      _assignments = raw.where((a) =>
        CourseWebGroupFilter.isRelevant(
          a.title,
          semester: _activeSemester,
          group: _activeGroup,
          subGroup: _activeSubGroup,
          campus: _selectedCampus,
        ),
      ).toList();
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  Future<void> refreshSingleAssignment(CourseWebAssignment assignment) async {
    final updated = await _assignmentService.refreshAssignmentDetails(assignment);
    if (updated != null) {
      final idx = _assignments.indexWhere((a) => a.moodleEventId == updated.moodleEventId);
      if (idx != -1) {
        _assignments[idx] = updated;
      } else {
        _assignments.add(updated);
      }
      await _notificationService.scheduleCourseWebDeadlineReminders(updated);
      notifyListeners();
    }
  }

  Future<void> markRead(int id) async {
    final idx = _assignments.indexWhere((a) => a.id == id);
    if (idx != -1) {
      _assignments[idx] = _assignments[idx].copyWith(isRead: true);
      notifyListeners();
    }
  }
}
