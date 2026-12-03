import 'dart:convert';
import 'dart:io';
import 'package:path_provider/path_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../database/database_helper.dart';

class BackupService {
  /// SharedPreferences key remembering the user's chosen export directory.
  static const exportDirPrefKey = 'backup_export_dir';

  // Every table is exported and restored in full.
  static const _allTables = [
    'user_profile', 'medications', 'medication_schedules', 'medication_records',
    'deleted_medication_slots',
    'mood_records', 'sleep_records', 'diary_entries', 'appointments', 'upcoming_appointments',
    'exercise_records', 'dream_records', 'cognition_records', 'hallucination_records',
    'compulsive_behavior_records', 'obsessive_thought_records', 'emotion_events',
    'social_activities', 'outdoor_activities', 'monthly_summaries', 'weekly_summaries',
    'since_visit_summaries', 'focus_records', 'mania_records',
  ];

  // ── Export directory ───────────────────────────────────────────────────────
  // Public Downloads/扬帆 on Android (visible to the user); app documents on other
  // platforms or as a fallback when external storage isn't writable.
  static const _androidDownloadsDir = '/storage/emulated/0/Download/扬帆';

  Future<String> defaultExportDir() async {
    if (Platform.isAndroid) return _androidDownloadsDir;
    final docs = await getApplicationDocumentsDirectory();
    return '${docs.path}/扬帆';
  }

  /// The user's chosen export directory, or the default if none was set.
  Future<String> currentExportDir() async {
    final prefs = await SharedPreferences.getInstance();
    final saved = prefs.getString(exportDirPrefKey);
    if (saved != null && saved.isNotEmpty) return saved;
    return defaultExportDir();
  }

