import 'package:path/path.dart';
import 'package:sqflite/sqflite.dart';

import '../models/course.dart';
import '../models/semester.dart';
import '../models/timetable_entry.dart';
import '../models/room_model.dart';
import '../models/exam_timetable_entry.dart';
import '../models/courseweb_assignment.dart';
import '../models/courseweb_notification.dart';

class DatabaseHelper {
  DatabaseHelper._internal();
  static final DatabaseHelper instance = DatabaseHelper._internal();

  Database? _db;

  Future<Database> get database async {
    _db ??= await _initDb();
    return _db!;
  }

  Future<Database> _initDb() async {
    final dbPath = await getDatabasesPath();
    final path = join(dbPath, 'gpa_timetable_app.db');
    return openDatabase(
      path,
      version: 11,
      onUpgrade: (db, oldVersion, newVersion) async {
        if (oldVersion < 3) {
          await db.execute('DROP TABLE IF EXISTS timetable_entries');
          await db.execute('DROP TABLE IF EXISTS courses');
          await db.execute('DROP TABLE IF EXISTS semesters');
          await _createTables(db);
        }
        if (oldVersion < 5) {
          await _createRoomsTable(db);
        }
        if (oldVersion < 6 || oldVersion < 7 || oldVersion < 8) {
          await _createExamTimetableTable(db);
        }
        if (oldVersion < 9) {
          try {
            await db.execute(
                'ALTER TABLE exam_timetable_entries ADD COLUMN examType TEXT NOT NULL DEFAULT "Final Exam"');
          } catch (_) {}
        }
        if (oldVersion < 10) {
          try {
            await db.execute(
                'ALTER TABLE exam_timetable_entries ADD COLUMN date TEXT NOT NULL DEFAULT ""');
            await db.execute(
                'ALTER TABLE exam_timetable_entries ADD COLUMN time TEXT NOT NULL DEFAULT ""');
          } catch (_) {}
        }
        if (oldVersion < 11) {
          await _createCourseWebAssignmentsTable(db);
          await _createCourseWebNotificationsTable(db);
        }
      },
      onCreate: (db, version) async {
        await _createTables(db);
        await _createRoomsTable(db);
        await _createExamTimetableTable(db);
        await _createCourseWebAssignmentsTable(db);
        await _createCourseWebNotificationsTable(db);
      },
    );
  }

  Future<void> _createCourseWebAssignmentsTable(Database db) async {
    await db.execute('''
      CREATE TABLE IF NOT EXISTS courseweb_assignments (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        moodle_event_id TEXT NOT NULL UNIQUE,
        moodle_assignment_id TEXT NOT NULL,
        title TEXT NOT NULL,
        course_name TEXT,
        course_id TEXT,
        assignment_url TEXT NOT NULL,
        calendar_timestamp INTEGER,
        opened_at TEXT,
        due_at TEXT NOT NULL,
        submission_status TEXT,
        grading_status TEXT,
        is_read INTEGER NOT NULL DEFAULT 0,
        last_synced_at TEXT NOT NULL,
        created_at TEXT NOT NULL,
        updated_at TEXT NOT NULL
      )
    ''');
    await db.execute('''
      CREATE INDEX IF NOT EXISTS idx_cw_assignments_due_at ON courseweb_assignments(due_at)
    ''');
    await db.execute('''
      CREATE INDEX IF NOT EXISTS idx_cw_assignments_assign_id ON courseweb_assignments(moodle_assignment_id)
    ''');
  }

  Future<void> _createCourseWebNotificationsTable(Database db) async {
    await db.execute('''
      CREATE TABLE IF NOT EXISTS courseweb_notifications (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        moodle_notification_id TEXT NOT NULL UNIQUE,
        subject TEXT NOT NULL,
        full_content TEXT,
        sender TEXT,
        course_name TEXT,
        original_url TEXT,
        notification_created_at TEXT,
        is_read INTEGER NOT NULL DEFAULT 0,
        last_synced_at TEXT NOT NULL,
        created_at TEXT NOT NULL
      )
    ''');
    await db.execute('''
      CREATE INDEX IF NOT EXISTS idx_cw_notifications_created_at ON courseweb_notifications(notification_created_at)
    ''');
  }

