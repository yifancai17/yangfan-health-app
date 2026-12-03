import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:permission_handler/permission_handler.dart';
import 'alarm_service.dart';

/// Reminder scheduling façade. Scheduling is backed by the native AlarmManager
/// (real alarm-clock style: full-screen, ringtone + vibration, survives Doze and
/// reboot) — see [AlarmService] and the Kotlin Alarm* classes. This class keeps
/// the original public API/id scheme so callers are unchanged, and also exposes
/// the ringtone / Do-Not-Disturb / settings helpers backed by the native
/// "yangfan/sound" channel.
class NotificationService {
  static final NotificationService instance = NotificationService._();
  NotificationService._();

  // Native bridge for ringtone preview + ringer/DND state + settings page.
  static const _soundChannel = MethodChannel('yangfan/sound');

  // SharedPreferences keys kept for backward-compatibility with older builds.
  static const prefSound = 'notification_sound';
  static const prefSoundName = 'notification_sound_name';
  static const prefVibration = 'notification_vibration';

  // ── Follow-up (复诊) option keys ──────────────────────────────────────────────
  static const followUpMorning9 = 'morning9'; // 当日 09:00
  static const followUpNoon12 = 'noon12'; // 当日 12:00
  static const followUpPrevDay12 = 'prevDay12'; // 前一天，与复诊同一时间

  // Slot indices within an appointment's id namespace.
  static const _slotMorning9 = 0;
  static const _slotNoon12 = 1;
  static const _slotPrevDay = 2;
  static const _slotCustom = 3;
  static const _slotCount = 4;

  int _slotId(int appointmentId, int slot) => 2000000 + appointmentId * 10 + slot;

  Future<void> init() async {
    await requestPermission();
  }

  /// Retained for callers; settings are now read on the native side as needed.
  Future<void> loadPrefs() async {}

  /// Requests notification + exact-alarm permissions (POST_NOTIFICATIONS on
  /// Android 13+, SCHEDULE_EXACT_ALARM on Android 12+). Returns true if
  /// notifications are granted.
  Future<bool> requestPermission() async {
    bool granted = false;
    try {
      final notif = await Permission.notification.request();
      granted = notif.isGranted;
      debugPrint('[Notif] POST_NOTIFICATIONS: $notif');
    } catch (e) {
      debugPrint('[Notif] notification permission error: $e');
    }
    try {
      if (await Permission.scheduleExactAlarm.isDenied) {
        final exact = await Permission.scheduleExactAlarm.request();
        debugPrint('[Notif] SCHEDULE_EXACT_ALARM: $exact');
      }
    } catch (e) {
      debugPrint('[Notif] exact-alarm permission error: $e');
    }
    return granted;
  }

  // ── Medication alarms (one per scheduled time per medication) ────────────────

  /// Daily repeating alarm for a single medication time slot.
  Future<void> scheduleMedicationReminder({
    required int id,
    required String medicationName,
    required String dosage, // e.g. "20mg" / "1片"
    required String time, // "HH:mm"
    int offsetMinutes = 0,
  }) async {
    final parts = time.split(':');
    if (parts.length != 2) return;
    var total = (int.tryParse(parts[0]) ?? 0) * 60 + (int.tryParse(parts[1]) ?? 0) - offsetMinutes;
    total %= 1440;
    if (total < 0) total += 1440;

    final when = _nextDaily(total ~/ 60, total % 60);
    final med = dosage.isEmpty ? medicationName : '$medicationName $dosage';
    // Pass just this medication as a segment; the native side merges all meds /
    // appointments that fire in the same minute into one alarm.
    await AlarmService.instance.scheduleAlarm(
      id: id,
      when: when,
      text: med,
      repeatDaily: true,
      kind: 'medication',
    );
  }

  // ── Follow-up (复诊) alarms ───────────────────────────────────────────────────

  // Upcoming (未就诊) items live in a different table; namespace their ids.
  Future<List<int>> scheduleUpcomingReminders({
    required int upcomingId,
    required String hospital,
    required DateTime date,
    required List<String> options,
    String? time,
    String? customReminderTime,
    String doctor = '',
    String department = '',
  }) =>
      scheduleFollowUpReminders(
        appointmentId: 500000 + upcomingId,
        hospital: hospital,
        date: date,
        options: options,
        time: time,
        customReminderTime: customReminderTime,
        doctor: doctor,
        department: department,
      );

