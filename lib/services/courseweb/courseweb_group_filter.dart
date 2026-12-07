import 'package:shared_preferences/shared_preferences.dart';

/// Filters CourseWeb assignments based on the student's active batch/group
/// identified from the Timetable page (where notifications are enabled)
/// and the student's selected campus (Malabe, Kandy, Northern, or All).
class CourseWebGroupFilter {
  static const List<String> availableCampuses = ['All', 'Malabe', 'Kandy', 'Northern'];

  /// Loads the active notified batch, group, and selected campus from SharedPreferences.
  static Future<Map<String, String?>> getActiveNotifiedGroup() async {
    final prefs = await SharedPreferences.getInstance();
    final semester = prefs.getString('notified_semester');
    final group = prefs.getString('notified_group');
    final subGroup = prefs.getString('notified_subgroup');
    final campus = prefs.getString('courseweb_selected_campus') ?? 'All';
    return {
      'semester': semester,
      'group': group,
      'subGroup': subGroup,
      'campus': campus,
    };
  }

  /// Gets the currently selected campus (defaults to 'All').
  static Future<String> getSelectedCampus() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getString('courseweb_selected_campus') ?? 'All';
  }

  /// Saves the user's selected campus.
  static Future<void> setSelectedCampus(String campus) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('courseweb_selected_campus', campus);
  }

  /// Detects campus mention from an assignment title.
  /// Returns 'Malabe', 'Kandy', 'Northern', or null if campus-neutral.
  static String? detectCampusInTitle(String title) {
    final t = title.toUpperCase();
    if (t.contains('MALABE')) return 'Malabe';
    if (t.contains('KANDY')) return 'Kandy';
    if (t.contains('NORTHERN') || t.contains('NOTHERN') || t.contains('JAFFNA')) return 'Northern';
    if (t.contains('METRO')) return 'Metro';
    if (t.contains('KURUNEGALA')) return 'Kurunegala';
    return null;
  }

  /// Determines if an assignment title is relevant to the student's active batch/group and campus.
  ///
  /// Criteria:
  /// 1. Campus Check:
  ///    - If a specific campus is selected (e.g. Malabe, Kandy, Northern):
  ///      If the assignment mentions a DIFFERENT campus, it is FILTERED OUT.
  ///      If the assignment mentions the chosen campus or NO campus (coursewide), it passes.
  /// 2. Batch/Group Check:
  ///    - If no active group/semester is configured yet, all assignments are retained.
  ///    - If the title explicitly mentions the student's group/subgroup, it is KEPT.
  ///    - If the title explicitly mentions a DIFFERENT group, it is FILTERED OUT.
  ///    - If the title does NOT mention any specific group code (common assignment), it is KEPT.
  static bool isRelevant(
    String title, {
    String? semester,
    String? group,
    String? subGroup,
    String? campus,
  }) {
    // 1. Campus filter check
    final activeCampus = campus ?? 'All';
    if (activeCampus.isNotEmpty && activeCampus.toLowerCase() != 'all') {
      final detected = detectCampusInTitle(title);
      // If assignment specifies a campus and it doesn't match the selected campus -> filter out!
      if (detected != null && detected.toLowerCase() != activeCampus.toLowerCase()) {
        return false;
      }
    }

    // 2. Batch / Group filter check
    if ((group == null || group.trim().isEmpty) &&
        (semester == null || semester.trim().isEmpty)) {
      return true; // No group filter configured -> keep all for this campus
    }

    final normalizedTitle = title
        .toUpperCase()
        .replaceAll('–', '-')
        .replaceAll('—', '-')
        .replaceAll('_', '.');

    final cleanGroup = (group ?? '').toUpperCase().replaceAll('_', '.').trim();
    final cleanSem = (semester ?? '').toUpperCase().replaceAll('_', '.').trim();
    final cleanSub = (subGroup ?? '').toUpperCase().replaceAll('_', '.').trim();

    // Direct match: title explicitly contains the user's full group string
    if (cleanGroup.isNotEmpty && normalizedTitle.contains(cleanGroup)) {
      return true;
    }

    // Extract group code tokens from title
    final groupPatternRegex = RegExp(
      r'(?:Y\d+\.?S\d+[\.\w\d\-]+|(?:WE|WD)\.[A-Z]+\.[\d\.]+|GROUP\s*[\d\.\-]+)',
      caseSensitive: false,
    );

    final matches = groupPatternRegex
        .allMatches(normalizedTitle)
        .map((m) => m.group(0)!.toUpperCase().trim())
        .toList();

    // If the title contains NO specific group references, it is a general coursewide assignment
    if (matches.isEmpty) {
      return true;
    }

    // Check if any extracted group tag in the title matches our student's group
    for (final tag in matches) {
      // Direct substring match
      if (cleanGroup.isNotEmpty &&
          (cleanGroup.contains(tag) || tag.contains(cleanGroup))) {
        return true;
      }

      // Check subgroup match: e.g. student subgroup is "0102" or "01.02" and tag has "0102"
      if (cleanSub.isNotEmpty &&
          cleanSub.length >= 2 &&
          tag.contains(cleanSub.replaceAll('.', ''))) {
        // Also verify semester if present in tag
        if (cleanSem.isNotEmpty &&
            tag.contains('Y') &&
            !tag.contains(cleanSem.replaceAll('.', ''))) {
          continue; // Different semester/year
        }
        // Verify mode (WE vs WD)
        if (cleanGroup.contains('WE') && tag.contains('WD')) continue;
        if (cleanGroup.contains('WD') && tag.contains('WE')) continue;
        return true;
      }

      // Mode conflict check
      if (cleanGroup.contains('WE') && tag.contains('WD')) continue;
      if (cleanGroup.contains('WD') && tag.contains('WE')) continue;
    }

    // Specific group tag was present in title, but none matched the student's group
    return false;
  }
}