  Future<void> _createExamTimetableTable(Database db) async {
    await db.execute('''
      CREATE TABLE IF NOT EXISTS exam_timetable_entries (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        subjectCode TEXT NOT NULL,
        subjectName TEXT NOT NULL,
        location TEXT NOT NULL,
        dateAndTime TEXT NOT NULL,
        date TEXT NOT NULL DEFAULT "",
        time TEXT NOT NULL DEFAULT "",
        seatNo TEXT NOT NULL,
        sessionNo TEXT NOT NULL,
        examType TEXT NOT NULL DEFAULT 'Final Exam'
      )
    ''');
  }

  Future<void> _createRoomsTable(Database db) async {
    await db.execute('''
      CREATE TABLE IF NOT EXISTS rooms (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        folderId TEXT UNIQUE NOT NULL,
        roomName TEXT NOT NULL,
        isCreator INTEGER NOT NULL DEFAULT 0
      )
    ''');
  }

  Future<void> _createTables(Database db) async {
    await db.execute('''
      CREATE TABLE semesters (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        year INTEGER NOT NULL,
        semesterNumber INTEGER NOT NULL
      )
    ''');
    await db.execute('''
      CREATE TABLE courses (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        semesterId INTEGER NOT NULL,
        moduleCode TEXT NOT NULL,
        moduleName TEXT NOT NULL,
        creditHours REAL NOT NULL,
        grade TEXT NOT NULL,
        FOREIGN KEY (semesterId) REFERENCES semesters (id) ON DELETE CASCADE
      )
    ''');
    await db.execute('''
      CREATE TABLE timetable_entries (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        semester TEXT NOT NULL,
        groupName TEXT NOT NULL,
        subGroup TEXT NOT NULL,
        day TEXT NOT NULL,
        startTime TEXT NOT NULL,
        endTime TEXT NOT NULL,
        moduleCode TEXT NOT NULL,
        moduleName TEXT NOT NULL,
        venue TEXT NOT NULL,
        lecturer TEXT NOT NULL
      )
    ''');
  }

  // ---------- CourseWeb Assignments ----------

  Future<int> upsertCourseWebAssignment(CourseWebAssignment a) async {
    final db = await database;
    return await db.transaction((txn) async {
      // 1. Check if record with the same event ID exists
      final byEvent = await txn.query(
        'courseweb_assignments',
        where: 'moodle_event_id = ?',
        whereArgs: [a.moodleEventId],
      );

      final nowIso = DateTime.now().toIso8601String();

      if (byEvent.isNotEmpty) {
        final existingId = byEvent.first['id'] as int;
        final map = a.toMap();
        map.remove('id');
        map.remove('created_at');
        map['updated_at'] = nowIso;
        await txn.update(
          'courseweb_assignments',
          map,
          where: 'id = ?',
          whereArgs: [existingId],
        );
        return existingId;
      }

      // 2. Check if an assignment with same moodle_assignment_id exists (e.g. event ID changed or re-scheduled)
      final byAssignment = await txn.query(
        'courseweb_assignments',
        where: 'moodle_assignment_id = ?',
        whereArgs: [a.moodleAssignmentId],
      );

      if (byAssignment.isNotEmpty) {
        final existingId = byAssignment.first['id'] as int;
        final map = a.toMap();
        map.remove('id');
        map.remove('created_at');
        map['updated_at'] = nowIso;
        await txn.update(
          'courseweb_assignments',
          map,
          where: 'id = ?',
          whereArgs: [existingId],
        );
        return existingId;
      }

      // 3. New assignment
      return await txn.insert(
        'courseweb_assignments',
        a.toMap()..remove('id'),
        conflictAlgorithm: ConflictAlgorithm.replace,
      );
    });
  }

  Future<List<CourseWebAssignment>> getCourseWebAssignments() async {
    final db = await database;
    final rows = await db.query(
      'courseweb_assignments',
      orderBy: 'due_at ASC',
    );
    return rows.map((r) => CourseWebAssignment.fromMap(r)).toList();
  }

  Future<CourseWebAssignment?> getCourseWebAssignmentById(int id) async {
    final db = await database;
    final rows = await db.query(
      'courseweb_assignments',
      where: 'id = ?',
      whereArgs: [id],
    );
    if (rows.isEmpty) return null;
    return CourseWebAssignment.fromMap(rows.first);
  }