  Future<void> cancelUpcomingReminders(int upcomingId) => cancelFollowUpReminders(500000 + upcomingId);

  Future<void> cancelFollowUpReminders(int appointmentId) async {
    for (var slot = 0; slot < _slotCount; slot++) {
      await AlarmService.instance.cancelAlarm(_slotId(appointmentId, slot));
    }
  }

  /// (Re)schedules the selected follow-up alarms. Returns the base notification
  /// ids that were actually scheduled (for persistence).
  Future<List<int>> scheduleFollowUpReminders({
    required int appointmentId,
    required String hospital,
    required DateTime date,
    required List<String> options,
    String? time,
    String? customReminderTime,
    String doctor = '',
    String department = '',
  }) async {
    await cancelFollowUpReminders(appointmentId);
    final day = DateTime(date.year, date.month, date.day);
    // Raw hospital for the structured display (empty → line hidden on the alarm);
    // h is only a fallback used in the merged notification one-liner.
    final hosp = hospital.trim();
    final h = hosp.isEmpty ? '医院' : hosp;
    final t = (time != null && time.trim().isNotEmpty) ? time.trim() : '';
    // Appointment date+time, e.g. "6月8日 周一 14:30" (exact date, no relative term).
    final weekday = _weekdays[(day.weekday - 1) % 7];
    final datetime = '${day.month}月${day.day}日 $weekday${t.isNotEmpty ? ' $t' : ''}';
    // 科室 / 医生 — each omitted if empty; joined on one line when both present.
    final deptDoctor = [department.trim(), doctor.trim()].where((s) => s.isNotEmpty).join(' ');
    // Plain segment text used for the merged notification one-liner.
    final segment = '$h $datetime';

    // "提前一天" fires at the appointment's own time (default 09:00).
    int prevHour = 9, prevMin = 0;
    if (t.contains(':')) {
      final tp = t.split(':');
      prevHour = int.tryParse(tp[0]) ?? 9;
      prevMin = int.tryParse(tp[1]) ?? 0;
    }

    final scheduled = <int>[];
    Future<void> one(int slot, DateTime when) async {
      if (!when.isAfter(DateTime.now())) return;
      await AlarmService.instance.scheduleAlarm(
        id: _slotId(appointmentId, slot),
        when: when,
        text: segment,
        repeatDaily: false,
        kind: 'appointment',
        hospital: hosp,
        deptDoctor: deptDoctor,
        datetime: datetime,
      );
      scheduled.add(_slotId(appointmentId, slot));
    }

    for (final opt in options) {
      switch (opt) {
        case followUpMorning9:
          await one(_slotMorning9, DateTime(day.year, day.month, day.day, 9, 0));
          break;
        case followUpNoon12:
          await one(_slotNoon12, DateTime(day.year, day.month, day.day, 12, 0));
          break;
        case followUpPrevDay12:
          final prev = day.subtract(const Duration(days: 1));
          await one(_slotPrevDay, DateTime(prev.year, prev.month, prev.day, prevHour, prevMin));
          break;
      }
    }

    if (customReminderTime != null && customReminderTime.isNotEmpty) {
      debugPrint('[Notif] Custom reminder saved: $customReminderTime (appt=$appointmentId)');
      final when = DateTime.tryParse(customReminderTime);
      if (when != null) await one(_slotCustom, when);
    }
    debugPrint('[Notif] scheduleFollowUpReminders appt=$appointmentId ids=$scheduled');
    return scheduled;
  }

  Future<void> cancelNotification(int id) => AlarmService.instance.cancelAlarm(id);

  Future<void> cancelAll() => AlarmService.instance.cancelAllAlarms();

  /// Schedules a test alarm 5 seconds from now through the SAME AlarmManager
  /// path as real medication/appointment alarms — so if this fires correctly
  /// (full screen + ringtone + 知道了 button), real reminders will too.
  Future<void> showTestNow() async {
    final when = DateTime.now().add(const Duration(seconds: 5));
    await AlarmService.instance.scheduleAlarm(
      id: 999999,
      when: when,
      text: '这是一条测试提醒\n扬帆提醒功能正常工作 ✓',
      repeatDaily: false,
      kind: 'test',
    );
  }

  DateTime _nextDaily(int hour, int minute) {
    final now = DateTime.now();
    var scheduled = DateTime(now.year, now.month, now.day, hour, minute);
    if (!scheduled.isAfter(now)) scheduled = scheduled.add(const Duration(days: 1));
    return scheduled;
  }

