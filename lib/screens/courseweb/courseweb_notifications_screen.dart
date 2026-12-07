import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';

import '../../models/courseweb_notification.dart';
import '../../providers/courseweb_auth_provider.dart';
import '../../providers/courseweb_notification_provider.dart';
import 'courseweb_connect_screen.dart';
import 'courseweb_notification_detail_screen.dart';

// Design tokens
const _bgDark      = Color(0xFF080B1A);
const _cardDark    = Color(0xFF151829);
const _primary     = Color(0xFF7C5CFF);
const _blue        = Color(0xFF3B82F6);
const _teal        = Color(0xFF00D4AA);
const _danger      = Color(0xFFFF5C74);
const _warning     = Color(0xFFFFB347);

class CourseWebNotificationsScreen extends StatefulWidget {
  const CourseWebNotificationsScreen({super.key});

  @override
  State<CourseWebNotificationsScreen> createState() => _CourseWebNotificationsScreenState();
}

class _CourseWebNotificationsScreenState extends State<CourseWebNotificationsScreen> {
  final TextEditingController _searchCtrl = TextEditingController();

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        context.read<CourseWebNotificationProvider>().syncNotifications();
      }
    });
  }

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final auth = context.watch<CourseWebAuthProvider>();

    if (!auth.isLoggedIn) {
      return _NotConnectedView(isDark: isDark);
    }

    return Scaffold(
      backgroundColor: isDark ? _bgDark : const Color(0xFFF8F7FF),
      appBar: AppBar(
        title: Text(
          'CourseWeb Notices',
          style: GoogleFonts.poppins(fontWeight: FontWeight.w800, fontSize: 18),
        ),
        actions: [
          Consumer<CourseWebNotificationProvider>(
            builder: (context, provider, _) {
              if (provider.isLoading) {
                return const Padding(
                  padding: EdgeInsets.symmetric(horizontal: 16),
                  child: Center(
                    child: SizedBox(
                      width: 20,
                      height: 20,
                      child: CircularProgressIndicator(strokeWidth: 2, color: _primary),
                    ),
                  ),
                );
              }
              return Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  IconButton(
                    icon: const Icon(Icons.sync_rounded),
                    tooltip: 'Sync Notices',
                    onPressed: () => provider.syncNotifications(),
                  ),
                  PopupMenuButton<String>(
                    icon: const Icon(Icons.more_vert_rounded),
                    onSelected: (val) async {
                      if (val == 'sync') {
                        await provider.syncNotifications();
                      } else if (val == 'mark_all_read') {
                        await provider.markAllRead();
                      } else if (val == 'delete_all') {
                    final confirmed = await showDialog<bool>(
                      context: context,
                      builder: (ctx) => AlertDialog(
                        title: const Text('Clear All Notices?'),
                        content: const Text('Are you sure you want to clear all locally saved notices?'),
                        actions: [
                          TextButton(
                            onPressed: () => Navigator.pop(ctx, false),
                            child: const Text('Cancel'),
                          ),
                          TextButton(
                            onPressed: () => Navigator.pop(ctx, true),
                            child: const Text('Clear All', style: TextStyle(color: Colors.redAccent)),
                          ),
                        ],
                      ),
                    );
                    if (confirmed == true) {
                      await provider.deleteAll();
                    }
                  } else if (val == 'logout') {
                    await context.read<CourseWebAuthProvider>().logout();
                  }
                },
                itemBuilder: (context) => [
                  const PopupMenuItem(
                    value: 'sync',
                    child: Row(
                      children: [
                        Icon(Icons.sync_rounded, size: 18),
                        SizedBox(width: 8),
                        Text('Sync Notices'),
                      ],
                    ),
                  ),
                  const PopupMenuItem(
                    value: 'mark_all_read',
                    child: Row(
                      children: [
                        Icon(Icons.done_all_rounded, size: 18),
                        SizedBox(width: 8),
                        Text('Mark All as Read'),
                      ],
                    ),
                  ),
                  const PopupMenuItem(
                    value: 'delete_all',
                    child: Row(
                      children: [
                        Icon(Icons.delete_sweep_rounded, size: 18, color: Colors.redAccent),
                        SizedBox(width: 8),
                        Text('Clear All', style: TextStyle(color: Colors.redAccent)),
                      ],
                    ),
                  ),
                  const PopupMenuDivider(),
                  const PopupMenuItem(
                    value: 'logout',
                    child: Row(
                      children: [
                        Icon(Icons.logout_rounded, size: 18),
                        SizedBox(width: 8),
                        Text('Disconnect CourseWeb'),
                      ],
                    ),
                  ),
                ],
              ),
            ],
          );
        },
      ),
        ],
      ),
      body: Consumer<CourseWebNotificationProvider>(
        builder: (context, provider, _) {
          final notifications = provider.filteredNotifications;
          final categories = provider.availableCategories;

          return RefreshIndicator(
            onRefresh: () => provider.syncNotifications(),
            color: _primary,
            child: CustomScrollView(
              physics: const AlwaysScrollableScrollPhysics(parent: BouncingScrollPhysics()),
              slivers: [
                // Category Pills
                if (categories.length > 1)
                  SliverToBoxAdapter(
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(20, 8, 20, 10),
                      child: SingleChildScrollView(
                        scrollDirection: Axis.horizontal,
                        physics: const BouncingScrollPhysics(),
                        child: Row(
                          children: categories.map((cat) {
                            final isSelected = provider.selectedCategory == cat;
                            return Padding(
                              padding: const EdgeInsets.only(right: 8),
                              child: GestureDetector(
                                onTap: () => provider.setCategory(cat),
                                child: AnimatedContainer(
                                  duration: const Duration(milliseconds: 200),
                                  padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 7),
                                  decoration: BoxDecoration(
                                    color: isSelected ? _primary : _primary.withOpacity(0.12),
                                    borderRadius: BorderRadius.circular(20),
                                    border: Border.all(
                                      color: isSelected ? _primary : _primary.withOpacity(0.25),
                                    ),
                                  ),
                                  child: Text(
                                    cat,
                                    style: GoogleFonts.poppins(
                                      fontSize: 11,
                                      fontWeight: FontWeight.w700,
                                      color: isSelected ? Colors.white : _primary,
                                    ),
                                  ),
                                ),
                              ),
                            );
                          }).toList(),
                        ),
                      ),
                    ),
                  ),

                // Search Bar
                SliverToBoxAdapter(
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 6),
                    child: Container(
                      decoration: BoxDecoration(
                        color: isDark ? _cardDark : Colors.white,
                        borderRadius: BorderRadius.circular(16),
                        border: Border.all(
                          color: isDark ? Colors.white.withOpacity(0.06) : Colors.black.withOpacity(0.06),
                        ),
                      ),
                      child: TextField(
                        controller: _searchCtrl,
                        onChanged: (v) => provider.setSearchQuery(v),
                        style: GoogleFonts.poppins(fontSize: 13),
                        decoration: InputDecoration(
                          hintText: 'Search notices, exams, faculty...',
                          hintStyle: GoogleFonts.poppins(fontSize: 13, color: isDark ? Colors.white38 : Colors.black38),
                          prefixIcon: const Icon(Icons.search_rounded, size: 20),
                          suffixIcon: _searchCtrl.text.isNotEmpty
                              ? IconButton(
                                  icon: const Icon(Icons.clear_rounded, size: 18),
                                  onPressed: () {
                                    _searchCtrl.clear();
                                    provider.setSearchQuery('');
                                  },
                                )
                              : null,
                          border: InputBorder.none,
                          enabledBorder: InputBorder.none,
                          focusedBorder: InputBorder.none,
                          contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                        ),
                      ),
                    ),
                  ),
                ),

                const SliverToBoxAdapter(child: SizedBox(height: 8)),

                // Notifications List or Empty State
                if (notifications.isEmpty)
                  SliverFillRemaining(
                    hasScrollBody: false,
                    child: _EmptyNoticesView(
                      isDark: isDark,
                      isLoading: provider.isLoading,
                      onSync: () => provider.syncNotifications(),
                    ),
                  )
                else
                  SliverPadding(
                    padding: const EdgeInsets.fromLTRB(20, 6, 20, 100),
                    sliver: SliverList(
                      delegate: SliverChildBuilderDelegate(
                        (context, index) {
                          final n = notifications[index];
                          return _CourseWebNotificationCard(
                            notification: n,
                            isDark: isDark,
                            onTap: () {
                              Navigator.push(
                                context,
                                MaterialPageRoute(
                                  builder: (_) => CourseWebNotificationDetailScreen(notification: n),
                                ),
                              );
                            },
                          );
                        },
                        childCount: notifications.length,
                      ),
                    ),
                  ),
              ],
            ),
          );
        },
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => context.read<CourseWebNotificationProvider>().syncNotifications(),
        backgroundColor: _primary,
        icon: const Icon(Icons.sync_rounded, color: Colors.white),
        label: Text('Fetch New', style: GoogleFonts.poppins(fontWeight: FontWeight.w700, color: Colors.white)),
      ),
    );
  }
}

