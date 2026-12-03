// Lightweight providers for the remaining record types

import 'package:flutter/material.dart';
import '../database/database_helper.dart';
import '../models/diary_entry.dart';
import '../models/appointment.dart';
import '../models/upcoming_appointment.dart';
import '../models/exercise_record.dart';
import '../models/dream_record.dart';
import '../models/cognition_record.dart';
import '../models/hallucination_record.dart';
import '../models/compulsive_record.dart';
import '../models/emotion_event.dart';
import '../models/social_activity.dart';
import '../models/focus_record.dart';
import '../models/mania_record.dart';

// ── Diary ────────────────────────────────────────────────────────────────────

class DiaryProvider extends ChangeNotifier {
  List<DiaryEntry> _entries = [];
  List<DiaryEntry> get entries => _entries;

  Future<void> load() async {
    final rows = await DatabaseHelper.instance.query('diary_entries', orderBy: 'created_at DESC');
    _entries = rows.map(DiaryEntry.fromMap).toList();
    notifyListeners();
  }

  Future<void> add(DiaryEntry entry) async {
    final id = await DatabaseHelper.instance.insert('diary_entries', entry.toMap());
    _entries.insert(0, DiaryEntry.fromMap({...entry.toMap(), 'id': id}));
    notifyListeners();
  }

  Future<void> update(DiaryEntry entry) async {
    await DatabaseHelper.instance.update('diary_entries', entry.toMap(), where: 'id = ?', whereArgs: [entry.id]);
    final idx = _entries.indexWhere((e) => e.id == entry.id);
    if (idx >= 0) _entries[idx] = entry;
    notifyListeners();
  }

  Future<void> delete(int id) async {
    await DatabaseHelper.instance.delete('diary_entries', where: 'id = ?', whereArgs: [id]);
    _entries.removeWhere((e) => e.id == id);
    notifyListeners();
  }
}

// ── Appointment ──────────────────────────────────────────────────────────────

class AppointmentProvider extends ChangeNotifier {
  List<Appointment> _appointments = [];
  List<Appointment> get appointments => _appointments;

  List<Appointment> get upcoming {
    final now = DateTime.now();
    final in30 = now.add(const Duration(days: 30));
    return _appointments.where((a) {
      if (a.nextAppointmentDate == null) return false;
      final d = DateTime.tryParse(a.nextAppointmentDate!);
      return d != null && d.isAfter(now) && d.isBefore(in30);
    }).toList()
      ..sort((a, b) => a.nextAppointmentDate!.compareTo(b.nextAppointmentDate!));
  }

  Future<void> load() async {
    final rows = await DatabaseHelper.instance.query('appointments', orderBy: 'date DESC');
    _appointments = rows.map(Appointment.fromMap).toList();
    notifyListeners();
  }

  Future<int> add(Appointment appt) async {
    final id = await DatabaseHelper.instance.insert('appointments', appt.toMap());
    _appointments.insert(0, Appointment.fromMap({...appt.toMap(), 'id': id}));
    notifyListeners();
    return id;
  }

  Future<void> update(Appointment appt) async {
    await DatabaseHelper.instance.update('appointments', appt.toMap(), where: 'id = ?', whereArgs: [appt.id]);
    final idx = _appointments.indexWhere((a) => a.id == appt.id);
    if (idx >= 0) _appointments[idx] = appt;
    notifyListeners();
  }

  Future<void> delete(int id) async {
    await DatabaseHelper.instance.delete('appointments', where: 'id = ?', whereArgs: [id]);
    _appointments.removeWhere((a) => a.id == id);
    notifyListeners();
  }
}

// ── Upcoming (未就诊) appointments ─────────────────────────────────────────────
class UpcomingAppointmentProvider extends ChangeNotifier {
  List<UpcomingAppointment> _items = [];
  List<UpcomingAppointment> get items => _items;

  void _sort() {
    _items.sort((a, b) {
      final ka = '${a.date} ${a.time ?? '00:00'}';
      final kb = '${b.date} ${b.time ?? '00:00'}';
      return ka.compareTo(kb);
    });
  }

  Future<void> load() async {
    final rows = await DatabaseHelper.instance.query('upcoming_appointments');
    _items = rows.map(UpcomingAppointment.fromMap).toList();
    _sort();
    notifyListeners();
  }

