import 'package:sqflite/sqflite.dart';
import 'package:path/path.dart';

class DatabaseHelper {
  static final DatabaseHelper instance = DatabaseHelper._();
  static Database? _db;

  DatabaseHelper._();

  Future<Database> get database async {
    _db ??= await _initDb();
    return _db!;
  }

  Future<Database> _initDb() async {
    final path = join(await getDatabasesPath(), 'yangfan.db');
    return openDatabase(path, version: 17, onCreate: _onCreate, onUpgrade: _onUpgrade);
  }

  Future<void> _onUpgrade(Database db, int oldVersion, int newVersion) async {
    if (oldVersion < 2) {
      await db.execute('''
        CREATE TABLE IF NOT EXISTS focus_records (
          id INTEGER PRIMARY KEY AUTOINCREMENT,
          date TEXT NOT NULL,
          focus_score INTEGER NOT NULL,
          task_completion TEXT NOT NULL,
          distraction_count INTEGER,
          notes TEXT DEFAULT '',
          created_at TEXT NOT NULL
        )
      ''');
      await db.execute('''
        CREATE TABLE IF NOT EXISTS mania_records (
          id INTEGER PRIMARY KEY AUTOINCREMENT,
          date TEXT NOT NULL,
          energy_score INTEGER NOT NULL,
          euphoria_score INTEGER NOT NULL,
          sleep_reduction TEXT NOT NULL,
          racing_thoughts TEXT DEFAULT '',
          impulsive_behavior TEXT DEFAULT '',
          created_at TEXT NOT NULL
        )
      ''');
    }
    if (oldVersion < 3) {
      // Optional time on a completed record's next-follow-up date.
      await db.execute("ALTER TABLE appointments ADD COLUMN next_appointment_time TEXT");
      // Upcoming (未就诊) follow-up appointments.
      await db.execute('''
        CREATE TABLE IF NOT EXISTS upcoming_appointments (
          id INTEGER PRIMARY KEY AUTOINCREMENT,
          date TEXT NOT NULL,
          time TEXT,
          hospital TEXT DEFAULT '',
          doctor TEXT DEFAULT '',
          notes TEXT DEFAULT '',
          created_at TEXT NOT NULL
        )
      ''');
    }
    if (oldVersion < 4) {
      // Per-schedule reminder offset (minutes before the scheduled time).
      await db.execute("ALTER TABLE medication_schedules ADD COLUMN reminder_offset_minutes INTEGER DEFAULT 0");
      // Selected follow-up reminder options (JSON list) on a completed record.
      await db.execute("ALTER TABLE appointments ADD COLUMN reminder_options TEXT");
    }
    if (oldVersion < 5) {
      // Make 未就诊 items self-contained: department + selected reminder options.
      await db.execute("ALTER TABLE upcoming_appointments ADD COLUMN department TEXT DEFAULT ''");
      await db.execute("ALTER TABLE upcoming_appointments ADD COLUMN reminder_options TEXT");
    }
    if (oldVersion < 6) {
      // 未就诊 item marked as 未就诊 (missed) — stays in the list, greyed out.
      await db.execute("ALTER TABLE upcoming_appointments ADD COLUMN missed INTEGER DEFAULT 0");
    }
    if (oldVersion < 7) {
      // Per-schedule notification id so specific alarms can be cancelled.
      await db.execute("ALTER TABLE medication_schedules ADD COLUMN notification_id INTEGER");
    }
    if (oldVersion < 8) {
      // Custom (精确到分) follow-up reminder time + the notification ids it scheduled.
      await db.execute("ALTER TABLE upcoming_appointments ADD COLUMN custom_reminder_time TEXT");
      await db.execute("ALTER TABLE upcoming_appointments ADD COLUMN reminder_notification_ids TEXT");
      await db.execute("ALTER TABLE appointments ADD COLUMN custom_reminder_time TEXT");
      await db.execute("ALTER TABLE appointments ADD COLUMN reminder_notification_ids TEXT");
    }
    if (oldVersion < 9) {
      // 想问医生的 / 复诊备忘录 — free-text questions/notes for the next visit.
      await db.execute("ALTER TABLE appointments ADD COLUMN doctor_questions TEXT DEFAULT ''");
    }
    if (oldVersion < 10) {
      // 想问医生的 / 复诊备忘录 on 未就诊 (upcoming) appointments — the questions to
      // raise at the upcoming visit; surfaced in the AI summary.
      await db.execute("ALTER TABLE upcoming_appointments ADD COLUMN doctor_questions TEXT DEFAULT ''");
    }
    if (oldVersion < 11) {
      // Verification moved out of onboarding into the 我的 tab. Professional cert
      // (身份证 + 资质) and creator real-name (身份证) uploads, each with a status.
      await db.execute("ALTER TABLE user_profile ADD COLUMN id_card_front TEXT");
      await db.execute("ALTER TABLE user_profile ADD COLUMN id_card_back TEXT");
      await db.execute("ALTER TABLE user_profile ADD COLUMN license_path TEXT");
      await db.execute("ALTER TABLE user_profile ADD COLUMN prof_verify_status TEXT DEFAULT 'none'");
      await db.execute("ALTER TABLE user_profile ADD COLUMN realname_front TEXT");
      await db.execute("ALTER TABLE user_profile ADD COLUMN realname_back TEXT");
      await db.execute("ALTER TABLE user_profile ADD COLUMN realname_status TEXT DEFAULT 'none'");
    }
    if (oldVersion < 12) {
      // "距上次复诊以来的状态总结" — only the latest is kept (replaced on regenerate).
      await db.execute('''
        CREATE TABLE IF NOT EXISTS since_visit_summaries (
          id INTEGER PRIMARY KEY AUTOINCREMENT,
          start_date TEXT NOT NULL,
          summary_text TEXT NOT NULL,
          generated_at TEXT NOT NULL
        )
      ''');
    }
    if (oldVersion < 13) {
      // "设置下次复诊" is a one-shot per 就诊记录; the flag disables the button after use.
      await db.execute("ALTER TABLE appointments ADD COLUMN next_appointment_set INTEGER DEFAULT 0");
    }
    if (oldVersion < 14) {
      // Snapshot the medication name/dosage/unit/time onto each record so past
      // 服药记录 keep their original values when the medication is later edited.
      await db.execute("ALTER TABLE medication_records ADD COLUMN recorded_medication_name TEXT");
      await db.execute("ALTER TABLE medication_records ADD COLUMN recorded_dosage TEXT");
      await db.execute("ALTER TABLE medication_records ADD COLUMN recorded_unit TEXT");
      await db.execute("ALTER TABLE medication_records ADD COLUMN recorded_scheduled_time TEXT");
    }
    if (oldVersion < 15) {
      // Snapshot date + status too, and a tombstone flag for permanent deletion.
      await db.execute("ALTER TABLE medication_records ADD COLUMN recorded_date TEXT");
      await db.execute("ALTER TABLE medication_records ADD COLUMN recorded_status TEXT");
      await db.execute("ALTER TABLE medication_records ADD COLUMN permanently_deleted INTEGER DEFAULT 0");
    }
    // NOTE: v16 deliberately has NO migration. An earlier version backfilled
    // recorded_* from the medications table, but that overwrote a record's true
    // historical dose with the medication's CURRENT dose (wrong after a dose
    // change). Historical rows are left untouched: rows with no snapshot fall back
    // to a live medications join at display time (see _MedicationRecordList).
    if (oldVersion < 17) {
      // Deletes are now PHYSICAL. A deleted today-slot is remembered in
      // deleted_medication_slots so it never reappears in 今日用药提醒.
      await db.execute('''
        CREATE TABLE IF NOT EXISTS deleted_medication_slots (
          id INTEGER PRIMARY KEY AUTOINCREMENT,
          medication_id INTEGER NOT NULL,
          scheduled_time TEXT NOT NULL,
          date TEXT NOT NULL,
          UNIQUE(medication_id, scheduled_time, date)
        )
      ''');
      // Migrate existing tombstones: record their slot, then physically delete.
      await db.execute('''
        INSERT OR IGNORE INTO deleted_medication_slots (medication_id, scheduled_time, date)
        SELECT medication_id, scheduled_time, date FROM medication_records WHERE permanently_deleted = 1
      ''');
      await db.execute("DELETE FROM medication_records WHERE permanently_deleted = 1");
      // 漏服 (missed) is no longer a real record type — physically delete them all.
      await db.execute("DELETE FROM medication_records WHERE status = 'missed'");
      // The permanently_deleted column is left in place (dead, always 0) since
      // SQLite DROP COLUMN isn't supported on all Android versions; it is ignored.
    }
  }