  // ── Ringtone preview + silent/DND + settings (native yangfan/sound) ──────────

  Future<void> playSystemRingtone() async {
    try {
      await _soundChannel.invokeMethod('playDefaultRingtone');
    } catch (e) {
      debugPrint('[Sound] playDefaultRingtone error: $e');
    }
  }

  Future<void> stopSystemRingtone() async {
    try {
      await _soundChannel.invokeMethod('stopRingtone');
    } catch (_) {}
  }

  Future<void> playRingtoneUri(String? uri) async {
    try {
      await _soundChannel.invokeMethod('playUri', {'uri': uri ?? ''});
    } catch (e) {
      debugPrint('[Sound] playUri error: $e');
    }
  }

  Future<({String title, String uri})?> pickSystemRingtone({String? current}) async {
    try {
      final res = await _soundChannel.invokeMethod<Map<dynamic, dynamic>>(
        'pickRingtone',
        {'current': (current != null && current.startsWith('content://')) ? current : ''},
      );
      if (res == null) return null;
      final uri = '${res['uri'] ?? ''}';
      if (uri.isEmpty) return null;
      return (title: '${res['title'] ?? '已选铃声'}', uri: uri);
    } catch (e) {
      debugPrint('[Sound] pickRingtone error: $e');
      return null;
    }
  }

  /// Returns a user-facing warning if the device would suppress the reminder
  /// sound (silent / vibrate-only / DND), or null if it should ring.
  Future<String?> soundModeWarning() async {
    try {
      final dnd = await _soundChannel.invokeMethod<bool>('isDndActive') ?? false;
      final ringer = await _soundChannel.invokeMethod<int>('getRingerMode') ?? -1;
      debugPrint('[Sound] dnd=$dnd ringerMode=$ringer');
      if (dnd) return '勿扰模式（DND）已开启，提醒可能不会响铃。请在系统设置中允许本应用在勿扰模式下提醒。';
      if (ringer == 0) return '手机当前为静音模式，提醒将不会响铃。';
      if (ringer == 1) return '手机当前为震动模式，提醒只会震动、不会响铃。';
    } catch (e) {
      debugPrint('[Sound] soundModeWarning error: $e');
    }
    return null;
  }

  /// Opens this app's system notification settings page. Returns false if the
  /// native side couldn't open it (caller can fall back to app settings).
  Future<bool> openNotificationSettings() async {
    try {
      return await _soundChannel.invokeMethod<bool>('openNotificationSettings') ?? false;
    } catch (e) {
      debugPrint('[Notif] openNotificationSettings error: $e');
      return false;
    }
  }

  // ── Human-readable reminder labels (for 未就诊 cards) ──────────────────────────
  static const _weekdays = ['周一', '周二', '周三', '周四', '周五', '周六', '周日'];

  /// Builds short labels for the reminders attached to an appointment, e.g.
  /// ["当日9:00", "周一14:30"]. Used to show reminder times directly on cards.
  static List<String> reminderLabels({
    required String date,
    String? time,
    required List<String> options,
    String? customReminderTime,
  }) {
    final day = DateTime.tryParse(date);
    final labels = <String>[];

    String hm(int h, int m) => '$h:${m.toString().padLeft(2, '0')}';

    int? apptH, apptM;
    if (time != null && time.trim().contains(':')) {
      final tp = time.trim().split(':');
      apptH = int.tryParse(tp[0]);
      apptM = int.tryParse(tp[1]);
    }

    for (final opt in options) {
      switch (opt) {
        case followUpPrevDay12:
          labels.add('前一天${hm(apptH ?? 9, apptM ?? 0)}');
          break;
        case followUpMorning9:
          labels.add('当日9:00');
          break;
        case followUpNoon12:
          labels.add('当日12:00');
          break;
      }
    }

    if (customReminderTime != null && customReminderTime.isNotEmpty) {
      final c = DateTime.tryParse(customReminderTime);
      if (c != null) {
        final wd = _weekdays[(c.weekday - 1) % 7];
        if (day != null && c.year == day.year && c.month == day.month && c.day == day.day) {
          labels.add('当日${hm(c.hour, c.minute)}');
        } else {
          labels.add('$wd${hm(c.hour, c.minute)}');
        }
      }
    }
    return labels;
  }
}
