import 'package:flutter/material.dart';
import '../database/database_helper.dart';
import '../models/medication.dart';
import '../services/notification_service.dart';

class MedicationProvider extends ChangeNotifier {
  List<Medication> _medications = [];
  List<MedicationSchedule> _schedules = [];
  List<MedicationRecord> _records = [];
  // Slots (medication_id|scheduled_time|date) the user physically deleted — kept
  // so they never reappear in 今日用药提醒.
  Set<String> _deletedSlots = {};

  List<Medication> get medications => _medications;
  List<MedicationSchedule> get schedules => _schedules;
  // Deletes are physical, so every stored record is a real one.
  List<MedicationRecord> get records => _records;

  static String _slotKey(int medicationId, String scheduledTime, String date) =>
      '$medicationId|$scheduledTime|$date';

  /// Earliest scheduled time for a medication ('HH:mm'); '99:99' when it has no
  /// schedule so such medications sort to the bottom.
  String earliestTimeFor(int? medId) {
    if (medId == null) return '99:99';
    final times = _schedules.where((s) => s.medicationId == medId).map((s) => s.scheduledTime).toList();
    if (times.isEmpty) return '99:99';
    times.sort();
    return times.first;
  }

  /// Medications sorted by their earliest scheduled time (morning → night),
  /// with unscheduled medications last.
  List<Medication> get medicationsByEarliestTime {
    final list = [..._medications];
    list.sort((a, b) => earliestTimeFor(a.id).compareTo(earliestTimeFor(b.id)));
    return list;
  }

  Future<void> load() async {
    final db = DatabaseHelper.instance;
    _medications = (await db.query('medications', orderBy: 'created_at DESC')).map(Medication.fromMap).toList();
    _schedules = (await db.query('medication_schedules')).map(MedicationSchedule.fromMap).toList();
    _records = (await db.query('medication_records', orderBy: 'date DESC, scheduled_time ASC')).map(MedicationRecord.fromMap).toList();
    final deleted = await db.query('deleted_medication_slots');
    _deletedSlots = {
      for (final s in deleted) _slotKey(s['medication_id'] as int, s['scheduled_time'] as String, s['date'] as String),
    };
    _debugDumpStatuses();
    notifyListeners();
  }

  /// DEBUG: prints the distinct `status` values actually stored in
  /// medication_records (with counts), so the on-device data can be verified.
  void _debugDumpStatuses() {
    final byStatus = <String, int>{};
    for (final r in _records) {
      byStatus[r.status] = (byStatus[r.status] ?? 0) + 1;
    }
    debugPrint('[medication_records] rows=${_records.length}, distinct status -> counts: $byStatus. '
        'NOTE: status is stored as ENGLISH keys (taken/delayed/early/not_taken), not Chinese.');
  }

  List<MedicationSchedule> schedulesFor(int medicationId) =>
      _schedules.where((s) => s.medicationId == medicationId).toList();

  Medication? _medicationById(int id) {
    for (final m in _medications) {
      if (m.id == id) return m;
    }
    return null;
  }

  List<MedicationRecord> todayRecords() {
    final today = _todayStr();
    return records.where((r) => r.date == today).toList();
  }

  String _todayStr() {
    final now = DateTime.now();
    return '${now.year}-${now.month.toString().padLeft(2,'0')}-${now.day.toString().padLeft(2,'0')}';
  }

  double todayCompletionRate() {
    final today = todayRecords();
    if (today.isEmpty) return 0;
    final taken = today.where((r) => adherenceTakenStatuses.contains(r.status)).length;
    return taken / today.length;
  }

  // 依从率 buckets. Numerator = 已服用/延迟服用/提早服用. Denominator = those plus
  // 未服用 (not_taken). Any other status (legacy 漏服 etc.) is NOT counted. Deleted
  // records are physically gone, so they never reach these calculations.
  static const adherenceTakenStatuses = {'taken', 'delayed', 'early'};
  static const adherenceCountedStatuses = {'taken', 'delayed', 'early', 'not_taken'};

  /// 依从率 = (已服用+延迟服用+提早服用) / (未服用+已服用+延迟服用+提早服用) × 100%.
  /// Days with no record don't count (no record → not in denominator). Returns
  /// null when no record counts, so callers can show "暂无数据".
  double? adherenceRateFor(Iterable<MedicationRecord> records) {
    var taken = 0, total = 0;
    for (final r in records) {
      if (!adherenceCountedStatuses.contains(r.status)) continue; // skip non-counted
      total++;
      if (adherenceTakenStatuses.contains(r.status)) taken++;
    }
    return total == 0 ? null : taken / total;
  }