  Future<void> _onCreate(Database db, int version) async {
    await db.execute('''
      CREATE TABLE user_profile (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        nickname TEXT NOT NULL,
        avatar_path TEXT,
        diseases TEXT DEFAULT '[]',
        deepseek_api_key TEXT,
        occupation TEXT,
        user_type TEXT DEFAULT 'patient',
        recovery_status TEXT,
        specialties TEXT DEFAULT '[]',
        hospital TEXT,
        real_name TEXT,
        title TEXT,
        id_verified INTEGER DEFAULT 0,
        license_verified INTEGER DEFAULT 0,
        professional_approved INTEGER DEFAULT 0,
        id_card_front TEXT,
        id_card_back TEXT,
        license_path TEXT,
        prof_verify_status TEXT DEFAULT 'none',
        realname_front TEXT,
        realname_back TEXT,
        realname_status TEXT DEFAULT 'none',
        region TEXT,
        created_at TEXT NOT NULL
      )
    ''');

    await db.execute('''
      CREATE TABLE medications (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        name TEXT NOT NULL,
        dosage TEXT NOT NULL,
        unit TEXT NOT NULL,
        notes TEXT DEFAULT '',
        medication_type TEXT DEFAULT 'prescription',
        created_at TEXT NOT NULL
      )
    ''');

    await db.execute('''
      CREATE TABLE medication_schedules (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        medication_id INTEGER NOT NULL,
        scheduled_time TEXT NOT NULL,
        reminder_offset_minutes INTEGER DEFAULT 0,
        notification_id INTEGER,
        FOREIGN KEY (medication_id) REFERENCES medications(id) ON DELETE CASCADE
      )
    ''');

    await db.execute('''
      CREATE TABLE medication_records (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        medication_id INTEGER NOT NULL,
        scheduled_time TEXT NOT NULL,
        actual_time TEXT,
        status TEXT NOT NULL,
        date TEXT NOT NULL,
        notes TEXT DEFAULT '',
        recorded_medication_name TEXT,
        recorded_dosage TEXT,
        recorded_unit TEXT,
        recorded_scheduled_time TEXT,
        recorded_date TEXT,
        recorded_status TEXT,
        FOREIGN KEY (medication_id) REFERENCES medications(id) ON DELETE CASCADE
      )
    ''');

    // Physically-deleted today-slots, remembered so they never reappear in 今日
    // 用药提醒 (replaces the old permanently_deleted tombstone approach).
    await db.execute('''
      CREATE TABLE deleted_medication_slots (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        medication_id INTEGER NOT NULL,
        scheduled_time TEXT NOT NULL,
        date TEXT NOT NULL,
        UNIQUE(medication_id, scheduled_time, date)
      )
    ''');

    await db.execute('''
      CREATE TABLE mood_records (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        score INTEGER NOT NULL,
        tags TEXT DEFAULT '[]',
        notes TEXT DEFAULT '',
        created_at TEXT NOT NULL
      )
    ''');

    await db.execute('''
      CREATE TABLE sleep_records (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        date TEXT NOT NULL,
        sleep_time TEXT NOT NULL,
        wake_time TEXT NOT NULL,
        duration_minutes INTEGER NOT NULL,
        early_wake INTEGER DEFAULT 0,
        quality_score INTEGER NOT NULL,
        notes TEXT DEFAULT '',
        created_at TEXT NOT NULL
      )
    ''');

    await db.execute('''
      CREATE TABLE diary_entries (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        content TEXT NOT NULL,
        mood_score INTEGER,
        mood_tags TEXT DEFAULT '[]',
        image_paths TEXT DEFAULT '[]',
        created_at TEXT NOT NULL,
        updated_at TEXT NOT NULL
      )
    ''');

    await db.execute('''
      CREATE TABLE appointments (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        date TEXT NOT NULL,
        hospital TEXT NOT NULL,
        department TEXT DEFAULT '',
        doctor TEXT DEFAULT '',
        diagnosis TEXT DEFAULT '',
        prescription TEXT DEFAULT '',
        next_appointment_date TEXT,
        next_appointment_time TEXT,
        reminder_options TEXT,
        custom_reminder_time TEXT,
        reminder_notification_ids TEXT,
        doctor_questions TEXT DEFAULT '',
        next_appointment_set INTEGER DEFAULT 0,
        notes TEXT DEFAULT '',
        created_at TEXT NOT NULL
      )
    ''');

    await db.execute('''
      CREATE TABLE upcoming_appointments (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        date TEXT NOT NULL,
        time TEXT,
        hospital TEXT DEFAULT '',
        doctor TEXT DEFAULT '',
        department TEXT DEFAULT '',
        reminder_options TEXT,
        custom_reminder_time TEXT,
        reminder_notification_ids TEXT,
        doctor_questions TEXT DEFAULT '',
        missed INTEGER DEFAULT 0,
        notes TEXT DEFAULT '',
        created_at TEXT NOT NULL
      )
    ''');

    await db.execute('''
      CREATE TABLE exercise_records (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        date TEXT NOT NULL,
        type TEXT NOT NULL,
        duration_minutes INTEGER NOT NULL,
        notes TEXT DEFAULT '',
        created_at TEXT NOT NULL
      )
    ''');

    await db.execute('''
      CREATE TABLE dream_records (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        date TEXT NOT NULL,
        content TEXT NOT NULL,
        emotion_tag TEXT NOT NULL,
        created_at TEXT NOT NULL
      )
    ''');

    await db.execute('''
      CREATE TABLE cognition_records (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        date TEXT NOT NULL,
        score INTEGER NOT NULL,
        content TEXT DEFAULT '',
        created_at TEXT NOT NULL
      )
    ''');

    await db.execute('''
      CREATE TABLE hallucination_records (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        date TEXT NOT NULL,
        types TEXT DEFAULT '[]',
        severity INTEGER NOT NULL,
        content TEXT DEFAULT '',
        created_at TEXT NOT NULL
      )
    ''');

    await db.execute('''
      CREATE TABLE compulsive_behavior_records (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        date TEXT NOT NULL,
        distress_level INTEGER NOT NULL,
        content TEXT DEFAULT '',
        created_at TEXT NOT NULL
      )
    ''');

    await db.execute('''
      CREATE TABLE obsessive_thought_records (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        date TEXT NOT NULL,
        distress_level INTEGER NOT NULL,
        content TEXT DEFAULT '',
        created_at TEXT NOT NULL
      )
    ''');

    await db.execute('''
      CREATE TABLE emotion_events (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        date TEXT NOT NULL,
        event_types TEXT DEFAULT '[]',
        intensity INTEGER NOT NULL,
        duration_minutes INTEGER,
        coping_methods TEXT DEFAULT '[]',
        content TEXT DEFAULT '',
        created_at TEXT NOT NULL
      )
    ''');

    await db.execute('''
      CREATE TABLE social_activities (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        date TEXT NOT NULL,
        activity_types TEXT DEFAULT '[]',
        people_count INTEGER,
        mood_score INTEGER NOT NULL,
        notes TEXT DEFAULT '',
        created_at TEXT NOT NULL
      )
    ''');

    await db.execute('''
      CREATE TABLE outdoor_activities (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        date TEXT NOT NULL,
        destination TEXT DEFAULT '',
        activity_types TEXT DEFAULT '[]',
        companion TEXT DEFAULT '独自',
        mood_score INTEGER NOT NULL,
        notes TEXT DEFAULT '',
        created_at TEXT NOT NULL
      )
    ''');

    await db.execute('''
      CREATE TABLE monthly_summaries (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        year_month TEXT NOT NULL UNIQUE,
        summary_text TEXT NOT NULL,
        generated_at TEXT NOT NULL
      )
    ''');

    await db.execute('''
      CREATE TABLE weekly_summaries (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        year_week TEXT NOT NULL UNIQUE,
        summary_text TEXT NOT NULL,
        generated_at TEXT NOT NULL
      )
    ''');

    await db.execute('''
      CREATE TABLE since_visit_summaries (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        start_date TEXT NOT NULL,
        summary_text TEXT NOT NULL,
        generated_at TEXT NOT NULL
      )
    ''');

    await db.execute('''
      CREATE TABLE focus_records (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        date TEXT NOT NULL,
        focus_score INTEGER NOT NULL,
        task_completion TEXT NOT NULL,
        distraction_count INTEGER,
        notes TEXT DEFAULT '',
        created_at TEXT NOT NULL
      )
    ''');

    await db.execute('''
      CREATE TABLE mania_records (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        date TEXT NOT NULL,
        energy_score INTEGER NOT NULL,
        euphoria_score INTEGER NOT NULL,
        sleep_reduction TEXT NOT NULL,
        racing_thoughts TEXT DEFAULT '',
        impulsive_behavior TEXT DEFAULT '',
        created_at TEXT NOT NULL
      )
    ''');
  }

