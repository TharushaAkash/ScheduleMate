import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../models/courseweb_notification.dart';
import '../../providers/courseweb_notification_provider.dart';

// Design tokens
const _bgDark      = Color(0xFF080B1A);
const _cardDark    = Color(0xFF151829);
const _primary     = Color(0xFF7C5CFF);
const _blue        = Color(0xFF3B82F6);
const _teal        = Color(0xFF00D4AA);

class CourseWebNotificationDetailScreen extends StatefulWidget {
  final CourseWebNotification notification;

  const CourseWebNotificationDetailScreen({super.key, required this.notification});

  @override
  State<CourseWebNotificationDetailScreen> createState() => _CourseWebNotificationDetailScreenState();
}

class _CourseWebNotificationDetailScreenState extends State<CourseWebNotificationDetailScreen> {
  @override
  void initState() {
    super.initState();
    // Mark as read immediately on open
    if (!widget.notification.isRead && widget.notification.id != null) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        context.read<CourseWebNotificationProvider>().markRead(widget.notification.id!);
      });
    }
  }

  Future<void> _openOriginal() async {
    final url = widget.notification.originalUrl;
    if (url != null && url.isNotEmpty) {
      final uri = Uri.tryParse(url);
      if (uri != null && await canLaunchUrl(uri)) {
        await launchUrl(uri, mode: LaunchMode.externalApplication);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final n = widget.notification;

    final formattedDate = n.notificationCreatedAt != null
        ? DateFormat('EEEE, d MMMM yyyy • h:mm a').format(n.notificationCreatedAt!)
        : 'Recent notice';

    return Scaffold(
      backgroundColor: isDark ? _bgDark : const Color(0xFFF8F7FF),
      appBar: AppBar(
        title: Text(
          'Notice Details',
          style: GoogleFonts.poppins(fontWeight: FontWeight.w700, fontSize: 18),
        ),
        actions: [
          if (n.originalUrl != null && n.originalUrl!.isNotEmpty)
            IconButton(
              icon: const Icon(Icons.open_in_browser_rounded),
              tooltip: 'Open in CourseWeb',
              onPressed: _openOriginal,
            ),
        ],
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(20, 16, 20, 36),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Category Badge
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
              decoration: BoxDecoration(
                color: _primary.withOpacity(0.15),
                borderRadius: BorderRadius.circular(8),
                border: Border.all(color: _primary.withOpacity(0.25)),
              ),
              child: Text(
                n.category.toUpperCase(),
                style: GoogleFonts.poppins(
                  fontSize: 10,
                  fontWeight: FontWeight.w800,
                  color: _primary,
                  letterSpacing: 0.8,
                ),
              ),
            ),
            const SizedBox(height: 12),

            // Subject / Title
            Text(
              n.subject,
              style: GoogleFonts.poppins(
                fontSize: 22,
                fontWeight: FontWeight.w800,
                color: isDark ? Colors.white : const Color(0xFF1A1A2E),
                letterSpacing: -0.5,
              ),
            ),
            const SizedBox(height: 16),

            // Meta Info Container
            Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: isDark ? _cardDark : Colors.white,
                borderRadius: BorderRadius.circular(16),
                border: Border.all(
                  color: isDark ? Colors.white.withOpacity(0.06) : Colors.black.withOpacity(0.06),
                ),
              ),
              child: Column(
                children: [
                  if (n.sender != null && n.sender!.isNotEmpty) ...[
                    Row(
                      children: [
                        const Icon(Icons.person_rounded, size: 16, color: _primary),
                        const SizedBox(width: 8),
                        Text(
                          'Sender: ',
                          style: GoogleFonts.poppins(fontSize: 12, color: isDark ? Colors.white54 : Colors.black54),
                        ),
                        Expanded(
                          child: Text(
                            n.sender!,
                            style: GoogleFonts.poppins(fontSize: 12, fontWeight: FontWeight.w600),
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                      ],
                    ),
                    const Divider(height: 16, color: Colors.white10),
                  ],
                  Row(
                    children: [
                      const Icon(Icons.access_time_rounded, size: 16, color: _blue),
                      const SizedBox(width: 8),
                      Text(
                        'Date: ',
                        style: GoogleFonts.poppins(fontSize: 12, color: isDark ? Colors.white54 : Colors.black54),
                      ),
                      Expanded(
                        child: Text(
                          formattedDate,
                          style: GoogleFonts.poppins(fontSize: 12, fontWeight: FontWeight.w500),
                        ),
                      ),
                    ],
                  ),
                  if (n.courseName != null && n.courseName!.isNotEmpty) ...[
                    const Divider(height: 16, color: Colors.white10),
                    Row(
                      children: [
                        const Icon(Icons.school_rounded, size: 16, color: _teal),
                        const SizedBox(width: 8),
                        Text(
                          'Course: ',
                          style: GoogleFonts.poppins(fontSize: 12, color: isDark ? Colors.white54 : Colors.black54),
                        ),
                        Expanded(
                          child: Text(
                            n.courseName!,
                            style: GoogleFonts.poppins(fontSize: 12, fontWeight: FontWeight.w600),
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                      ],
                    ),
                  ],
                ],
              ),
            ),
            const SizedBox(height: 24),

            // Content Heading
            Text(
              'Notice Content',
              style: GoogleFonts.poppins(
                fontSize: 14,
                fontWeight: FontWeight.w700,
                color: isDark ? Colors.white70 : Colors.black87,
              ),
            ),
            const SizedBox(height: 10),

            // Notice Content Card
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(18),
              decoration: BoxDecoration(
                color: isDark ? _cardDark : Colors.white,
                borderRadius: BorderRadius.circular(20),
                border: Border.all(
                  color: isDark ? Colors.white.withOpacity(0.06) : Colors.black.withOpacity(0.06),
                ),
              ),
              child: Text(
                n.fullContent ?? n.subject,
                style: GoogleFonts.poppins(
                  fontSize: 14,
                  height: 1.6,
                  color: isDark ? Colors.white.withOpacity(0.88) : const Color(0xFF2C2C3E),
                ),
              ),
            ),
            const SizedBox(height: 32),

            // Open Button if original URL is present
            if (n.originalUrl != null && n.originalUrl!.isNotEmpty)
              SizedBox(
                width: double.infinity,
                height: 52,
                child: ElevatedButton.icon(
                  onPressed: _openOriginal,
                  icon: const Icon(Icons.open_in_browser_rounded),
                  label: Text(
                    'Open on CourseWeb',
                    style: GoogleFonts.poppins(fontWeight: FontWeight.w700, fontSize: 15),
                  ),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: _primary,
                    foregroundColor: Colors.white,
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
