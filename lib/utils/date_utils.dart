import 'package:intl/intl.dart';

class AppDateUtils {
  static String todayStr() {
    final n = DateTime.now();
    return '${n.year}-${n.month.toString().padLeft(2, '0')}-${n.day.toString().padLeft(2, '0')}';
  }

  static String formatDate(DateTime d) => DateFormat('yyyy年MM月dd日').format(d);
  static String formatDateShort(DateTime d) => DateFormat('MM月dd日').format(d);
  static String formatTime(DateTime d) => DateFormat('HH:mm').format(d);
  static String formatDateTime(DateTime d) => DateFormat('yyyy-MM-dd HH:mm').format(d);
  static String formatYearMonth(DateTime d) => DateFormat('yyyy年MM月').format(d);

  static String greeting(String nickname) {
    final h = DateTime.now().hour;
    if (h >= 6 && h < 12) return '早上好，$nickname';
    if (h >= 12 && h < 18) return '下午好，$nickname';
    if (h >= 18) return '晚上好，$nickname';
    return '夜深了，$nickname，注意休息';
  }

  static int daysBetween(DateTime a, DateTime b) => b.difference(a).inDays;

  static String relativeDate(String dateStr) {
    final d = DateTime.tryParse(dateStr);
    if (d == null) return dateStr;
    // Compare calendar dates only (local), ignoring time-of-day so a date one
    // day ahead is always "明天", never "今天".
    final now = DateTime.now();
    final target = DateTime(d.year, d.month, d.day);
    final today = DateTime(now.year, now.month, now.day);
    final diff = target.difference(today).inDays;
    if (diff == 0) return '今天';
    if (diff == 1) return '明天';
    if (diff == -1) return '昨天';
    if (diff > 1) return '还有 $diff 天';
    return '已过期';
  }
}