  Future<int> add(UpcomingAppointment appt) async {
    final id = await DatabaseHelper.instance.insert('upcoming_appointments', appt.toMap());
    _items.add(UpcomingAppointment.fromMap({...appt.toMap(), 'id': id}));
    _sort();
    notifyListeners();
    return id;
  }

  Future<void> update(UpcomingAppointment appt) async {
    await DatabaseHelper.instance.update('upcoming_appointments', appt.toMap(), where: 'id = ?', whereArgs: [appt.id]);
    final idx = _items.indexWhere((a) => a.id == appt.id);
    if (idx >= 0) _items[idx] = appt;
    _sort();
    notifyListeners();
  }

  Future<void> delete(int id) async {
    await DatabaseHelper.instance.delete('upcoming_appointments', where: 'id = ?', whereArgs: [id]);
    _items.removeWhere((a) => a.id == id);
    notifyListeners();
  }
}

// ── Exercise ─────────────────────────────────────────────────────────────────

class ExerciseProvider extends ChangeNotifier {
  List<ExerciseRecord> _records = [];
  List<ExerciseRecord> get records => _records;

  bool get todayHasRecord {
    final today = _todayStr();
    return _records.any((r) => r.date == today);
  }

  String _todayStr() {
    final n = DateTime.now();
    return '${n.year}-${n.month.toString().padLeft(2,'0')}-${n.day.toString().padLeft(2,'0')}';
  }

  Future<void> load() async {
    final rows = await DatabaseHelper.instance.query('exercise_records', orderBy: 'date DESC');
    _records = rows.map(ExerciseRecord.fromMap).toList();
    notifyListeners();
  }

  Future<void> add(ExerciseRecord record) async {
    final id = await DatabaseHelper.instance.insert('exercise_records', record.toMap());
    _records.insert(0, ExerciseRecord.fromMap({...record.toMap(), 'id': id}));
    notifyListeners();
  }

  Future<void> delete(int id) async {
    await DatabaseHelper.instance.delete('exercise_records', where: 'id = ?', whereArgs: [id]);
    _records.removeWhere((r) => r.id == id);
    notifyListeners();
  }

  List<ExerciseRecord> getLastNDays(int days) {
    final cutoff = DateTime.now().subtract(Duration(days: days));
    final cutoffStr = '${cutoff.year}-${cutoff.month.toString().padLeft(2,'0')}-${cutoff.day.toString().padLeft(2,'0')}';
    return _records.where((r) => r.date.compareTo(cutoffStr) >= 0).toList();
  }
}

// ── Dream ────────────────────────────────────────────────────────────────────

class DreamProvider extends ChangeNotifier {
  List<DreamRecord> _records = [];
  List<DreamRecord> get records => _records;

  Future<void> load() async {
    final rows = await DatabaseHelper.instance.query('dream_records', orderBy: 'date DESC');
    _records = rows.map(DreamRecord.fromMap).toList();
    notifyListeners();
  }

  Future<void> add(DreamRecord record) async {
    final id = await DatabaseHelper.instance.insert('dream_records', record.toMap());
    _records.insert(0, DreamRecord.fromMap({...record.toMap(), 'id': id}));
    notifyListeners();
  }

  Future<void> delete(int id) async {
    await DatabaseHelper.instance.delete('dream_records', where: 'id = ?', whereArgs: [id]);
    _records.removeWhere((r) => r.id == id);
    notifyListeners();
  }
}

// ── Cognition ────────────────────────────────────────────────────────────────

class CognitionProvider extends ChangeNotifier {
  List<CognitionRecord> _records = [];
  List<CognitionRecord> get records => _records;

  Future<void> load() async {
    final rows = await DatabaseHelper.instance.query('cognition_records', orderBy: 'date DESC');
    _records = rows.map(CognitionRecord.fromMap).toList();
    notifyListeners();
  }

  Future<void> add(CognitionRecord record) async {
    final id = await DatabaseHelper.instance.insert('cognition_records', record.toMap());
    _records.insert(0, CognitionRecord.fromMap({...record.toMap(), 'id': id}));
    notifyListeners();
  }

