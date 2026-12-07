import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';
import '../../models/courseweb_assignment.dart';
import '../../providers/courseweb_auth_provider.dart';
import '../../providers/courseweb_assignment_provider.dart';
import 'courseweb_assignment_detail_screen.dart';
import 'courseweb_connect_screen.dart';

// Design tokens
const _bgDark      = Color(0xFF080B1A);
const _cardDark    = Color(0xFF151829);
const _primary     = Color(0xFF7C5CFF);
const _blue        = Color(0xFF3B82F6);
const _teal        = Color(0xFF00D4AA);
const _danger      = Color(0xFFFF5C74);
const _warning     = Color(0xFFFFB347);

class CourseWebAssignmentsScreen extends StatefulWidget {
  const CourseWebAssignmentsScreen({super.key});

  @override
  State<CourseWebAssignmentsScreen> createState() => _CourseWebAssignmentsScreenState();
}

class _CourseWebAssignmentsScreenState extends State<CourseWebAssignmentsScreen> {
  final TextEditingController _searchCtrl = TextEditingController();
  bool _isCalendarView = false;
  late DateTime _calendarMonth;
  late DateTime _selectedCalendarDate;

  @override
  void initState() {
    super.initState();
    final now = DateTime.now();
    _calendarMonth = DateTime(now.year, now.month, 1);
    _selectedCalendarDate = DateTime(now.year, now.month, now.day);
  }

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  bool _isSameDay(DateTime a, DateTime b) {
    return a.year == b.year && a.month == b.month && a.day == b.day;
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
      body: Consumer<CourseWebAssignmentProvider>(
        builder: (context, provider, _) {
          final assignments = provider.filteredAssignments;
          final allAssignments = provider.allAssignments;

          return RefreshIndicator(
            onRefresh: () => provider.syncAssignments(),
            color: _primary,
            child: CustomScrollView(
              physics: const AlwaysScrollableScrollPhysics(parent: BouncingScrollPhysics()),
              slivers: [
                // Top App Bar
                SliverAppBar(
                  backgroundColor: isDark ? _bgDark : const Color(0xFFF8F7FF),
                  pinned: true,
                  elevation: 0,
                  scrolledUnderElevation: 0,
                  title: Text(
                    'CourseWeb Assignments',
                    style: GoogleFonts.poppins(
                      fontWeight: FontWeight.w800,
                      fontSize: 18,
                    ),
                  ),
                  actions: [
                    // View Toggle: List <-> Calendar
                    IconButton(
                      icon: Icon(
                        _isCalendarView ? Icons.view_agenda_rounded : Icons.calendar_month_rounded,
                        color: _primary,
                      ),
                      tooltip: _isCalendarView ? 'Switch to List View' : 'Switch to Calendar View',
                      onPressed: () {
                        setState(() {
                          _isCalendarView = !_isCalendarView;
                        });
                      },
                    ),

                    // Sync Indicator or Button
                    if (provider.isLoading)
                      const Padding(
                        padding: EdgeInsets.symmetric(horizontal: 16),
                        child: Center(
                          child: SizedBox(
                            width: 20,
                            height: 20,
                            child: CircularProgressIndicator(strokeWidth: 2, color: _primary),
                          ),
                        ),
                      )
                    else
                      IconButton(
                        icon: const Icon(Icons.sync_rounded),
                        tooltip: 'Sync from CourseWeb',
                        onPressed: () => provider.syncAssignments(),
                      ),
                  ],
                ),

                // Active Timetable Batch/Group Info Banner
                SliverToBoxAdapter(
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(20, 4, 20, 6),
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                      decoration: BoxDecoration(
                        color: (provider.activeGroup != null || provider.activeSemester != null)
                            ? _primary.withOpacity(0.10)
                            : (isDark ? Colors.white.withOpacity(0.04) : Colors.black.withOpacity(0.03)),
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(
                          color: (provider.activeGroup != null || provider.activeSemester != null)
                              ? _primary.withOpacity(0.25)
                              : (isDark ? Colors.white10 : Colors.black12),
                        ),
                      ),
                      child: Row(
                        children: [
                          Icon(
                            (provider.activeGroup != null || provider.activeSemester != null)
                                ? Icons.notifications_active_rounded
                                : Icons.school_rounded,
                            size: 16,
                            color: (provider.activeGroup != null || provider.activeSemester != null)
                                ? _primary
                                : (isDark ? Colors.white60 : Colors.black54),
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              (provider.activeGroup != null || provider.activeSemester != null)
                                  ? 'Active Group: ${provider.activeGroup ?? provider.activeSemester} (from Timetable notifications)'
                                  : 'Showing all groups. Turn on timetable notifications to auto-filter by batch.',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: GoogleFonts.poppins(
                                fontSize: 11,
                                fontWeight: FontWeight.w600,
                                color: (provider.activeGroup != null || provider.activeSemester != null)
                                    ? _primary
                                    : (isDark ? Colors.white60 : Colors.black54),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),

                // Campus Selector Bar (Malabe, Kandy, Northern, All)
                SliverToBoxAdapter(
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(20, 0, 20, 8),
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                      decoration: BoxDecoration(
                        color: isDark ? _cardDark : Colors.white,
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(
                          color: isDark ? Colors.white.withOpacity(0.06) : Colors.black.withOpacity(0.06),
                        ),
                      ),
                      child: Row(
                        children: [
                          const Icon(Icons.location_on_rounded, size: 16, color: _primary),
                          const SizedBox(width: 6),
                          Text(
                            'Campus:',
                            style: GoogleFonts.poppins(
                              fontSize: 11,
                              fontWeight: FontWeight.w700,
                              color: isDark ? Colors.white70 : Colors.black87,
                            ),
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: SingleChildScrollView(
                              scrollDirection: Axis.horizontal,
                              physics: const BouncingScrollPhysics(),
                              child: Row(
                                children: ['All', 'Malabe', 'Kandy', 'Northern'].map((campus) {
                                  final isSelected = provider.selectedCampus.toLowerCase() == campus.toLowerCase();
                                  return Padding(
                                    padding: const EdgeInsets.only(right: 6),
                                    child: GestureDetector(
                                      onTap: () => provider.setSelectedCampus(campus),
                                      child: AnimatedContainer(
                                        duration: const Duration(milliseconds: 200),
                                        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                                        decoration: BoxDecoration(
                                          color: isSelected
                                              ? _primary
                                              : (isDark ? Colors.white.withOpacity(0.06) : Colors.black.withOpacity(0.04)),
                                          borderRadius: BorderRadius.circular(10),
                                          border: Border.all(
                                            color: isSelected ? _primary : Colors.transparent,
                                          ),
                                        ),
                                        child: Text(
                                          campus,
                                          style: GoogleFonts.poppins(
                                            fontSize: 11,
                                            fontWeight: FontWeight.w700,
                                            color: isSelected ? Colors.white : (isDark ? Colors.white60 : Colors.black54),
                                          ),
                                        ),
                                      ),
                                    ),
                                  );
                                }).toList(),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),

                if (_isCalendarView) ...[
                  // ================= CALENDAR VIEW =================
                  SliverToBoxAdapter(
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(20, 4, 20, 16),
                      child: _CalendarWidget(
                        isDark: isDark,
                        currentMonth: _calendarMonth,
                        selectedDate: _selectedCalendarDate,
                        assignments: allAssignments,
                        onMonthChanged: (newMonth) {
                          setState(() {
                            _calendarMonth = newMonth;
                          });
                        },
                        onDateSelected: (newDate) {
                          setState(() {
                            _selectedCalendarDate = newDate;
                          });
                        },
                      ),
                    ),
                  ),

                  // Calendar Selected Day Header
                  SliverToBoxAdapter(
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 8),
                      child: Row(
                        children: [
                          Text(
                            _isSameDay(_selectedCalendarDate, DateTime.now())
                                ? 'Today\'s Deadlines'
                                : DateFormat('EEEE, d MMM yyyy').format(_selectedCalendarDate),
                            style: GoogleFonts.poppins(
                              fontSize: 15,
                              fontWeight: FontWeight.w800,
                              color: isDark ? Colors.white : const Color(0xFF1A1A2E),
                            ),
                          ),
                          const Spacer(),
                          Builder(
                            builder: (context) {
                              final count = allAssignments.where(
                                (a) => _isSameDay(a.dueAt, _selectedCalendarDate),
                              ).length;
                              return Container(
                                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                                decoration: BoxDecoration(
                                  color: count > 0 ? _primary.withOpacity(0.15) : Colors.grey.withOpacity(0.15),
                                  borderRadius: BorderRadius.circular(10),
                                ),
                                child: Text(
                                  '$count ${count == 1 ? 'deadline' : 'deadlines'}',
                                  style: GoogleFonts.poppins(
                                    fontSize: 11,
                                    fontWeight: FontWeight.w700,
                                    color: count > 0 ? _primary : (isDark ? Colors.white54 : Colors.black54),
                                  ),
                                ),
                              );
                            },
                          ),
                        ],
                      ),
                    ),
                  ),

                  // Selected Day Assignments List
                  Builder(
                    builder: (context) {
                      final dayAssignments = allAssignments
                          .where((a) => _isSameDay(a.dueAt, _selectedCalendarDate))
                          .toList()
                        ..sort((a, b) => a.dueAt.compareTo(b.dueAt));

                      if (dayAssignments.isEmpty) {
                        return SliverToBoxAdapter(
                          child: Padding(
                            padding: const EdgeInsets.fromLTRB(20, 24, 20, 80),
                            child: Container(
                              padding: const EdgeInsets.all(28),
                              decoration: BoxDecoration(
                                color: isDark ? _cardDark : Colors.white,
                                borderRadius: BorderRadius.circular(16),
                                border: Border.all(
                                  color: isDark ? Colors.white.withOpacity(0.06) : Colors.black.withOpacity(0.06),
                                ),
                              ),
                              child: Column(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Icon(
                                    Icons.event_available_rounded,
                                    size: 44,
                                    color: _teal.withOpacity(0.8),
                                  ),
                                  const SizedBox(height: 12),
                                  Text(
                                    'No assignments due on this day',
                                    style: GoogleFonts.poppins(
                                      fontSize: 14,
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                  const SizedBox(height: 4),
                                  Text(
                                    'Select another date on the calendar with a colored dot indicator to view its assignment deadlines.',
                                    textAlign: TextAlign.center,
                                    style: GoogleFonts.poppins(
                                      fontSize: 12,
                                      color: isDark ? Colors.white54 : Colors.black54,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        );
                      }

                      return SliverPadding(
                        padding: const EdgeInsets.fromLTRB(20, 4, 20, 100),
                        sliver: SliverList(
                          delegate: SliverChildBuilderDelegate(
                            (context, index) {
                              final a = dayAssignments[index];
                              return _CourseWebAssignmentCard(
                                assignment: a,
                                isDark: isDark,
                                onTap: () {
                                  Navigator.push(
                                    context,
                                    MaterialPageRoute(
                                      builder: (_) => CourseWebAssignmentDetailScreen(assignment: a),
                                    ),
                                  );
                                },
                              );
                            },
                            childCount: dayAssignments.length,
                          ),
                        ),
                      );
                    },
                  ),
                ] else ...[
                  // ================= LIST VIEW =================
                  // Weekly Navigation Bar
                  SliverToBoxAdapter(
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(20, 2, 20, 6),
                      child: Container(
                        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                        decoration: BoxDecoration(
                          color: isDark ? _cardDark : Colors.white,
                          borderRadius: BorderRadius.circular(14),
                          border: Border.all(
                            color: isDark ? Colors.white.withOpacity(0.06) : Colors.black.withOpacity(0.06),
                          ),
                        ),
                        child: Row(
                          children: [
                            GestureDetector(
                              onTap: () => provider.toggleWeekFilter(),
                              child: Container(
                                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                                decoration: BoxDecoration(
                                  color: provider.isWeekFilterEnabled
                                      ? _primary.withOpacity(0.15)
                                      : (isDark ? Colors.white.withOpacity(0.06) : Colors.black.withOpacity(0.05)),
                                  borderRadius: BorderRadius.circular(10),
                                  border: Border.all(
                                    color: provider.isWeekFilterEnabled ? _primary.withOpacity(0.3) : Colors.transparent,
                                  ),
                                ),
                                child: Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Icon(
                                      provider.isWeekFilterEnabled ? Icons.date_range_rounded : Icons.all_inclusive_rounded,
                                      size: 13,
                                      color: provider.isWeekFilterEnabled ? _primary : (isDark ? Colors.white60 : Colors.black54),
                                    ),
                                    const SizedBox(width: 4),
                                    Text(
                                      provider.isWeekFilterEnabled ? 'Weekly' : 'All Weeks',
                                      style: GoogleFonts.poppins(
                                        fontSize: 11,
                                        fontWeight: FontWeight.w700,
                                        color: provider.isWeekFilterEnabled ? _primary : (isDark ? Colors.white60 : Colors.black54),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                            if (provider.isWeekFilterEnabled) ...[
                              const SizedBox(width: 6),
                              IconButton(
                                icon: const Icon(Icons.chevron_left_rounded, size: 20),
                                padding: EdgeInsets.zero,
                                constraints: const BoxConstraints(minWidth: 26, minHeight: 26),
                                tooltip: 'Previous week',
                                onPressed: () => provider.previousWeek(),
                              ),
                              Expanded(
                                child: Center(
                                  child: Column(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      Text(
                                        provider.weekRangeLabel,
                                        style: GoogleFonts.poppins(
                                          fontSize: 12,
                                          fontWeight: FontWeight.w800,
                                          color: isDark ? Colors.white : const Color(0xFF1A1A2E),
                                        ),
                                      ),
                                      if (!provider.isCurrentWeek)
                                        GestureDetector(
                                          onTap: () => provider.resetToCurrentWeek(),
                                          child: Text(
                                            'Jump to Today',
                                            style: GoogleFonts.poppins(
                                              fontSize: 10,
                                              fontWeight: FontWeight.w700,
                                              color: _primary,
                                            ),
                                          ),
                                        )
                                      else
                                        Text(
                                          'This Week',
                                          style: GoogleFonts.poppins(
                                            fontSize: 10,
                                            fontWeight: FontWeight.w600,
                                            color: _teal,
                                          ),
                                        ),
                                    ],
                                  ),
                                ),
                              ),
                              IconButton(
                                icon: const Icon(Icons.chevron_right_rounded, size: 20),
                                padding: EdgeInsets.zero,
                                constraints: const BoxConstraints(minWidth: 26, minHeight: 26),
                                tooltip: 'Next week',
                                onPressed: () => provider.nextWeek(),
                              ),
                            ] else ...[
                              const SizedBox(width: 10),
                              Expanded(
                                child: Text(
                                  'Showing all assignments across all weeks',
                                  style: GoogleFonts.poppins(
                                    fontSize: 11,
                                    color: isDark ? Colors.white54 : Colors.black54,
                                  ),
                                ),
                              ),
                            ],
                          ],
                        ),
                      ),
                    ),
                  ),
                  // Summary Filter Chips
                  SliverToBoxAdapter(
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(20, 6, 20, 12),
                      child: SingleChildScrollView(
                        scrollDirection: Axis.horizontal,
                        physics: const BouncingScrollPhysics(),
                        child: Row(
                          children: [
                            _StatChip(
                              label: '${provider.upcomingCount} Upcoming',
                              color: _blue,
                              isSelected: provider.currentFilter == CourseWebAssignmentFilter.upcoming,
                              onTap: () => provider.setFilter(CourseWebAssignmentFilter.upcoming),
                            ),
                            const SizedBox(width: 8),
                            if (provider.dueSoonCount > 0) ...[
                              _StatChip(
                                label: '${provider.dueSoonCount} Due Soon',
                                color: _warning,
                                isSelected: provider.currentFilter == CourseWebAssignmentFilter.dueSoon,
                                onTap: () => provider.setFilter(CourseWebAssignmentFilter.dueSoon),
                              ),
                              const SizedBox(width: 8),
                            ],
                            if (provider.overdueCount > 0) ...[
                              _StatChip(
                                label: '${provider.overdueCount} Overdue',
                                color: _danger,
                                isSelected: provider.currentFilter == CourseWebAssignmentFilter.overdue,
                                onTap: () => provider.setFilter(CourseWebAssignmentFilter.overdue),
                              ),
                              const SizedBox(width: 8),
                            ],
                            _StatChip(
                              label: '${provider.submittedCount} Submitted',
                              color: _teal,
                              isSelected: provider.currentFilter == CourseWebAssignmentFilter.submitted,
                              onTap: () => provider.setFilter(CourseWebAssignmentFilter.submitted),
                            ),
                            const SizedBox(width: 8),
                            _StatChip(
                              label: 'All (${provider.totalCount})',
                              color: _primary,
                              isSelected: provider.currentFilter == CourseWebAssignmentFilter.all,
                              onTap: () => provider.setFilter(CourseWebAssignmentFilter.all),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),

                  // Search Bar
                  SliverToBoxAdapter(
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 4),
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
                            hintText: 'Search assignments or modules...',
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

                  const SliverToBoxAdapter(child: SizedBox(height: 12)),

                  // Assignments List or Empty State
                  if (assignments.isEmpty)
                    SliverFillRemaining(
                      hasScrollBody: false,
                      child: _EmptyAssignmentsView(
                        isDark: isDark,
                        isLoading: provider.isLoading,
                        onSync: () => provider.syncAssignments(),
                      ),
                    )
                  else
                    SliverPadding(
                      padding: const EdgeInsets.fromLTRB(20, 4, 20, 100),
                      sliver: SliverList(
                        delegate: SliverChildBuilderDelegate(
                          (context, index) {
                            final a = assignments[index];
                            return _CourseWebAssignmentCard(
                              assignment: a,
                              isDark: isDark,
                              onTap: () {
                                Navigator.push(
                                  context,
                                  MaterialPageRoute(
                                    builder: (_) => CourseWebAssignmentDetailScreen(assignment: a),
                                  ),
                                );
                              },
                            );
                          },
                          childCount: assignments.length,
                        ),
                      ),
                    ),
                ],
              ],
            ),
          );
        },
      ),
    );
  }
}

// ================= CALENDAR WIDGET =================
class _CalendarWidget extends StatelessWidget {
  final bool isDark;
  final DateTime currentMonth;
  final DateTime selectedDate;
  final List<CourseWebAssignment> assignments;
  final ValueChanged<DateTime> onMonthChanged;
  final ValueChanged<DateTime> onDateSelected;

  const _CalendarWidget({
    required this.isDark,
    required this.currentMonth,
    required this.selectedDate,
    required this.assignments,
    required this.onMonthChanged,
    required this.onDateSelected,
  });

  bool _isSameDay(DateTime a, DateTime b) {
    return a.year == b.year && a.month == b.month && a.day == b.day;
  }

  @override
  Widget build(BuildContext context) {
    final now = DateTime.now();
    final firstDayOfMonth = DateTime(currentMonth.year, currentMonth.month, 1);
    final daysInMonth = DateTime(currentMonth.year, currentMonth.month + 1, 0).day;
    // Weekday: 1 = Monday, 7 = Sunday. We start on Monday: offset 0..6
    final startOffset = firstDayOfMonth.weekday - 1;
    final totalCells = startOffset + daysInMonth;
    final totalRows = (totalCells / 7).ceil();

    final weekdays = ['M', 'T', 'W', 'T', 'F', 'S', 'S'];

    return Container(
      decoration: BoxDecoration(
        color: isDark ? _cardDark : Colors.white,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(
          color: isDark ? Colors.white.withOpacity(0.06) : Colors.black.withOpacity(0.06),
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(isDark ? 0.25 : 0.04),
            blurRadius: 12,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      padding: const EdgeInsets.all(16),
      child: Column(
        children: [
          // Month header & controls
          Row(
            children: [
              Text(
                DateFormat.yMMMM().format(currentMonth),
                style: GoogleFonts.poppins(
                  fontSize: 16,
                  fontWeight: FontWeight.w800,
                  color: isDark ? Colors.white : const Color(0xFF1A1A2E),
                ),
              ),
              const Spacer(),
              // Today quick jump button
              if (currentMonth.year != now.year || currentMonth.month != now.month)
                TextButton(
                  onPressed: () {
                    onMonthChanged(DateTime(now.year, now.month, 1));
                    onDateSelected(DateTime(now.year, now.month, now.day));
                  },
                  style: TextButton.styleFrom(
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                    minimumSize: Size.zero,
                    tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                  ),
                  child: Text(
                    'Today',
                    style: GoogleFonts.poppins(
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                      color: _primary,
                    ),
                  ),
                ),
              IconButton(
                icon: const Icon(Icons.chevron_left_rounded, size: 22),
                padding: EdgeInsets.zero,
                constraints: const BoxConstraints(minWidth: 32, minHeight: 32),
                onPressed: () {
                  onMonthChanged(DateTime(currentMonth.year, currentMonth.month - 1, 1));
                },
              ),
              IconButton(
                icon: const Icon(Icons.chevron_right_rounded, size: 22),
                padding: EdgeInsets.zero,
                constraints: const BoxConstraints(minWidth: 32, minHeight: 32),
                onPressed: () {
                  onMonthChanged(DateTime(currentMonth.year, currentMonth.month + 1, 1));
                },
              ),
            ],
          ),
          const SizedBox(height: 12),

          // Weekday Labels
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceAround,
            children: weekdays.map((day) {
              return Expanded(
                child: Center(
                  child: Text(
                    day,
                    style: GoogleFonts.poppins(
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                      color: isDark ? Colors.white38 : Colors.black38,
                    ),
                  ),
                ),
              );
            }).toList(),
          ),
          const SizedBox(height: 8),

          // Days Grid
          for (int row = 0; row < totalRows; row++)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 2),
              child: Row(
                children: List.generate(7, (col) {
                  final cellIndex = row * 7 + col;
                  if (cellIndex < startOffset || cellIndex >= totalCells) {
                    return const Expanded(child: SizedBox(height: 44));
                  }

                  final dayNum = cellIndex - startOffset + 1;
                  final cellDate = DateTime(currentMonth.year, currentMonth.month, dayNum);
                  final isSelected = _isSameDay(cellDate, selectedDate);
                  final isToday = _isSameDay(cellDate, now);

                  // Find assignments on this date
                  final dayAssignments = assignments.where(
                    (a) => _isSameDay(a.dueAt, cellDate),
                  ).toList();

                  final hasAssignments = dayAssignments.isNotEmpty;

                  return Expanded(
                    child: GestureDetector(
                      onTap: () => onDateSelected(cellDate),
                      behavior: HitTestBehavior.opaque,
                      child: Container(
                        height: 44,
                        decoration: BoxDecoration(
                          color: isSelected
                              ? _primary
                              : (isToday
                                  ? _primary.withOpacity(0.12)
                                  : Colors.transparent),
                          borderRadius: BorderRadius.circular(12),
                          border: isToday && !isSelected
                              ? Border.all(color: _primary.withOpacity(0.4), width: 1.5)
                              : null,
                        ),
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Text(
                              '$dayNum',
                              style: GoogleFonts.poppins(
                                fontSize: 13,
                                fontWeight: (isSelected || isToday || hasAssignments)
                                    ? FontWeight.w700
                                    : FontWeight.w500,
                                color: isSelected
                                    ? Colors.white
                                    : (isDark ? Colors.white : Colors.black87),
                              ),
                            ),
                            const SizedBox(height: 2),
                            // Status Dot Indicators
                            if (hasAssignments)
                              Row(
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: _buildDots(dayAssignments, isSelected),
                              )
                            else
                              const SizedBox(height: 5),
                          ],
                        ),
                      ),
                    ),
                  );
                }),
              ),
            ),
        ],
      ),
    );
  }

  List<Widget> _buildDots(List<CourseWebAssignment> items, bool isSelected) {
    if (isSelected) {
      // Show bright white indicator dot when selected
      return [
        Container(
          width: 5,
          height: 5,
          decoration: const BoxDecoration(
            color: Colors.white,
            shape: BoxShape.circle,
          ),
        ),
      ];
    }

    // Pick top up to 3 indicator dots
    final List<Color> dotColors = [];
    if (items.any((a) => a.isOverdue)) dotColors.add(_danger);
    if (items.any((a) => a.isDueSoon)) dotColors.add(_warning);
    if (items.any((a) => a.isSubmitted)) dotColors.add(_teal);
    if (items.any((a) => !a.isSubmitted && !a.isOverdue && !a.isDueSoon)) dotColors.add(_blue);

    final displayColors = dotColors.take(3).toList();
    if (displayColors.isEmpty) {
      displayColors.add(_blue);
    }

    return displayColors.map((color) {
      return Container(
        margin: const EdgeInsets.symmetric(horizontal: 1),
        width: 4.5,
        height: 4.5,
        decoration: BoxDecoration(
          color: color,
          shape: BoxShape.circle,
        ),
      );
    }).toList();
  }
}

// ================= ASSIGNMENT CARD =================
class _CourseWebAssignmentCard extends StatelessWidget {
  final CourseWebAssignment assignment;
  final bool isDark;
  final VoidCallback onTap;

  const _CourseWebAssignmentCard({
    required this.assignment,
    required this.isDark,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    Color accent;
    String statusBadge;
    IconData statusIcon;

    if (assignment.isSubmitted) {
      accent = _teal;
      statusBadge = 'Submitted';
      statusIcon = Icons.check_circle_rounded;
    } else if (assignment.isOverdue) {
      accent = _danger;
      statusBadge = 'Overdue';
      statusIcon = Icons.error_rounded;
    } else if (assignment.isDueSoon) {
      accent = _warning;
      statusBadge = 'Due Soon';
      statusIcon = Icons.alarm_rounded;
    } else {
      accent = _blue;
      statusBadge = 'Upcoming';
      statusIcon = Icons.schedule_rounded;
    }

    final formattedDeadline = DateFormat('EEE, d MMM • h:mm a').format(assignment.dueAt);

    return Padding(
      padding: const EdgeInsets.only(bottom: 14),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          borderRadius: BorderRadius.circular(20),
          onTap: onTap,
          child: Container(
            decoration: BoxDecoration(
              color: isDark ? _cardDark : Colors.white,
              borderRadius: BorderRadius.circular(20),
              border: Border.all(
                color: accent.withOpacity(0.20),
                width: 1,
              ),
              boxShadow: [
                BoxShadow(
                  color: accent.withOpacity(0.08),
                  blurRadius: 18,
                  offset: const Offset(0, 6),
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
                // Top accent strip
                Container(
                  height: 3,
                  decoration: BoxDecoration(
                    color: accent,
                    borderRadius: const BorderRadius.vertical(top: Radius.circular(20)),
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 14, 16, 16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      // Course tag + Status Chip (OVERFLOW-SAFE with Expanded)
                      Row(
                        children: [
                          Expanded(
                            child: Align(
                              alignment: Alignment.centerLeft,
                              child: Container(
                                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                                decoration: BoxDecoration(
                                  color: _primary.withOpacity(0.12),
                                  borderRadius: BorderRadius.circular(6),
                                  border: Border.all(color: _primary.withOpacity(0.25)),
                                ),
                                child: Text(
                                  (assignment.courseName != null && assignment.courseName!.isNotEmpty)
                                      ? assignment.courseName!
                                      : 'CourseWeb',
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: GoogleFonts.poppins(
                                    fontSize: 10,
                                    fontWeight: FontWeight.w800,
                                    color: _primary,
                                  ),
                                ),
                              ),
                            ),
                          ),
                          const SizedBox(width: 8),
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 3),
                            decoration: BoxDecoration(
                              color: accent.withOpacity(0.12),
                              borderRadius: BorderRadius.circular(16),
                              border: Border.all(color: accent.withOpacity(0.25)),
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Icon(statusIcon, size: 12, color: accent),
                                const SizedBox(width: 4),
                                Text(
                                  statusBadge,
                                  style: GoogleFonts.poppins(
                                    fontSize: 10,
                                    fontWeight: FontWeight.w700,
                                    color: accent,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 10),

                      // Title
                      Text(
                        assignment.title,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: GoogleFonts.poppins(
                          fontSize: 15,
                          fontWeight: FontWeight.w700,
                          color: isDark ? Colors.white : const Color(0xFF1A1A2E),
                          letterSpacing: -0.3,
                        ),
                      ),
                      const SizedBox(height: 12),

                      // Deadline and Time Remaining (OVERFLOW-SAFE with Expanded)
                      Row(
                        children: [
                          Icon(Icons.event_outlined, size: 14, color: isDark ? Colors.white54 : Colors.black54),
                          const SizedBox(width: 6),
                          Expanded(
                            child: Text(
                              formattedDeadline,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: GoogleFonts.poppins(
                                fontSize: 11,
                                color: isDark ? Colors.white60 : Colors.black54,
                                fontWeight: FontWeight.w500,
                              ),
                            ),
                          ),
                          const SizedBox(width: 8),
                          Text(
                            assignment.remainingTimeFormatted,
                            style: GoogleFonts.poppins(
                              fontSize: 11,
                              fontWeight: FontWeight.w700,
                              color: accent,
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _StatChip extends StatelessWidget {
  final String label;
  final Color color;
  final bool isSelected;
  final VoidCallback onTap;

  const _StatChip({
    required this.label,
    required this.color,
    required this.isSelected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 7),
        decoration: BoxDecoration(
          color: isSelected ? color : color.withOpacity(0.12),
          borderRadius: BorderRadius.circular(20),
          border: Border.all(
            color: isSelected ? color : color.withOpacity(0.25),
          ),
          boxShadow: isSelected
              ? [BoxShadow(color: color.withOpacity(0.4), blurRadius: 10, offset: const Offset(0, 3))]
              : null,
        ),
        child: Text(
          label,
          style: GoogleFonts.poppins(
            fontSize: 11,
            fontWeight: FontWeight.w700,
            color: isSelected ? Colors.white : color,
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
        title: Text('CourseWeb Assignments', style: GoogleFonts.poppins(fontWeight: FontWeight.w700)),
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
                child: const Icon(Icons.school_rounded, size: 40, color: _primary),
              ),
              const SizedBox(height: 22),
              Text(
                'Connect to CourseWeb',
                style: GoogleFonts.poppins(fontSize: 20, fontWeight: FontWeight.w800),
              ),
              const SizedBox(height: 8),
              Text(
                'Connect your SLIIT CourseWeb account to automatically import your laboratory submissions, project deadlines, and assignment statuses.',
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
                  label: Text('Log in with SLIIT Account', style: GoogleFonts.poppins(fontWeight: FontWeight.w700)),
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

class _EmptyAssignmentsView extends StatelessWidget {
  final bool isDark;
  final bool isLoading;
  final VoidCallback onSync;

  const _EmptyAssignmentsView({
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
            Icon(Icons.assignment_turned_in_rounded, size: 56, color: _teal.withOpacity(0.7)),
            const SizedBox(height: 16),
            Text(
              'No Assignments Found',
              style: GoogleFonts.poppins(fontSize: 18, fontWeight: FontWeight.w700),
            ),
            const SizedBox(height: 6),
            Text(
              'No assignment deadlines found for the selected filter. Tap sync to check the latest calendar events.',
              textAlign: TextAlign.center,
              style: GoogleFonts.poppins(fontSize: 12, color: isDark ? Colors.white54 : Colors.black54),
            ),
            const SizedBox(height: 22),
            OutlinedButton.icon(
              onPressed: isLoading ? null : onSync,
              icon: const Icon(Icons.sync_rounded),
              label: Text(isLoading ? 'Syncing...' : 'Sync Calendar Now', style: GoogleFonts.poppins(fontWeight: FontWeight.w600)),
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