  Future<void> setExportDir(String path) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(exportDirPrefKey, path);
  }

  /// The directory actually written to: the preferred one if creatable/writable,
  /// otherwise a guaranteed-writable app directory (so export never hard-fails).
  Future<Directory> _resolveWritableDir() async {
    final preferred = await currentExportDir();
    try {
      final dir = Directory(preferred);
      if (!await dir.exists()) await dir.create(recursive: true);
      final probe = File('${dir.path}/.write_test');
      await probe.writeAsString('ok');
      await probe.delete();
      return dir;
    } catch (_) {
      final docs = await getApplicationDocumentsDirectory();
      final fallback = Directory('${docs.path}/yangfan_backups');
      if (!await fallback.exists()) await fallback.create(recursive: true);
      return fallback;
    }
  }

  // ── Export ───────────────────────────────────────────────────────────────
  /// Export all data as JSON. Returns the saved file path.
  Future<String> exportJson() async {
    final data = await _dumpAll();
    final json = const JsonEncoder.withIndent('  ').convert(data);
    final file = await _writeFile(json, 'yangfan_backup_${_timestamp()}.json');
    return file.path;
  }

  /// Export all data as a human-readable Chinese CSV: each table gets a Chinese
  /// "=== 名称 ===" header, Chinese column headers, translated values, dates as
  /// "2026年6月9日", and a blank line between tables. Returns the saved file path.
  Future<String> exportCsv() async {
    final data = await _dumpAll();
    final buf = StringBuffer();
    buf.write('﻿'); // UTF-8 BOM so Excel renders Chinese correctly

    List<dynamic> rows(String t) => data[t] as List<dynamic>? ?? const [];

    void section(String title, List<String> headers, List<dynamic> src,
        List<String> Function(Map<String, dynamic>) cells) {
      if (src.isEmpty) return;
      buf.writeln('=== $title ===');
      buf.writeln(headers.map(_csvEscape).join(','));
      for (final row in src) {
        buf.writeln(cells(Map<String, dynamic>.from(row as Map)).map(_csvEscape).join(','));
      }
      buf.writeln(); // blank row between tables
    }

    section('用户信息', ['编号', '昵称', '疾病', '职业', '用户类型', '康复状态', '地区', '注册时间'], rows('user_profile'),
        (m) => [_cs(m['id']), _cs(m['nickname']), _jsonList(m['diseases']), _cs(m['occupation']), _userType(m['user_type']), _cs(m['recovery_status']), _cs(m['region']), _cnDate(_cs(m['created_at']))]);

    section('药品管理', ['编号', '药品名称', '剂量', '单位', '类型', '备注', '添加时间'], rows('medications'),
        (m) => [_cs(m['id']), _cs(m['name']), _cs(m['dosage']), _cs(m['unit']), _medType(m['medication_type']), _cs(m['notes']), _cnDate(_cs(m['created_at']))]);

    section('服药时间', ['药品编号', '服药时间', '提前提醒'], rows('medication_schedules'),
        (m) => [_cs(m['medication_id']), _cs(m['scheduled_time']), _offset(m['reminder_offset_minutes'])]);

    section('服药记录', ['服用日期', '药品名称', '剂量', '单位', '服药时间', '服用状态'], rows('medication_records'),
        (m) => [_cnDate(_pick(m, 'recorded_date', 'date')), _cs(m['recorded_medication_name']), _cs(m['recorded_dosage']), _cs(m['recorded_unit']), _pick(m, 'recorded_scheduled_time', 'scheduled_time'), _medStatus(m['status'])]);

    section('就诊记录', ['就诊日期', '医院', '科室', '医生', '诊断', '处方', '备注', '下次复诊日期', '已设置下次复诊'], rows('appointments'),
        (m) => [_cnDate(_cs(m['date'])), _cs(m['hospital']), _cs(m['department']), _cs(m['doctor']), _cs(m['diagnosis']), _cs(m['prescription']), _cs(m['notes']), _cnDate(_cs(m['next_appointment_date'])), _yesNo(m['next_appointment_set'])]);

    section('复诊提醒', ['预约日期', '预约时间', '医院', '科室', '医生', '提醒设置', '自定义提醒时间', '想问医生的'], rows('upcoming_appointments'),
        (m) => [_cnDate(_cs(m['date'])), _cs(m['time']), _cs(m['hospital']), _cs(m['department']), _cs(m['doctor']), _reminderOptions(m['reminder_options']), _cnDateTime(_cs(m['custom_reminder_time'])), _cs(m['doctor_questions'])]);

    section('情绪记录', ['情绪评分', '情绪标签', '备注', '记录时间'], rows('mood_records'),
        (m) => [_cs(m['score']), _jsonList(m['tags']), _cs(m['notes']), _cnDate(_cs(m['created_at']))]);

    section('睡眠记录', ['日期', '入睡时间', '起床时间', '睡眠时长(分钟)', '睡眠质量', '早醒', '备注'], rows('sleep_records'),
        (m) => [_cnDate(_cs(m['date'])), _cs(m['sleep_time']), _cs(m['wake_time']), _cs(m['duration_minutes']), _cs(m['quality_score']), _yesNo(m['early_wake']), _cs(m['notes'])]);

    section('日记', ['日记内容', '情绪评分', '备注', '记录时间'], rows('diary_entries'),
        (m) => [_cs(m['content']), _cs(m['mood_score']), _jsonList(m['mood_tags']), _cnDate(_cs(m['created_at']))]);

    section('运动记录', ['日期', '运动类型', '时长(分钟)', '备注'], rows('exercise_records'),
        (m) => [_cnDate(_cs(m['date'])), _cs(m['type']), _cs(m['duration_minutes']), _cs(m['notes'])]);

    section('梦境记录', ['日期', '梦境内容', '梦境情绪'], rows('dream_records'),
        (m) => [_cnDate(_cs(m['date'])), _cs(m['content']), _cs(m['emotion_tag'])]);

    section('认知功能记录', ['日期', '认知评分', '描述'], rows('cognition_records'),
        (m) => [_cnDate(_cs(m['date'])), _cs(m['score']), _cs(m['content'])]);

    section('幻觉记录', ['日期', '幻觉类型', '严重程度', '描述'], rows('hallucination_records'),
        (m) => [_cnDate(_cs(m['date'])), _jsonList(m['types']), _cs(m['severity']), _cs(m['content'])]);

    section('强迫行为记录', ['日期', '困扰程度', '描述'], rows('compulsive_behavior_records'),
        (m) => [_cnDate(_cs(m['date'])), _cs(m['distress_level']), _cs(m['content'])]);

    section('强迫思维记录', ['日期', '困扰程度', '描述'], rows('obsessive_thought_records'),
        (m) => [_cnDate(_cs(m['date'])), _cs(m['distress_level']), _cs(m['content'])]);

    section('情绪事件记录', ['日期', '事件类型', '情绪强度', '持续时间(分钟)', '处理方式', '描述'], rows('emotion_events'),
        (m) => [_cnDate(_cs(m['date'])), _jsonList(m['event_types']), _cs(m['intensity']), _cs(m['duration_minutes']), _jsonList(m['coping_methods']), _cs(m['content'])]);

    section('社交活动记录', ['日期', '活动类型', '人数', '心情评分', '备注'], rows('social_activities'),
        (m) => [_cnDate(_cs(m['date'])), _jsonList(m['activity_types']), _cs(m['people_count']), _cs(m['mood_score']), _cs(m['notes'])]);

    section('出游活动记录', ['日期', '目的地', '活动类型', '同行人', '心情评分', '备注'], rows('outdoor_activities'),
        (m) => [_cnDate(_cs(m['date'])), _cs(m['destination']), _jsonList(m['activity_types']), _cs(m['companion']), _cs(m['mood_score']), _cs(m['notes'])]);

    section('专注力记录', ['日期', '专注力评分', '任务完成情况', '分心次数', '备注'], rows('focus_records'),
        (m) => [_cnDate(_cs(m['date'])), _cs(m['focus_score']), _cs(m['task_completion']), _cs(m['distraction_count']), _cs(m['notes'])]);

    section('躁狂状态记录', ['日期', '精力评分', '情绪高涨评分', '睡眠减少', '思维奔逸', '冲动行为'], rows('mania_records'),
        (m) => [_cnDate(_cs(m['date'])), _cs(m['energy_score']), _cs(m['euphoria_score']), _cs(m['sleep_reduction']), _cs(m['racing_thoughts']), _cs(m['impulsive_behavior'])]);

    section('月度总结', ['年月', '总结内容', '生成时间'], rows('monthly_summaries'),
        (m) => [_cs(m['year_month']), _cs(m['summary_text']), _cnDate(_cs(m['generated_at']))]);

    section('周度总结', ['年周', '总结内容', '生成时间'], rows('weekly_summaries'),
        (m) => [_cs(m['year_week']), _cs(m['summary_text']), _cnDate(_cs(m['generated_at']))]);

    section('距上次复诊总结', ['编号', '复诊日期', '总结内容', '生成时间'], rows('since_visit_summaries'),
        (m) => [_cs(m['id']), _cnDate(_cs(m['start_date'])), _cs(m['summary_text']), _cnDate(_cs(m['generated_at']))]);

    final file = await _writeFile(buf.toString(), 'yangfan_export_${_timestamp()}.csv');
    return file.path;
  }

  // ── CSV value formatting helpers ─────────────────────────────────────────
  String _cs(dynamic v) => v == null ? '' : v.toString();

  String _pick(Map<String, dynamic> m, String recordedKey, String fallbackKey) {
    final r = _cs(m[recordedKey]);
    return r.isNotEmpty ? r : _cs(m[fallbackKey]);
  }

  /// "2026-06-09" or ISO datetime → "2026年6月9日".
  String _cnDate(String raw) {
    if (raw.isEmpty) return '';
    final d = DateTime.tryParse(raw);
    return d == null ? raw : '${d.year}年${d.month}月${d.day}日';
  }

  /// ISO datetime → "2026年7月7日 12:30" (keeps the time, for custom reminders).
  String _cnDateTime(String raw) {
    if (raw.isEmpty) return '';
    final d = DateTime.tryParse(raw);
    if (d == null) return raw;
    return '${d.year}年${d.month}月${d.day}日 ${d.hour.toString().padLeft(2, '0')}:${d.minute.toString().padLeft(2, '0')}';
  }

  /// JSON array string (e.g. '["焦虑","失眠"]') → "焦虑、失眠".
  String _jsonList(dynamic raw) {
    if (raw == null) return '';
    final s = raw.toString();
    if (s.isEmpty || s == '[]') return '';
    try {
      final list = jsonDecode(s);
      if (list is List) return list.map((e) => e.toString()).join('、');
    } catch (_) {}
    return s;
  }

  String _userType(dynamic v) {
    switch (_cs(v)) {
      case 'patient': return '患者/康复者';
      case 'professional': return '从业者';
      default: return _cs(v);
    }
  }

  String _medType(dynamic v) {
    switch (_cs(v)) {
      case 'prescription': return '处方药';
      case 'supplement': return '补剂';
      default: return _cs(v);
    }
  }

  String _offset(dynamic v) {
    final n = v is int ? v : int.tryParse(_cs(v)) ?? 0;
    return n <= 0 ? '准时' : '提前$n分钟';
  }

  String _medStatus(dynamic v) {
    switch (_cs(v)) {
      case 'taken': return '已服用';
      case 'delayed': return '延迟服用';
      case 'early': return '提早服用';
      case 'not_taken': return '未服用';
      case 'missed': return '漏服';
      default: return _cs(v);
    }
  }

  String _yesNo(dynamic v) => (v == 1 || v == '1' || v == true) ? '是' : '否';

  String _reminderOptions(dynamic raw) {
    if (raw == null) return '';
    final s = raw.toString();
    if (s.isEmpty || s == '[]') return '';
    List<dynamic> list;
    try {
      final decoded = jsonDecode(s);
      list = decoded is List ? decoded : [s];
    } catch (_) {
      list = [s];
    }
    return list.map((k) {
      switch (k.toString()) {
        case 'prevDay12': return '提前一天';
        case 'morning9': return '当日上午9:00';
        case 'noon12': return '当日中午12:00';
        default: return k.toString();
      }
    }).join('、');
  }

  /// All JSON backup files in the export + legacy directories, newest first.
  Future<List<File>> listBackups() async {
    final dirs = <Directory>{};
    try { dirs.add(await _resolveWritableDir()); } catch (_) {}
    try {
      final docs = await getApplicationDocumentsDirectory();
      dirs.add(Directory('${docs.path}/yangfan_backups'));
    } catch (_) {}
    final files = <File>[];
    for (final dir in dirs) {
      if (!await dir.exists()) continue;
      files.addAll(dir.listSync().whereType<File>().where((f) => f.path.endsWith('.json')));
    }
    final seen = <String>{};
    final unique = files.where((f) => seen.add(f.path)).toList()
      ..sort((a, b) => b.lastModifiedSync().compareTo(a.lastModifiedSync()));
    return unique;
  }

  // ── Restore ──────────────────────────────────────────────────────────────
  /// Restore from a JSON backup: every table + all SharedPreferences. Returns
  /// the number of database records restored; throws on failure.
  Future<int> importJson(String filePath) async {
    final file = File(filePath);
    if (!await file.exists()) throw Exception('文件不存在');
    final text = await file.readAsString();
    final data = jsonDecode(text) as Map<String, dynamic>;

    final db = DatabaseHelper.instance;
    await db.deleteAll();

    var count = 0;
    for (final table in _allTables) {
      final rows = data[table] as List<dynamic>? ?? [];
      for (final row in rows) {
        // Keep the original primary key so foreign keys stay valid (deleteAll()
        // ran first, so there are no id collisions).
        final map = Map<String, dynamic>.from(row as Map);
        if (table == 'medication_records') {
          // Legacy backups may carry tombstones / 漏服 rows — normalize them.
          if ((map['permanently_deleted'] ?? 0) == 1) {
            // Old tombstone → remember the deleted slot instead of the record.
            await db.insert('deleted_medication_slots', {
              'medication_id': map['medication_id'],
              'scheduled_time': map['scheduled_time'],
              'date': map['date'],
            });
            continue;
          }
          if (map['status'] == 'missed') continue; // drop legacy 漏服
          map.remove('permanently_deleted'); // column no longer used
        }
        await db.insert(table, map);
        count++;
      }
    }

    // Restore all app settings.
    final sp = data['shared_preferences'];
    if (sp is Map) await _restorePrefs(sp);

    // Keep ALL restored medication_records, including today's. The 提醒 tab hides
    // any medication slot that already has a record for today (matched by
    // medication_id + scheduled_time), so taken/未服用 doses won't reappear.
    return count;
  }

  // ── Helpers ──────────────────────────────────────────────────────────────
  Future<Map<String, dynamic>> _dumpAll() async {
    final db = DatabaseHelper.instance;
    final result = <String, dynamic>{};
    for (final table in _allTables) {
      var rows = await db.query(table);
      // The legacy permanently_deleted column (dead, always 0 on upgraded DBs)
      // is not part of the export — deletes are physical now.
      if (table == 'medication_records') {
        rows = rows.map((r) {
          final m = Map<String, dynamic>.from(r)..remove('permanently_deleted');
          return m;
        }).toList();
      }
      result[table] = rows;
    }
    result['shared_preferences'] = await _dumpPrefs();
    result['_meta'] = {'exportedAt': DateTime.now().toIso8601String()};
    return result;
  }

  Future<Map<String, dynamic>> _dumpPrefs() async {
    final prefs = await SharedPreferences.getInstance();
    final map = <String, dynamic>{};
    for (final key in prefs.getKeys()) {
      map[key] = prefs.get(key);
    }
    return map;
  }

  Future<void> _restorePrefs(Map sp) async {
    final prefs = await SharedPreferences.getInstance();
    for (final e in sp.entries) {
      final key = e.key.toString();
      final v = e.value;
      if (v is bool) {
        await prefs.setBool(key, v);
      } else if (v is int) {
        await prefs.setInt(key, v);
      } else if (v is double) {
        await prefs.setDouble(key, v);
      } else if (v is String) {
        await prefs.setString(key, v);
      } else if (v is List) {
        await prefs.setStringList(key, v.map((x) => x.toString()).toList());
      }
    }
  }

  Future<File> _writeFile(String content, String filename) async {
    final dir = await _resolveWritableDir();
    final file = File('${dir.path}/$filename');
    await file.writeAsString(content, encoding: utf8);
    return file;
  }

  String _csvEscape(String v) {
    if (v.contains(',') || v.contains('"') || v.contains('\n')) {
      return '"${v.replaceAll('"', '""')}"';
    }
    return v;
  }

  String _timestamp() {
    final now = DateTime.now();
    return '${now.year}${now.month.toString().padLeft(2, '0')}${now.day.toString().padLeft(2, '0')}'
        '_${now.hour.toString().padLeft(2, '0')}${now.minute.toString().padLeft(2, '0')}';
  }
}