  Future<CourseWebAssignment?> getCourseWebAssignmentByEventId(String eventId) async {
    final db = await database;
    final rows = await db.query(
      'courseweb_assignments',
      where: 'moodle_event_id = ?',
      whereArgs: [eventId],
    );
    if (rows.isEmpty) return null;
    return CourseWebAssignment.fromMap(rows.first);
  }

  Future<void> markCourseWebAssignmentRead(int id) async {
    final db = await database;
    await db.update(
      'courseweb_assignments',
      {'is_read': 1, 'updated_at': DateTime.now().toIso8601String()},
      where: 'id = ?',
      whereArgs: [id],
    );
  }

  Future<void> deleteCourseWebAssignment(int id) async {
    final db = await database;
    await db.delete('courseweb_assignments', where: 'id = ?', whereArgs: [id]);
  }

  Future<void> clearCourseWebAssignments() async {
    final db = await database;
    await db.delete('courseweb_assignments');
  }

  Future<void> deleteCorruptedCourseWebAssignments() async {
    final db = await database;
    await db.delete(
      'courseweb_assignments',
      where: "LOWER(TRIM(title)) = 'blocks' OR LOWER(TRIM(title)) = 'assignment' OR title = ''",
    );
  }

  // ---------- CourseWeb Notifications ----------

  Future<int> insertCourseWebNotificationIfNew(CourseWebNotification n) async {
    final db = await database;
    try {
      final existing = await db.query(
        'courseweb_notifications',
        where: 'moodle_notification_id = ?',
        whereArgs: [n.moodleNotificationId],
      );
      if (existing.isNotEmpty) return 0;

      return await db.insert(
        'courseweb_notifications',
        n.toMap()..remove('id'),
        conflictAlgorithm: ConflictAlgorithm.ignore,
      );
    } catch (_) {
      return 0;
    }
  }

  Future<List<CourseWebNotification>> getCourseWebNotifications() async {
    final db = await database;
    final rows = await db.query(
      'courseweb_notifications',
      orderBy: 'notification_created_at DESC, id DESC',
    );
    return rows.map((r) => CourseWebNotification.fromMap(r)).toList();
  }

  Future<CourseWebNotification?> getCourseWebNotificationById(int id) async {
    final db = await database;
    final rows = await db.query(
      'courseweb_notifications',
      where: 'id = ?',
      whereArgs: [id],
    );
    if (rows.isEmpty) return null;
    return CourseWebNotification.fromMap(rows.first);
  }

  Future<void> markCourseWebNotificationRead(int id) async {
    final db = await database;
    await db.update(
      'courseweb_notifications',
      {'is_read': 1},
      where: 'id = ?',
      whereArgs: [id],
    );
  }

  Future<void> markAllCourseWebNotificationsRead() async {
    final db = await database;
    await db.update('courseweb_notifications', {'is_read': 1});
  }

  Future<void> deleteCourseWebNotification(int id) async {
    final db = await database;
    await db.delete('courseweb_notifications', where: 'id = ?', whereArgs: [id]);
  }

  Future<void> clearCourseWebNotifications() async {
    final db = await database;
    await db.delete('courseweb_notifications');
  }

  // ---------- Semesters ----------

  Future<int> insertSemester(Semester s) async {
    final db = await database;
    return db.insert('semesters', s.toMap()..remove('id'));
  }

  Future<List<Semester>> getSemesters() async {
    final db = await database;
    final rows = await db.query('semesters', orderBy: 'year, semesterNumber');
    final semesters = rows.map((r) => Semester.fromMap(r)).toList();
    for (final s in semesters) {
      s.courses = await getCoursesForSemester(s.id!);
    }
    return semesters;
  }

  Future<void> deleteSemester(int id) async {
    final db = await database;
    await db.delete('courses', where: 'semesterId = ?', whereArgs: [id]);
    await db.delete('semesters', where: 'id = ?', whereArgs: [id]);
  }

  // ---------- Courses ----------

  Future<int> insertCourse(Course c) async {
    final db = await database;
    return db.insert('courses', c.toMap()..remove('id'));
  }

  Future<List<Course>> getCoursesForSemester(int semesterId) async {
    final db = await database;
    final rows = await db.query('courses', where: 'semesterId = ?', whereArgs: [semesterId]);
    return rows.map((r) => Course.fromMap(r)).toList();
  }

