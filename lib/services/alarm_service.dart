import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

/// Thin wrapper over the native AlarmManager bridge (MainActivity.kt,
/// channel "yangfan/alarm"). Schedules real alarms (full-screen, ringtone +
/// vibration, survive Doze/reboot) instead of plain notifications.
class AlarmService {
  static final AlarmService instance = AlarmService._();
  AlarmService._();

  static const _ch = MethodChannel('yangfan/alarm');

  /// Schedules an exact alarm at [when]. [text]/[kind] are merged natively with
  /// any other alarm in the same minute into ONE alarm screen. [repeatDaily]
  /// keeps re-arming every 24h. Past times are skipped.
  ///
  /// [kind]: 'medication' → grouped as "该吃X药了：…", 'appointment' → "复诊提醒：…",
  /// anything else (e.g. 'raw'/'test') → shown verbatim.
  Future<void> scheduleAlarm({
    required int id,
    required DateTime when,
    required String text,
    bool repeatDaily = false,
    String kind = 'medication',
    String hospital = '',
    String deptDoctor = '',
    String datetime = '',
  }) async {
    if (!when.isAfter(DateTime.now())) {
      debugPrint('[Alarm] SKIP past id=$id when=$when now=${DateTime.now()}');
      return;
    }
    try {
      await _ch.invokeMethod('scheduleAlarm', {
        'id': id,
        'triggerAtMillis': when.millisecondsSinceEpoch,
        'text': text,
        'kind': kind,
        'repeatDaily': repeatDaily,
        'hospital': hospital,
        'deptDoctor': deptDoctor,
        'datetime': datetime,
      });
      debugPrint('[Alarm] scheduled id=$id at $when daily=$repeatDaily kind=$kind text="$text"');
    } catch (e) {
      debugPrint('[Alarm] schedule error id=$id: $e');
    }
  }

  Future<void> cancelAlarm(int id) async {
    try {
      await _ch.invokeMethod('cancelAlarm', {'id': id});
    } catch (e) {
      debugPrint('[Alarm] cancel error id=$id: $e');
    }
  }

  Future<void> cancelAllAlarms() async {
    try {
      await _ch.invokeMethod('cancelAllAlarms');
    } catch (e) {
      debugPrint('[Alarm] cancelAll error: $e');
    }
  }

  /// Re-arms every persisted alarm natively (also done automatically on boot).
  Future<void> rescheduleAllAlarms() async {
    try {
      await _ch.invokeMethod('rescheduleAll');
    } catch (e) {
      debugPrint('[Alarm] rescheduleAll error: $e');
    }
  }

  Future<bool> canScheduleExactAlarms() async {
    try {
      return await _ch.invokeMethod<bool>('canScheduleExactAlarms') ?? true;
    } catch (_) {
      return true;
    }
  }
}
