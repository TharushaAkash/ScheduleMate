import 'package:html/dom.dart';
import 'package:html/parser.dart' as html_parser;
import 'package:intl/intl.dart';
import '../../models/courseweb_notification.dart';

/// Parses CourseWeb (Moodle) notification centre and popup notification HTML.
class CourseWebNotificationParser {
  /// Parses Moodle AJAX service JSON response (e.g. from message_popup_get_popup_notifications)
  static List<CourseWebNotification> parseJson(dynamic jsonData) {
    final results = <CourseWebNotification>[];
    final seenIds = <String>{};
    final now = DateTime.now();

    try {
      List<dynamic> list = [];
      if (jsonData is List && jsonData.isNotEmpty) {
        final first = jsonData.first;
        if (first is Map && first['data'] != null && first['data']['notifications'] is List) {
          list = first['data']['notifications'];
        }
      } else if (jsonData is Map && jsonData['notifications'] is List) {
        list = jsonData['notifications'];
      }

      for (final item in list) {
        if (item is! Map) continue;
        final id = (item['id'] ?? item['notificationid'] ?? '').toString();
        if (id.isEmpty || seenIds.contains(id)) continue;

        final rawSubject = (item['subject'] ?? item['shortenedsubject'] ?? 'CourseWeb Notification').toString();
        final rawText = (item['text'] ?? item['fullmessage'] ?? rawSubject).toString();
        final timeCreated = item['timecreated'];
        DateTime createdAt = now;
        if (timeCreated is int && timeCreated > 0) {
          createdAt = DateTime.fromMillisecondsSinceEpoch(timeCreated * 1000);
        }

        final contextUrl = item['contexturl']?.toString();
        final isRead = item['read'] == true;

        results.add(CourseWebNotification(
          moodleNotificationId: id,
          subject: _clean(rawSubject),
          fullContent: _clean(rawText),
          originalUrl: contextUrl != null && contextUrl.isNotEmpty ? _normalizeUrl(contextUrl) : null,
          notificationCreatedAt: createdAt,
          isRead: isRead,
          lastSyncedAt: now,
          createdAt: now,
        ));
        seenIds.add(id);
      }
    } catch (_) {}
    return results;
  }

  /// Parses the notification centre page HTML:
  /// https://courseweb.sliit.lk/message/output/popup/notifications.php
  static List<CourseWebNotification> parse(String htmlSource) {
    if (htmlSource.trim().isEmpty) return [];

    final doc = html_parser.parse(htmlSource);
    final results = <CourseWebNotification>[];
    final seenIds = <String>{};
    final now = DateTime.now();

    // 1. Notification items in notification centre or header popup
    // Standard Moodle selectors:
    // [data-region="notification-content-item"]
    // [data-region="notification"]
    // .notification[data-id]
    // .notification-area .notification
    final notificationElements = doc.querySelectorAll(
      '[data-region="notification-content-item"], [data-region="notification"], .notification, .notification-area li, div[data-notification-id]',
    );

    for (final el in notificationElements) {
      final notif = _parseNotificationElement(el, now);
      if (notif != null && !seenIds.contains(notif.moodleNotificationId)) {
        results.add(notif);
        seenIds.add(notif.moodleNotificationId);
      }
    }

    // 2. If standard elements weren't found, check for table layout or list layout (older Moodle themes)
    if (results.isEmpty) {
      final tableRows = doc.querySelectorAll('table.notifications tr, .notification-list-item');
      for (final row in tableRows) {
        final notif = _parseRowElement(row, now);
        if (notif != null && !seenIds.contains(notif.moodleNotificationId)) {
          results.add(notif);
          seenIds.add(notif.moodleNotificationId);
        }
      }
    }

    // 3. Fallback: Check right-panel detail if a single notification is displayed
    if (results.isEmpty) {
      final single = _parseRightPanelSingleNotification(doc, now);
      if (single != null) {
        results.add(single);
      }
    }

    return results;
  }