  // ── Generic helpers ──────────────────────────────────────────────────────

  Future<int> insert(String table, Map<String, dynamic> row) async {
    final db = await database;
    return db.insert(table, row, conflictAlgorithm: ConflictAlgorithm.replace);
  }

  Future<int> update(String table, Map<String, dynamic> row, {required String where, required List<Object?> whereArgs}) async {
    final db = await database;
    return db.update(table, row, where: where, whereArgs: whereArgs);
  }

  Future<int> delete(String table, {required String where, required List<Object?> whereArgs}) async {
    final db = await database;
    return db.delete(table, where: where, whereArgs: whereArgs);
  }

  Future<List<Map<String, dynamic>>> query(
    String table, {
    String? where,
    List<Object?>? whereArgs,
    String? orderBy,
    int? limit,
  }) async {
    final db = await database;
    return db.query(table, where: where, whereArgs: whereArgs, orderBy: orderBy, limit: limit);
  }

  Future<void> deleteAll() async {
    final db = await database;
    final tables = [
      'user_profile', 'medications', 'medication_schedules', 'medication_records',
      'mood_records', 'sleep_records', 'diary_entries', 'appointments', 'upcoming_appointments',
      'exercise_records', 'dream_records', 'cognition_records', 'hallucination_records',
      'compulsive_behavior_records', 'obsessive_thought_records', 'emotion_events',
      'social_activities', 'outdoor_activities', 'monthly_summaries', 'weekly_summaries',
      'since_visit_summaries', 'focus_records', 'mania_records',
      'deleted_medication_slots',
    ];
    for (final t in tables) {
      await db.delete(t);
    }
  }

  /// Clears all health record data while preserving the user_profile table.
  Future<void> clearRecordData() async {
    final db = await database;
    const tables = [
      'mood_records', 'sleep_records', 'diary_entries', 'appointments', 'upcoming_appointments',
      'medication_records', 'medication_schedules', 'medications',
      'exercise_records', 'dream_records', 'cognition_records', 'hallucination_records',
      'compulsive_behavior_records', 'obsessive_thought_records', 'emotion_events',
      'social_activities', 'outdoor_activities', 'monthly_summaries', 'weekly_summaries',
      'since_visit_summaries', 'focus_records', 'mania_records',
      'deleted_medication_slots',
    ];
    for (final t in tables) {
      await db.delete(t);
    }
  }
}