  /// 总体依从率 (我的 tab):
  ///   numerator   = status ∈ 已服用/延迟服用/提早服用
  ///   denominator = status ∈ 未服用/已服用/延迟服用/提早服用
  /// Returns null (→ "暂无数据") when there are no counted records.
  double? overallAdherenceRate() {
    var taken = 0, total = 0;
    final byStatus = <String, int>{};
    for (final r in _records) {
      byStatus[r.status] = (byStatus[r.status] ?? 0) + 1;
      if (!adherenceCountedStatuses.contains(r.status)) continue; // skip non-counted
      total++;
      if (adherenceTakenStatuses.contains(r.status)) taken++;
    }
    final pct = total == 0 ? 0 : (taken / total * 100).round();
    debugPrint('[总体依从率] counted=$total taken=$taken → $pct%  (by status=$byStatus)');

    return total == 0 ? null : taken / total;
  }

  /// Adherence over the inclusive calendar-day range [start]..[endInclusive]
  /// (compared on the record's `date` field). Used for 本周 / 上月 summaries.
  double? periodAdherenceRate(DateTime start, DateTime endInclusive) {
    final s = DateTime(start.year, start.month, start.day);
    final e = DateTime(endInclusive.year, endInclusive.month, endInclusive.day);
    return adherenceRateFor(records.where((r) {
      final d = DateTime.tryParse(r.date);
      if (d == null) return false;
      final dd = DateTime(d.year, d.month, d.day);
      return !dd.isBefore(s) && !dd.isAfter(e);
    }));
  }

  Future<void> addMedication(Medication med, List<String> times, {int reminderOffsetMinutes = 0}) async {
    final db = DatabaseHelper.instance;
    final id = await db.insert('medications', med.toMap());
    final newMed = Medication.fromMap({...med.toMap(), 'id': id});
    _medications.insert(0, newMed);

    for (final t in times) {
      final schedId = await db.insert('medication_schedules', MedicationSchedule(medicationId: id, scheduledTime: t, reminderOffsetMinutes: reminderOffsetMinutes).toMap());
      // The notification id is the schedule's own id so it can be cancelled later.
      await db.update('medication_schedules', {'notification_id': schedId}, where: 'id = ?', whereArgs: [schedId]);
      _schedules.add(MedicationSchedule(id: schedId, medicationId: id, scheduledTime: t, reminderOffsetMinutes: reminderOffsetMinutes, notificationId: schedId));
    }
    await _scheduleFor(id, newMed.name, newMed.dosage, newMed.unit);
    notifyListeners();
  }

  /// Updates an existing medication and replaces all of its schedules.
  Future<void> updateMedication(Medication med, List<String> times, {int reminderOffsetMinutes = 0}) async {
    final db = DatabaseHelper.instance;
    await db.update('medications', med.toMap(), where: 'id = ?', whereArgs: [med.id]);
    final idx = _medications.indexWhere((m) => m.id == med.id);
    if (idx >= 0) _medications[idx] = med;

    // Cancel the old slots' notifications, then replace the schedules.
    await _cancelFor(med.id!);
    await db.delete('medication_schedules', where: 'medication_id = ?', whereArgs: [med.id]);
    _schedules.removeWhere((s) => s.medicationId == med.id);
    for (final t in times) {
      final schedId = await db.insert('medication_schedules', MedicationSchedule(medicationId: med.id!, scheduledTime: t, reminderOffsetMinutes: reminderOffsetMinutes).toMap());
      await db.update('medication_schedules', {'notification_id': schedId}, where: 'id = ?', whereArgs: [schedId]);
      _schedules.add(MedicationSchedule(id: schedId, medicationId: med.id!, scheduledTime: t, reminderOffsetMinutes: reminderOffsetMinutes, notificationId: schedId));
    }
    await _scheduleFor(med.id!, med.name, med.dosage, med.unit);
    notifyListeners();
  }

  Future<void> deleteMedication(int id) async {
    await _cancelFor(id);
    await DatabaseHelper.instance.delete('medications', where: 'id = ?', whereArgs: [id]);
    _medications.removeWhere((m) => m.id == id);
    _schedules.removeWhere((s) => s.medicationId == id);
    // Do NOT touch medication_records: historical 服药记录 are permanently frozen
    // and display from their own recorded_* snapshot, independent of medications.
    notifyListeners();
  }

  // Schedules a real alarm for each of a medication's slots.
  Future<void> _scheduleFor(int medId, String name, String dosage, String unit) async {
    try {
      for (final s in _schedules.where((s) => s.medicationId == medId)) {
        if (s.notificationId == null) continue;
        await NotificationService.instance.scheduleMedicationReminder(
          id: s.notificationId!,
          medicationName: name,
          dosage: '$dosage$unit',
          time: s.scheduledTime,
          offsetMinutes: s.reminderOffsetMinutes,
        );
      }
    } catch (_) {/* notifications unavailable */}
  }

  Future<void> _cancelFor(int medId) async {
    try {
      for (final s in _schedules.where((s) => s.medicationId == medId)) {
        if (s.notificationId != null) await NotificationService.instance.cancelNotification(s.notificationId!);
      }
    } catch (_) {/* notifications unavailable */}
  }

  /// Reschedules alarms for every active medication slot. Called on startup and
  /// after sound/vibration settings change (scheduling with the same id replaces
  /// any existing alarm).
  Future<void> syncAlarms() async {
    try {
      for (final med in _medications) {
        if (med.id == null) continue;
        await _scheduleFor(med.id!, med.name, med.dosage, med.unit);
      }
    } catch (_) {/* notifications unavailable */}
  }