class _CourseWebNotificationCard extends StatelessWidget {
  final CourseWebNotification notification;
  final bool isDark;
  final VoidCallback onTap;

  const _CourseWebNotificationCard({
    required this.notification,
    required this.isDark,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final n = notification;

    Color badgeColor;
    if (n.category == 'Examination') {
      badgeColor = _danger;
    } else if (n.category == 'Assignment') {
      badgeColor = _warning;
    } else if (n.category == 'Faculty Notice') {
      badgeColor = _primary;
    } else {
      badgeColor = _blue;
    }

    final formattedDate = n.notificationCreatedAt != null
        ? DateFormat('d MMM • h:mm a').format(n.notificationCreatedAt!)
        : '';

    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          borderRadius: BorderRadius.circular(18),
          onTap: onTap,
          child: Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: isDark ? _cardDark : Colors.white,
              borderRadius: BorderRadius.circular(18),
              border: Border.all(
                color: !n.isRead ? badgeColor.withOpacity(0.35) : (isDark ? Colors.white.withOpacity(0.06) : Colors.black.withOpacity(0.06)),
                width: !n.isRead ? 1.5 : 1,
              ),
              boxShadow: [
                if (!n.isRead)
                  BoxShadow(
                    color: badgeColor.withOpacity(0.08),
                    blurRadius: 12,
                    offset: const Offset(0, 4),
                  ),
                BoxShadow(
                  color: Colors.black.withOpacity(isDark ? 0.25 : 0.04),
                  blurRadius: 8,
                  offset: const Offset(0, 2),
                ),
              ],
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // Top Row: Category + Unread badge + Date
                Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                      decoration: BoxDecoration(
                        color: badgeColor.withOpacity(0.12),
                        borderRadius: BorderRadius.circular(6),
                        border: Border.all(color: badgeColor.withOpacity(0.25)),
                      ),
                      child: Text(
                        n.category.toUpperCase(),
                        style: GoogleFonts.poppins(
                          fontSize: 9,
                          fontWeight: FontWeight.w800,
                          color: badgeColor,
                          letterSpacing: 0.5,
                        ),
                      ),
                    ),
                    if (!n.isRead) ...[
                      const SizedBox(width: 8),
                      Container(
                        width: 8,
                        height: 8,
                        decoration: BoxDecoration(
                          color: badgeColor,
                          shape: BoxShape.circle,
                        ),
                      ),
                    ],
                    const Spacer(),
                    if (formattedDate.isNotEmpty)
                      Text(
                        formattedDate,
                        style: GoogleFonts.poppins(
                          fontSize: 11,
                          color: isDark ? Colors.white54 : Colors.black45,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                  ],
                ),
                const SizedBox(height: 10),

                // Subject
                Text(
                  n.subject,
                  style: GoogleFonts.poppins(
                    fontSize: 14,
                    fontWeight: !n.isRead ? FontWeight.w800 : FontWeight.w600,
                    color: isDark ? Colors.white : const Color(0xFF1A1A2E),
                    letterSpacing: -0.2,
                  ),
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                ),

                // Preview Snippet
                if (n.snippet.isNotEmpty) ...[
                  const SizedBox(height: 6),
                  Text(
                    n.snippet,
                    style: GoogleFonts.poppins(
                      fontSize: 12,
                      color: isDark ? Colors.white60 : Colors.black54,
                      height: 1.4,
                    ),
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                  ),
                ],

                // Sender Info
                if (n.sender != null && n.sender!.isNotEmpty) ...[
                  const SizedBox(height: 10),
                  Row(
                    children: [
                      Icon(Icons.person_outline_rounded, size: 14, color: isDark ? Colors.white38 : Colors.black38),
                      const SizedBox(width: 4),
                      Expanded(
                        child: Text(
                          n.sender!,
                          style: GoogleFonts.poppins(
                            fontSize: 11,
                            color: isDark ? Colors.white54 : Colors.black54,
                          ),
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                    ],
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _NotConnectedView extends StatelessWidget {
  final bool isDark;
  const _NotConnectedView({required this.isDark});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: isDark ? _bgDark : const Color(0xFFF8F7FF),
      appBar: AppBar(
        title: Text('CourseWeb Notices', style: GoogleFonts.poppins(fontWeight: FontWeight.w700)),
      ),
      body: Center(
        child: Padding(
          padding: const EdgeInsets.all(32),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 80,
                height: 80,
                decoration: BoxDecoration(
                  color: _primary.withOpacity(0.12),
                  shape: BoxShape.circle,
                ),
                child: const Icon(Icons.campaign_rounded, size: 40, color: _primary),
              ),
              const SizedBox(height: 22),
              Text(
                'Connect to CourseWeb',
                style: GoogleFonts.poppins(fontSize: 20, fontWeight: FontWeight.w800),
              ),
              const SizedBox(height: 8),
              Text(
                'Log in with your SLIIT account to stay updated with university faculty notices, examination announcements, and course messages.',
                textAlign: TextAlign.center,
                style: GoogleFonts.poppins(fontSize: 13, color: isDark ? Colors.white60 : Colors.black54),
              ),
              const SizedBox(height: 28),
              SizedBox(
                width: double.infinity,
                height: 50,
                child: ElevatedButton.icon(
                  onPressed: () {
                    Navigator.push(
                      context,
                      MaterialPageRoute(builder: (_) => const CourseWebConnectScreen()),
                    );
                  },
                  icon: const Icon(Icons.login_rounded),
                  label: Text('Log in to CourseWeb', style: GoogleFonts.poppins(fontWeight: FontWeight.w700)),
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
      ),
    );
  }
}

class _EmptyNoticesView extends StatelessWidget {
  final bool isDark;
  final bool isLoading;
  final VoidCallback onSync;

  const _EmptyNoticesView({
    required this.isDark,
    required this.isLoading,
    required this.onSync,
  });

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.mark_email_read_rounded, size: 56, color: _teal.withOpacity(0.7)),
            const SizedBox(height: 16),
            Text(
              'No Notices Yet',
              style: GoogleFonts.poppins(fontSize: 18, fontWeight: FontWeight.w700),
            ),
            const SizedBox(height: 6),
            Text(
              'No university notices found. Tap fetch to check the latest CourseWeb notification centre messages.',
              textAlign: TextAlign.center,
              style: GoogleFonts.poppins(fontSize: 12, color: isDark ? Colors.white54 : Colors.black54),
            ),
            const SizedBox(height: 22),
            OutlinedButton.icon(
              onPressed: isLoading ? null : onSync,
              icon: const Icon(Icons.sync_rounded),
              label: Text(isLoading ? 'Fetching...' : 'Fetch Notices Now', style: GoogleFonts.poppins(fontWeight: FontWeight.w600)),
              style: OutlinedButton.styleFrom(
                foregroundColor: _primary,
                side: const BorderSide(color: _primary),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