  Future<void> deleteCourse(int id) async {
    final db = await database;
    await db.delete('courses', where: 'id = ?', whereArgs: [id]);
  }

  Future<void> updateCourse(Course c) async {
    final db = await database;
    await db.update('courses', c.toMap(), where: 'id = ?', whereArgs: [c.id]);
  }

  // ---------- Timetable ----------

  Future<void> replaceTimetableEntries(List<TimetableEntry> entries) async {
    final db = await database;
    final batch = db.batch();
    final keys = entries.map((e) => '${e.semester}|${e.group}').toSet();
    for (final key in keys) {
      final parts = key.split('|');
      batch.delete('timetable_entries',
          where: 'semester = ? AND groupName = ?',
          whereArgs: [parts[0], parts[1]]);
    }
    for (final e in entries) {
      batch.insert('timetable_entries', e.toMap()..remove('id'));
    }
    await batch.commit(noResult: true);
  }

  Future<List<TimetableEntry>> getTimetable(
      String semester, String groupName, String subGroup) async {
    final db = await database;
    final rows = await db.query(
      'timetable_entries',
      where:
          'semester = ? AND groupName = ? AND (subGroup = ? OR subGroup = ? OR subGroup LIKE ? OR subGroup LIKE ?)',
      whereArgs: [
        semester,
        groupName,
        subGroup,
        groupName,
        '%$subGroup%',
        '%$groupName%'
      ],
    );
    return rows.map((r) => TimetableEntry.fromMap(r)).toList();
  }

  Future<List<Map<String, String>>> getSavedTimetableProfiles() async {
    final db = await database;
    final rows = await db.rawQuery(
        'SELECT DISTINCT semester, groupName, subGroup FROM timetable_entries');

    final map = <String, Map<String, String>>{};
    for (final r in rows) {
      final s = r['semester'] as String;
      final g = r['groupName'] as String;
      final sg = r['subGroup'] as String;
      final key = '$s|$g';

      if (!map.containsKey(key)) {
        map[key] = {'semester': s, 'groupName': g, 'subGroup': sg};
      } else {
        if (sg != g && sg.isNotEmpty && !sg.contains(',')) {
          map[key]!['subGroup'] = sg;
        }
      }
    }
    return map.values.toList();
  }

  Future<void> deleteTimetableProfile(String semester, String groupName) async {
    final db = await database;
    await db.delete(
      'timetable_entries',
      where: 'semester = ? AND groupName = ?',
      whereArgs: [semester, groupName],
    );
  }

  Future<void> updateTimetableEntry(TimetableEntry entry) async {
    final db = await database;
    await db.update(
      'timetable_entries',
      entry.toMap(),
      where: 'id = ?',
      whereArgs: [entry.id],
    );
  }

  // ---------- Rooms ----------

  Future<int> insertRoom(RoomModel room) async {
    final db = await database;
    return await db.insert(
      'rooms',
      room.toMap(),
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }

  Future<List<RoomModel>> getRooms() async {
    final db = await database;
    final rows = await db.query('rooms', orderBy: 'id DESC');
    return rows.map((r) => RoomModel.fromMap(r)).toList();
  }

  Future<void> deleteRoom(String folderId) async {
    final db = await database;
    await db.delete('rooms', where: 'folderId = ?', whereArgs: [folderId]);
  }

  Future<void> clearRooms() async {
    final db = await database;
    await db.delete('rooms');
  }

  // ---------- Exam Timetable ----------

  Future<int> insertExamEntry(ExamTimetableEntry entry) async {
    final db = await database;
    return await db.insert(
        'exam_timetable_entries', entry.toMap()..remove('id'));
  }

  Future<List<ExamTimetableEntry>> getExamEntries() async {
    final db = await database;
    final rows = await db.query('exam_timetable_entries', orderBy: 'id ASC');
    return rows.map((r) => ExamTimetableEntry.fromMap(r)).toList();
  }

  Future<void> updateExamEntry(ExamTimetableEntry entry) async {
    final db = await database;
    await db.update(
      'exam_timetable_entries',
      entry.toMap(),
      where: 'id = ?',
      whereArgs: [entry.id],
    );
  }

  Future<void> deleteExamEntry(int id) async {
    final db = await database;
    await db.delete('exam_timetable_entries', where: 'id = ?', whereArgs: [id]);
  }
}