  Future<void> delete(int id) async {
    await DatabaseHelper.instance.delete('cognition_records', where: 'id = ?', whereArgs: [id]);
    _records.removeWhere((r) => r.id == id);
    notifyListeners();
  }
}

// ── Hallucination ────────────────────────────────────────────────────────────

class HallucinationProvider extends ChangeNotifier {
  List<HallucinationRecord> _records = [];
  List<HallucinationRecord> get records => _records;

  Future<void> load() async {
    final rows = await DatabaseHelper.instance.query('hallucination_records', orderBy: 'date DESC');
    _records = rows.map(HallucinationRecord.fromMap).toList();
    notifyListeners();
  }

  Future<void> add(HallucinationRecord record) async {
    final id = await DatabaseHelper.instance.insert('hallucination_records', record.toMap());
    _records.insert(0, HallucinationRecord.fromMap({...record.toMap(), 'id': id}));
    notifyListeners();
  }

  Future<void> delete(int id) async {
    await DatabaseHelper.instance.delete('hallucination_records', where: 'id = ?', whereArgs: [id]);
    _records.removeWhere((r) => r.id == id);
    notifyListeners();
  }
}

// ── Compulsive Behavior ───────────────────────────────────────────────────────

class CompulsiveBehaviorProvider extends ChangeNotifier {
  List<CompulsiveBehaviorRecord> _records = [];
  List<CompulsiveBehaviorRecord> get records => _records;

  Future<void> load() async {
    final rows = await DatabaseHelper.instance.query('compulsive_behavior_records', orderBy: 'date DESC');
    _records = rows.map(CompulsiveBehaviorRecord.fromMap).toList();
    notifyListeners();
  }

  Future<void> add(CompulsiveBehaviorRecord record) async {
    final id = await DatabaseHelper.instance.insert('compulsive_behavior_records', record.toMap());
    _records.insert(0, CompulsiveBehaviorRecord.fromMap({...record.toMap(), 'id': id}));
    notifyListeners();
  }

  Future<void> delete(int id) async {
    await DatabaseHelper.instance.delete('compulsive_behavior_records', where: 'id = ?', whereArgs: [id]);
    _records.removeWhere((r) => r.id == id);
    notifyListeners();
  }
}

// ── Obsessive Thought ─────────────────────────────────────────────────────────

class ObsessiveThoughtProvider extends ChangeNotifier {
  List<ObsessiveThoughtRecord> _records = [];
  List<ObsessiveThoughtRecord> get records => _records;

  Future<void> load() async {
    final rows = await DatabaseHelper.instance.query('obsessive_thought_records', orderBy: 'date DESC');
    _records = rows.map(ObsessiveThoughtRecord.fromMap).toList();
    notifyListeners();
  }

  Future<void> add(ObsessiveThoughtRecord record) async {
    final id = await DatabaseHelper.instance.insert('obsessive_thought_records', record.toMap());
    _records.insert(0, ObsessiveThoughtRecord.fromMap({...record.toMap(), 'id': id}));
    notifyListeners();
  }

  Future<void> delete(int id) async {
    await DatabaseHelper.instance.delete('obsessive_thought_records', where: 'id = ?', whereArgs: [id]);
    _records.removeWhere((r) => r.id == id);
    notifyListeners();
  }
}

// ── Emotion Event ─────────────────────────────────────────────────────────────

class EmotionEventProvider extends ChangeNotifier {
  List<EmotionEvent> _records = [];
  List<EmotionEvent> get records => _records;

  Future<void> load() async {
    final rows = await DatabaseHelper.instance.query('emotion_events', orderBy: 'date DESC');
    _records = rows.map(EmotionEvent.fromMap).toList();
    notifyListeners();
  }

  Future<void> add(EmotionEvent record) async {
    final id = await DatabaseHelper.instance.insert('emotion_events', record.toMap());
    _records.insert(0, EmotionEvent.fromMap({...record.toMap(), 'id': id}));
    notifyListeners();
  }

  Future<void> delete(int id) async {
    await DatabaseHelper.instance.delete('emotion_events', where: 'id = ?', whereArgs: [id]);
    _records.removeWhere((r) => r.id == id);
    notifyListeners();
  }
}

// ── Social Activity ───────────────────────────────────────────────────────────

class SocialActivityProvider extends ChangeNotifier {
  List<SocialActivity> _records = [];
  List<SocialActivity> get records => _records;