  /// Today's medication slots derived live from medications × schedules, each
  /// paired with its existing record (if any). Slots with no record are 未服用.
  List<TodayMedItem> todayMedItems() {
    final today = _todayStr();
    final items = <TodayMedItem>[];
    for (final med in _medications) {
      if (med.id == null) continue;
      for (final sched in schedulesFor(med.id!)) {
        // A slot the user physically deleted today must never reappear.
        if (_deletedSlots.contains(_slotKey(med.id!, sched.scheduledTime, today))) continue;
        MedicationRecord? rec;
        for (final r in _records) {
          if (r.date == today && r.medicationId == med.id && r.scheduledTime == sched.scheduledTime) {
            rec = r;
            break;
          }
        }
        items.add(TodayMedItem(medication: med, scheduledTime: sched.scheduledTime, record: rec));
      }
    }
    items.sort((a, b) => a.scheduledTime.compareTo(b.scheduledTime));
    return items;
  }

  /// Sets the status for a today slot. status: 'taken' | 'delayed' | 'early' |
  /// 'pending' (未服用 — removes any record). Creates/updates the record with
  /// the current time as actual_time for non-pending statuses.
  Future<void> setMedicationStatus({
    required int medicationId,
    required String scheduledTime,
    required String status,
  }) async {
    final db = DatabaseHelper.instance;
    final today = _todayStr();
    final idx = _records.indexWhere((r) => r.date == today && r.medicationId == medicationId && r.scheduledTime == scheduledTime);

    if (status == 'pending') {
      if (idx >= 0) {
        final rec = _records[idx];
        if (rec.id != null) {
          await db.delete('medication_records', where: 'id = ?', whereArgs: [rec.id]);
        }
        _records.removeAt(idx);
        notifyListeners();
      }
      return;
    }

    final existingId = idx >= 0 ? _records[idx].id : null;
    // Snapshot the medication's current name/dosage/unit + the scheduled time so
    // the record keeps these values even if the medication is edited later.
    final med = _medicationById(medicationId);
    final updated = MedicationRecord(
      id: existingId,
      medicationId: medicationId,
      scheduledTime: scheduledTime,
      // Actual time is intentionally not recorded — only the status is tracked.
      actualTime: null,
      status: status,
      date: today,
      recordedMedicationName: med?.name ?? '',
      recordedDosage: med?.dosage ?? '',
      recordedUnit: med?.unit ?? '',
      recordedScheduledTime: scheduledTime,
      recordedDate: today,
      recordedStatus: status,
    );
    if (existingId != null) {
      await db.update('medication_records', updated.toMap(), where: 'id = ?', whereArgs: [existingId]);
      _records[idx] = updated;
    } else {
      final id = await db.insert('medication_records', updated.toMap());
      final saved = MedicationRecord.fromMap({...updated.toMap(), 'id': id});
      if (idx >= 0) {
        _records[idx] = saved;
      } else {
        _records.add(saved);
      }
    }
    notifyListeners();
  }

  /// Inserts a manually-created 服药记录 (新增服药记录). Returns nothing.
  Future<void> addRecord(MedicationRecord rec) async {
    final id = await DatabaseHelper.instance.insert('medication_records', rec.toMap());
    _records.add(MedicationRecord.fromMap({...rec.toMap(), 'id': id}));
    notifyListeners();
  }

  /// Updates an existing medication_records row (edit from 服药记录).
  Future<void> updateRecord(MedicationRecord rec) async {
    if (rec.id == null) return;
    await DatabaseHelper.instance.update('medication_records', rec.toMap(), where: 'id = ?', whereArgs: [rec.id]);
    final idx = _records.indexWhere((r) => r.id == rec.id);
    if (idx >= 0) _records[idx] = rec;
    notifyListeners();
  }

  /// Permanently deletes a 服药记录: the row is physically removed from the
  /// database, and its (medication_id, scheduled_time, date) slot is remembered
  /// in deleted_medication_slots so it never reappears in 今日用药提醒.
  Future<void> deleteRecord(int id) async {
    final idx = _records.indexWhere((r) => r.id == id);
    if (idx < 0) return;
    final rec = _records[idx];
    final db = DatabaseHelper.instance;
    await db.delete('medication_records', where: 'id = ?', whereArgs: [id]);
    await db.insert('deleted_medication_slots', {
      'medication_id': rec.medicationId,
      'scheduled_time': rec.scheduledTime,
      'date': rec.date,
    });
    _records.removeAt(idx);
    _deletedSlots.add(_slotKey(rec.medicationId, rec.scheduledTime, rec.date));
    notifyListeners();
  }
}

/// A derived view of a single scheduled medication slot for today.
class TodayMedItem {
  final Medication medication;
  final String scheduledTime;
  final MedicationRecord? record;

  TodayMedItem({required this.medication, required this.scheduledTime, this.record});

  /// 'pending' (未服用) when no record exists yet.
  String get status => record?.status ?? 'pending';
}