  static CourseWebNotification? _parseNotificationElement(Element el, DateTime now) {
    final notifId = el.attributes['data-notification-id'] ??
        el.attributes['data-id'] ??
        el.attributes['id']?.replaceAll(RegExp(r'\D'), '');

    final subjectEl = el.querySelector('.notification-message, .subject, h4, h5, .title, strong') ?? el;
    var subject = subjectEl.text.trim();
    if (subject.isEmpty) return null;

    final fullContentEl = el.querySelector('.notification-text, .fulltext, .body, .content, p');
    final fullContent = fullContentEl?.text.trim() ?? el.text.trim();

    final senderEl = el.querySelector('.sender, .author, .user-name, small, .timeago');
    final sender = senderEl?.text.trim();

    final timeEl = el.querySelector('time, .timestamp, .date, small');
    final dateText = timeEl?.attributes['datetime'] ?? timeEl?.text.trim();
    DateTime? createdAt;
    if (dateText != null && dateText.isNotEmpty) {
      createdAt = _parseNotificationDate(dateText);
    }

    final linkEl = el.querySelector('a[href]');
    final originalUrl = linkEl?.attributes['href'];

    final courseEl = el.querySelector('.coursename, .category, .course');
    final courseName = courseEl?.text.trim();

    final isUnread = el.classes.contains('unread') ||
        el.attributes['data-unread'] == 'true' ||
        el.querySelector('.unread-indicator') != null;

    // Stable ID fallback
    final finalId = (notifId != null && notifId.isNotEmpty)
        ? notifId
        : '${subject.hashCode}_${(createdAt?.millisecondsSinceEpoch ?? 0)}';

    return CourseWebNotification(
      moodleNotificationId: finalId,
      subject: _clean(subject),
      fullContent: fullContent.isNotEmpty ? fullContent : subject,
      sender: sender != null ? _clean(sender) : null,
      courseName: courseName != null ? _clean(courseName) : null,
      originalUrl: originalUrl != null ? _normalizeUrl(originalUrl) : null,
      notificationCreatedAt: createdAt ?? now,
      isRead: !isUnread,
      lastSyncedAt: now,
      createdAt: now,
    );
  }

  static CourseWebNotification? _parseRowElement(Element row, DateTime now) {
    final link = row.querySelector('a');
    final subject = link?.text.trim() ?? row.querySelector('td')?.text.trim();
    if (subject == null || subject.isEmpty) return null;

    final id = row.attributes['data-id'] ?? link?.attributes['href']?.replaceAll(RegExp(r'\D'), '') ?? '${subject.hashCode}';

    final text = row.text.trim();
    return CourseWebNotification(
      moodleNotificationId: id,
      subject: _clean(subject),
      fullContent: text,
      lastSyncedAt: now,
      createdAt: now,
      notificationCreatedAt: now,
    );
  }

  static CourseWebNotification? _parseRightPanelSingleNotification(Document doc, DateTime now) {
    final titleEl = doc.querySelector('.notification-content-title, .header h3, h3');
    if (titleEl == null) return null;
    final subject = titleEl.text.trim();
    if (subject.isEmpty) return null;

    final bodyEl = doc.querySelector('.notification-content-body, .notification-body, .message-content');
    final content = bodyEl?.text.trim() ?? '';

    final senderEl = doc.querySelector('.notification-sender, .sender-name');
    final sender = senderEl?.text.trim();

    return CourseWebNotification(
      moodleNotificationId: '${subject.hashCode}',
      subject: _clean(subject),
      fullContent: content.isNotEmpty ? content : subject,
      sender: sender != null ? _clean(sender) : null,
      lastSyncedAt: now,
      createdAt: now,
      notificationCreatedAt: now,
    );
  }

  static DateTime? _parseNotificationDate(String text) {
    try {
      return DateTime.parse(text);
    } catch (_) {}

    final formats = [
      "d MMM yyyy, h:mm a",
      "d MMMM yyyy, h:mm a",
      "EEEE, d MMMM yyyy, h:mm a",
      "d/M/yyyy, h:mm a",
      "yyyy-MM-dd HH:mm",
    ];

    for (final fmt in formats) {
      try {
        return DateFormat(fmt, 'en_US').parseLoose(text);
      } catch (_) {}
    }
    return null;
  }

  static String _clean(String s) => s.replaceAll(RegExp(r'\s+'), ' ').trim();

  static String _normalizeUrl(String href) {
    if (href.startsWith('http://') || href.startsWith('https://')) return href;
    if (href.startsWith('/')) return 'https://courseweb.sliit.lk$href';
    return 'https://courseweb.sliit.lk/$href';
  }
}
