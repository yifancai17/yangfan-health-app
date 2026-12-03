import 'package:flutter/services.dart';
import '../providers/record_providers.dart';

/// Pushes data to the 复诊倒计时 home-screen widget and reads the launch target
/// when the app is opened by tapping a widget.
///
/// Data is computed in Dart and handed to the native side (MainActivity), which
/// stores it in SharedPreferences and refreshes the widget. No-ops off Android.
class WidgetService {
  static const _channel = MethodChannel('yangfan/widget');

  /// Recomputes the countdown (nearest 未就诊 appointment on/after today) and
  /// pushes it natively. Safe to call often (app open, appointment change).
  static Future<void> update(UpcomingAppointmentProvider upcoming) async {
    final now = DateTime.now();
    final todayMid = DateTime(now.year, now.month, now.day);
    int? days;
    String hospital = '';
    String date = '';
    String? best;
    for (final a in upcoming.items) {
      if (a.missed) continue;
      final d = DateTime.tryParse(a.date);
      if (d == null) continue;
      final dm = DateTime(d.year, d.month, d.day);
      if (dm.isBefore(todayMid)) continue; // overdue 未就诊 don't drive the countdown
      if (best == null || a.date.compareTo(best) < 0) {
        best = a.date;
        date = a.date;
        hospital = a.hospital;
        days = dm.difference(todayMid).inDays;
      }
    }

    try {
      await _channel.invokeMethod('updateWidgets', {
        'days': days, // null when there is no upcoming appointment
        'hospital': hospital,
        'date': date,
      });
    } catch (_) {/* not on Android / channel unavailable */}
  }

  /// Returns the pending widget launch target ("follow_up") once, then clears it.
  /// Null when the app wasn't opened from a widget.
  static Future<String?> consumeLaunchTarget() async {
    try {
      return await _channel.invokeMethod<String>('consumeLaunchTarget');
    } catch (_) {
      return null;
    }
  }
}