  Future<void> load() async {
    final rows = await DatabaseHelper.instance.query('social_activities', orderBy: 'date DESC');
    _records = rows.map(SocialActivity.fromMap).toList();
    notifyListeners();
  }

  Future<void> add(SocialActivity record) async {
    final id = await DatabaseHelper.instance.insert('social_activities', record.toMap());
    _records.insert(0, SocialActivity.fromMap({...record.toMap(), 'id': id}));
    notifyListeners();
  }

  Future<void> delete(int id) async {
    await DatabaseHelper.instance.delete('social_activities', where: 'id = ?', whereArgs: [id]);
    _records.removeWhere((r) => r.id == id);
    notifyListeners();
  }
}

// ── Outdoor Activity ──────────────────────────────────────────────────────────

class OutdoorActivityProvider extends ChangeNotifier {
  List<OutdoorActivity> _records = [];
  List<OutdoorActivity> get records => _records;

  Future<void> load() async {
    final rows = await DatabaseHelper.instance.query('outdoor_activities', orderBy: 'date DESC');
    _records = rows.map(OutdoorActivity.fromMap).toList();
    notifyListeners();
  }

  Future<void> add(OutdoorActivity record) async {
    final id = await DatabaseHelper.instance.insert('outdoor_activities', record.toMap());
    _records.insert(0, OutdoorActivity.fromMap({...record.toMap(), 'id': id}));
    notifyListeners();
  }

  Future<void> delete(int id) async {
    await DatabaseHelper.instance.delete('outdoor_activities', where: 'id = ?', whereArgs: [id]);
    _records.removeWhere((r) => r.id == id);
    notifyListeners();
  }
}

// ── Focus ─────────────────────────────────────────────────────────────────────

class FocusProvider extends ChangeNotifier {
  List<FocusRecord> _records = [];
  List<FocusRecord> get records => _records;

  Future<void> load() async {
    final rows = await DatabaseHelper.instance.query('focus_records', orderBy: 'date DESC');
    _records = rows.map(FocusRecord.fromMap).toList();
    notifyListeners();
  }

  Future<void> add(FocusRecord record) async {
    final id = await DatabaseHelper.instance.insert('focus_records', record.toMap());
    _records.insert(0, FocusRecord.fromMap({...record.toMap(), 'id': id}));
    notifyListeners();
  }

  Future<void> delete(int id) async {
    await DatabaseHelper.instance.delete('focus_records', where: 'id = ?', whereArgs: [id]);
    _records.removeWhere((r) => r.id == id);
    notifyListeners();
  }

  List<FocusRecord> getLastNDays(int days) {
    final cutoff = DateTime.now().subtract(Duration(days: days));
    final cutoffStr = '${cutoff.year}-${cutoff.month.toString().padLeft(2,'0')}-${cutoff.day.toString().padLeft(2,'0')}';
    return _records.where((r) => r.date.compareTo(cutoffStr) >= 0).toList();
  }
}

// ── Mania ─────────────────────────────────────────────────────────────────────

class ManiaProvider extends ChangeNotifier {
  List<ManiaRecord> _records = [];
  List<ManiaRecord> get records => _records;

  Future<void> load() async {
    final rows = await DatabaseHelper.instance.query('mania_records', orderBy: 'date DESC');
    _records = rows.map(ManiaRecord.fromMap).toList();
    notifyListeners();
  }

  Future<void> add(ManiaRecord record) async {
    final id = await DatabaseHelper.instance.insert('mania_records', record.toMap());
    _records.insert(0, ManiaRecord.fromMap({...record.toMap(), 'id': id}));
    notifyListeners();
  }

  Future<void> delete(int id) async {
    await DatabaseHelper.instance.delete('mania_records', where: 'id = ?', whereArgs: [id]);
    _records.removeWhere((r) => r.id == id);
    notifyListeners();
  }

  List<ManiaRecord> getLastNDays(int days) {
    final cutoff = DateTime.now().subtract(Duration(days: days));
    final cutoffStr = '${cutoff.year}-${cutoff.month.toString().padLeft(2,'0')}-${cutoff.day.toString().padLeft(2,'0')}';
    return _records.where((r) => r.date.compareTo(cutoffStr) >= 0).toList();
  }
}
