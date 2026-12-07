import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../models/courseweb_assignment.dart';
import '../../providers/courseweb_assignment_provider.dart';

// Design tokens
const _bgDark      = Color(0xFF080B1A);
const _cardDark    = Color(0xFF151829);
const _primary     = Color(0xFF7C5CFF);
const _blue        = Color(0xFF3B82F6);
const _teal        = Color(0xFF00D4AA);
const _danger      = Color(0xFFFF5C74);
const _warning     = Color(0xFFFFB347);

class CourseWebAssignmentDetailScreen extends StatefulWidget {
  final CourseWebAssignment assignment;

  const CourseWebAssignmentDetailScreen({super.key, required this.assignment});

  @override
  State<CourseWebAssignmentDetailScreen> createState() => _CourseWebAssignmentDetailScreenState();
}

class _CourseWebAssignmentDetailScreenState extends State<CourseWebAssignmentDetailScreen> {
  late CourseWebAssignment _currentAssignment;
  bool _isRefreshing = false;

  @override
  void initState() {
    super.initState();
    _currentAssignment = widget.assignment;
  }

  Future<void> _refreshStatus() async {
    setState(() => _isRefreshing = true);
    final provider = context.read<CourseWebAssignmentProvider>();
    await provider.refreshSingleAssignment(_currentAssignment);

    // Look up refreshed assignment
    final updated = provider.allAssignments.firstWhere(
      (a) => a.moodleEventId == _currentAssignment.moodleEventId,
      orElse: () => _currentAssignment,
    );

    if (mounted) {
      setState(() {
        _currentAssignment = updated;
        _isRefreshing = false;
      });
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Assignment status refreshed from CourseWeb.'),
          behavior: SnackBarBehavior.floating,
        ),
      );
    }
  }

  Future<void> _openCourseWeb() async {
    final uri = Uri.tryParse(_currentAssignment.assignmentUrl);
    if (uri != null && await canLaunchUrl(uri)) {
      await launchUrl(uri, mode: LaunchMode.externalApplication);
    }
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final a = _currentAssignment;

    Color statusColor;
    String statusTitle;
    IconData statusIcon;

    if (a.isSubmitted) {
      statusColor = _teal;
      statusTitle = 'Submitted';
      statusIcon = Icons.check_circle_rounded;
    } else if (a.isOverdue) {
      statusColor = _danger;
      statusTitle = 'Overdue';
      statusIcon = Icons.error_rounded;
    } else if (a.isDueSoon) {
      statusColor = _warning;
      statusTitle = 'Due Soon';
      statusIcon = Icons.alarm_rounded;
    } else {
      statusColor = _blue;
      statusTitle = 'Upcoming';
      statusIcon = Icons.calendar_today_rounded;
    }

    final formattedDeadline = DateFormat('EEEE, d MMMM yyyy, h:mm a').format(a.dueAt);

    return Scaffold(
      backgroundColor: isDark ? _bgDark : const Color(0xFFF8F7FF),
      appBar: AppBar(
        title: Text(
          'Assignment Details',
          style: GoogleFonts.poppins(fontWeight: FontWeight.w700, fontSize: 18),
        ),
        actions: [
          IconButton(
            icon: _isRefreshing
                ? const SizedBox(
                    width: 18,
                    height: 18,
                    child: CircularProgressIndicator(strokeWidth: 2, color: _primary),
                  )
                : const Icon(Icons.refresh_rounded),
            tooltip: 'Refresh Status',
            onPressed: _isRefreshing ? null : _refreshStatus,
          ),
          IconButton(
            icon: const Icon(Icons.open_in_browser_rounded),
            tooltip: 'Open in CourseWeb',
            onPressed: _openCourseWeb,
          ),
        ],
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(20, 16, 20, 36),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Status Header Banner
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
              decoration: BoxDecoration(
                color: statusColor.withOpacity(0.12),
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: statusColor.withOpacity(0.25)),
              ),
              child: Row(
                children: [
                  Icon(statusIcon, color: statusColor, size: 22),
                  const SizedBox(width: 10),
                  Text(
                    statusTitle,
                    style: GoogleFonts.poppins(
                      fontWeight: FontWeight.w700,
                      color: statusColor,
                      fontSize: 14,
                    ),
                  ),
                  const Spacer(),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                    decoration: BoxDecoration(
                      color: statusColor.withOpacity(0.18),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Text(
                      a.remainingTimeFormatted,
                      style: GoogleFonts.poppins(
                        fontWeight: FontWeight.w700,
                        color: statusColor,
                        fontSize: 12,
                      ),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 20),

            // Course Name
            if (a.courseName != null && a.courseName!.isNotEmpty) ...[
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                decoration: BoxDecoration(
                  color: _primary.withOpacity(0.15),
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(color: _primary.withOpacity(0.25)),
                ),
                child: Text(
                  a.courseName!,
                  style: GoogleFonts.poppins(
                    fontSize: 11,
                    fontWeight: FontWeight.w800,
                    color: _primary,
                  ),
                ),
              ),
              const SizedBox(height: 10),
            ],

            // Assignment Title
            Text(
              a.title,
              style: GoogleFonts.poppins(
                fontSize: 22,
                fontWeight: FontWeight.w800,
                color: isDark ? Colors.white : const Color(0xFF1A1A2E),
                letterSpacing: -0.5,
              ),
            ),
            const SizedBox(height: 24),

            // Submission Details Card
            _SectionCard(
              isDark: isDark,
              title: 'CourseWeb Status',
              icon: Icons.verified_rounded,
              iconColor: _teal,
              children: [
                _DetailRow(
                  label: 'Submission Status',
                  value: a.submissionStatus ?? 'No submissions have been made yet',
                  isHighlighted: a.isSubmitted,
                  highlightColor: _teal,
                ),
                const Divider(height: 20, color: Colors.white10),
                _DetailRow(
                  label: 'Grading Status',
                  value: a.gradingStatus ?? 'Not graded',
                  isHighlighted: a.isGraded,
                  highlightColor: _blue,
                ),
                const Divider(height: 20, color: Colors.white10),
                _DetailRow(
                  label: 'Authoritative Source',
                  value: 'CourseWeb SLIIT Moodle',
                  isHighlighted: false,
                ),
              ],
            ),
            const SizedBox(height: 18),

            // Deadline Details Card
            _SectionCard(
              isDark: isDark,
              title: 'Deadline Information',
              icon: Icons.event_rounded,
              iconColor: _warning,
              children: [
                _DetailRow(
                  label: 'Exact Due Date',
                  value: formattedDeadline,
                  isHighlighted: true,
                  highlightColor: a.isOverdue ? _danger : (a.isDueSoon ? _warning : _primary),
                ),
                const Divider(height: 20, color: Colors.white10),
                _DetailRow(
                  label: 'Time Remaining',
                  value: a.remainingTimeFormatted,
                  isHighlighted: false,
                ),
                const Divider(height: 20, color: Colors.white10),
                _DetailRow(
                  label: 'Timezone',
                  value: 'Asia/Colombo (Sri Lanka Standard Time)',
                  isHighlighted: false,
                ),
              ],
            ),
            const SizedBox(height: 18),

            // Metadata Card
            _SectionCard(
              isDark: isDark,
              title: 'Moodle Identifier',
              icon: Icons.tag_rounded,
              iconColor: _primary,
              children: [
                _DetailRow(
                  label: 'Assignment ID',
                  value: a.moodleAssignmentId,
                ),
                const Divider(height: 20, color: Colors.white10),
                _DetailRow(
                  label: 'Calendar Event ID',
                  value: a.moodleEventId,
                ),
                const Divider(height: 20, color: Colors.white10),
                _DetailRow(
                  label: 'Last Synced',
                  value: DateFormat('d MMM yyyy, h:mm a').format(a.lastSyncedAt),
                ),
              ],
            ),
            const SizedBox(height: 32),

            // Action Buttons
            SizedBox(
              width: double.infinity,
              height: 52,
              child: ElevatedButton.icon(
                onPressed: _openCourseWeb,
                icon: const Icon(Icons.open_in_browser_rounded),
                label: Text(
                  'Open on CourseWeb',
                  style: GoogleFonts.poppins(fontWeight: FontWeight.w700, fontSize: 15),
                ),
                style: ElevatedButton.styleFrom(
                  backgroundColor: _primary,
                  foregroundColor: Colors.white,
                  elevation: 0,
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _SectionCard extends StatelessWidget {
  final bool isDark;
  final String title;
  final IconData icon;
  final Color iconColor;
  final List<Widget> children;

  const _SectionCard({
    required this.isDark,
    required this.title,
    required this.icon,
    required this.iconColor,
    required this.children,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: isDark ? _cardDark : Colors.white,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: isDark ? Colors.white.withOpacity(0.06) : Colors.black.withOpacity(0.06)),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(isDark ? 0.25 : 0.04),
            blurRadius: 16,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(icon, size: 18, color: iconColor),
              const SizedBox(width: 8),
              Text(
                title,
                style: GoogleFonts.poppins(
                  fontSize: 13,
                  fontWeight: FontWeight.w700,
                  color: isDark ? Colors.white70 : Colors.black87,
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          ...children,
        ],
      ),
    );
  }
}

class _DetailRow extends StatelessWidget {
  final String label;
  final String value;
  final bool isHighlighted;
  final Color? highlightColor;

  const _DetailRow({
    required this.label,
    required this.value,
    this.isHighlighted = false,
    this.highlightColor,
  });

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Expanded(
          flex: 4,
          child: Text(
            label,
            style: GoogleFonts.poppins(
              fontSize: 12,
              color: isDark ? Colors.white54 : Colors.black54,
              fontWeight: FontWeight.w500,
            ),
          ),
        ),
        const SizedBox(width: 10),
        Expanded(
          flex: 6,
          child: Text(
            value,
            textAlign: TextAlign.right,
            style: GoogleFonts.poppins(
              fontSize: 13,
              fontWeight: isHighlighted ? FontWeight.w700 : FontWeight.w600,
              color: isHighlighted
                  ? (highlightColor ?? _primary)
                  : (isDark ? Colors.white : Colors.black87),
            ),
          ),
        ),
      ],
    );
  }
}
