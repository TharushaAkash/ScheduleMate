class CourseWebNotification {
  final int? id;
  final String moodleNotificationId;
  final String subject;
  final String? fullContent;
  final String? sender;
  final String? courseName;
  final String? originalUrl;
  final DateTime? notificationCreatedAt;
  final bool isRead;
  final DateTime lastSyncedAt;
  final DateTime createdAt;

  CourseWebNotification({
    this.id,
    required this.moodleNotificationId,
    required this.subject,
    this.fullContent,
    this.sender,
    this.courseName,
    this.originalUrl,
    this.notificationCreatedAt,
    this.isRead = false,
    required this.lastSyncedAt,
    required this.createdAt,
  });

  /// Short preview of content for list tiles and notifications.
  String get snippet {
    if (fullContent == null || fullContent!.isEmpty) return '';
    final plain = fullContent!.replaceAll(RegExp(r'<[^>]*>'), ' ').replaceAll(RegExp(r'\s+'), ' ').trim();
    if (plain.length <= 140) return plain;
    return '${plain.substring(0, 140)}...';
  }

  /// Categorize notifications based on subject or course name.
  String get category {
    final s = subject.toLowerCase();
    final c = (courseName ?? '').toLowerCase();
    if (s.contains('exam') || c.contains('exam')) return 'Examination';
    if (s.contains('assignment') || s.contains('submission') || s.contains('due')) return 'Assignment';
    if (s.contains('lab') || s.contains('practical')) return 'Lab / Practical';
    if (s.contains('quiz') || s.contains('test')) return 'Quiz / Test';
    if (s.contains('faculty') || c.contains('foc')) return 'Faculty Notice';
    return 'Announcement';
  }

  CourseWebNotification copyWith({
    int? id,
    String? moodleNotificationId,
    String? subject,
    String? fullContent,
    String? sender,
    String? courseName,
    String? originalUrl,
    DateTime? notificationCreatedAt,
    bool? isRead,
    DateTime? lastSyncedAt,
    DateTime? createdAt,
  }) {
    return CourseWebNotification(
      id: id ?? this.id,
      moodleNotificationId: moodleNotificationId ?? this.moodleNotificationId,
      subject: subject ?? this.subject,
      fullContent: fullContent ?? this.fullContent,
      sender: sender ?? this.sender,
      courseName: courseName ?? this.courseName,
      originalUrl: originalUrl ?? this.originalUrl,
      notificationCreatedAt: notificationCreatedAt ?? this.notificationCreatedAt,
      isRead: isRead ?? this.isRead,
      lastSyncedAt: lastSyncedAt ?? this.lastSyncedAt,
      createdAt: createdAt ?? this.createdAt,
    );
  }

  Map<String, dynamic> toMap() {
    return {
      if (id != null) 'id': id,
      'moodle_notification_id': moodleNotificationId,
      'subject': subject,
      'full_content': fullContent,
      'sender': sender,
      'course_name': courseName,
      'original_url': originalUrl,
      'notification_created_at': notificationCreatedAt?.toIso8601String(),
      'is_read': isRead ? 1 : 0,
      'last_synced_at': lastSyncedAt.toIso8601String(),
      'created_at': createdAt.toIso8601String(),
    };
  }

  factory CourseWebNotification.fromMap(Map<String, dynamic> map) {
    return CourseWebNotification(
      id: map['id'] as int?,
      moodleNotificationId: map['moodle_notification_id'] as String,
      subject: map['subject'] as String,
      fullContent: map['full_content'] as String?,
      sender: map['sender'] as String?,
      courseName: map['course_name'] as String?,
      originalUrl: map['original_url'] as String?,
      notificationCreatedAt: map['notification_created_at'] != null
          ? DateTime.tryParse(map['notification_created_at'] as String)
          : null,
      isRead: (map['is_read'] as int? ?? 0) == 1,
      lastSyncedAt: DateTime.parse(map['last_synced_at'] as String),
      createdAt: DateTime.parse(map['created_at'] as String),
    );
  }
}
