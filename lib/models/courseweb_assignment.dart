class CourseWebAssignment {
  final int? id;
  final String moodleEventId;
  final String moodleAssignmentId;
  final String title;
  final String? courseName;
  final String? courseId;
  final String assignmentUrl;
  final int? calendarTimestamp;
  final DateTime? openedAt;
  final DateTime dueAt;
  final String? submissionStatus;
  final String? gradingStatus;
  final bool isRead;
  final DateTime lastSyncedAt;
  final DateTime createdAt;
  final DateTime updatedAt;

  CourseWebAssignment({
    this.id,
    required this.moodleEventId,
    required this.moodleAssignmentId,
    required this.title,
    this.courseName,
    this.courseId,
    required this.assignmentUrl,
    this.calendarTimestamp,
    this.openedAt,
    required this.dueAt,
    this.submissionStatus,
    this.gradingStatus,
    this.isRead = false,
    required this.lastSyncedAt,
    required this.createdAt,
    required this.updatedAt,
  });

  /// True if CourseWeb shows this assignment has been submitted.
  bool get isSubmitted {
    if (submissionStatus == null) return false;
    final s = submissionStatus!.toLowerCase();
    return s.contains('submitted for grading') ||
        s.contains('submitted') && !s.contains('no submission');
  }

  /// True if CourseWeb shows this assignment has been graded.
  bool get isGraded {
    if (gradingStatus == null) return false;
    final s = gradingStatus!.toLowerCase();
    return s.contains('graded') && !s.contains('not graded');
  }

  /// True if current time is past deadline and assignment was not submitted.
  bool get isOverdue {
    return !isSubmitted && dueAt.isBefore(DateTime.now());
  }

  /// True if deadline is within the next 24 hours and assignment is not submitted or overdue.
  bool get isDueSoon {
    if (isSubmitted || isOverdue) return false;
    final diff = dueAt.difference(DateTime.now());
    return diff.inSeconds > 0 && diff.inHours <= 24;
  }

  /// Human-readable time remaining string.
  String get remainingTimeFormatted {
    final now = DateTime.now();
    if (isSubmitted) return 'Submitted';
    if (dueAt.isBefore(now)) {
      final diff = now.difference(dueAt);
      if (diff.inDays > 0) return 'Overdue by ${diff.inDays}d ${diff.inHours % 24}h';
      if (diff.inHours > 0) return 'Overdue by ${diff.inHours}h ${diff.inMinutes % 60}m';
      return 'Overdue by ${diff.inMinutes}m';
    } else {
      final diff = dueAt.difference(now);
      if (diff.inDays > 0) return '${diff.inDays}d ${diff.inHours % 24}h left';
      if (diff.inHours > 0) return '${diff.inHours}h ${diff.inMinutes % 60}m left';
      return '${diff.inMinutes}m left';
    }
  }

  CourseWebAssignment copyWith({
    int? id,
    String? moodleEventId,
    String? moodleAssignmentId,
    String? title,
    String? courseName,
    String? courseId,
    String? assignmentUrl,
    int? calendarTimestamp,
    DateTime? openedAt,
    DateTime? dueAt,
    String? submissionStatus,
    String? gradingStatus,
    bool? isRead,
    DateTime? lastSyncedAt,
    DateTime? createdAt,
    DateTime? updatedAt,
  }) {
    return CourseWebAssignment(
      id: id ?? this.id,
      moodleEventId: moodleEventId ?? this.moodleEventId,
      moodleAssignmentId: moodleAssignmentId ?? this.moodleAssignmentId,
      title: title ?? this.title,
      courseName: courseName ?? this.courseName,
      courseId: courseId ?? this.courseId,
      assignmentUrl: assignmentUrl ?? this.assignmentUrl,
      calendarTimestamp: calendarTimestamp ?? this.calendarTimestamp,
      openedAt: openedAt ?? this.openedAt,
      dueAt: dueAt ?? this.dueAt,
      submissionStatus: submissionStatus ?? this.submissionStatus,
      gradingStatus: gradingStatus ?? this.gradingStatus,
      isRead: isRead ?? this.isRead,
      lastSyncedAt: lastSyncedAt ?? this.lastSyncedAt,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
    );
  }

  Map<String, dynamic> toMap() {
    return {
      if (id != null) 'id': id,
      'moodle_event_id': moodleEventId,
      'moodle_assignment_id': moodleAssignmentId,
      'title': title,
      'course_name': courseName,
      'course_id': courseId,
      'assignment_url': assignmentUrl,
      'calendar_timestamp': calendarTimestamp,
      'opened_at': openedAt?.toIso8601String(),
      'due_at': dueAt.toIso8601String(),
      'submission_status': submissionStatus,
      'grading_status': gradingStatus,
      'is_read': isRead ? 1 : 0,
      'last_synced_at': lastSyncedAt.toIso8601String(),
      'created_at': createdAt.toIso8601String(),
      'updated_at': updatedAt.toIso8601String(),
    };
  }

  factory CourseWebAssignment.fromMap(Map<String, dynamic> map) {
    return CourseWebAssignment(
      id: map['id'] as int?,
      moodleEventId: map['moodle_event_id'] as String,
      moodleAssignmentId: map['moodle_assignment_id'] as String,
      title: map['title'] as String,
      courseName: map['course_name'] as String?,
      courseId: map['course_id'] as String?,
      assignmentUrl: map['assignment_url'] as String,
      calendarTimestamp: map['calendar_timestamp'] as int?,
      openedAt: map['opened_at'] != null ? DateTime.tryParse(map['opened_at'] as String) : null,
      dueAt: DateTime.parse(map['due_at'] as String),
      submissionStatus: map['submission_status'] as String?,
      gradingStatus: map['grading_status'] as String?,
      isRead: (map['is_read'] as int? ?? 0) == 1,
      lastSyncedAt: DateTime.parse(map['last_synced_at'] as String),
      createdAt: DateTime.parse(map['created_at'] as String),
      updatedAt: DateTime.parse(map['updated_at'] as String),
    );
  }
}
