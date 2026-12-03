import 'notification_service.dart';

/// Maps parsed reminder phrases ("提前一天" / "当日上午9点" / "当日中午12点") or raw
/// option keys to NotificationService follow-up option keys. Shared by both the
/// 记录 and 提醒 智能输入 sheets so reminder parsing behaves identically.
List<String> reminderKeysFromPhrases(List<String> raw) {
  final keys = <String>{};
  for (final r in raw) {
    final s = r.trim();
    if (s.isEmpty) continue;
    if (s == NotificationService.followUpPrevDay12 || s.contains('提前一天') || s.contains('前一天') || s.contains('前1天')) {
      keys.add(NotificationService.followUpPrevDay12);
      continue;
    }
    // A preset is on-the-hour only (9:00 / 12:00). A phrase carrying a specific
    // minute ("12:30", "9点半", "8点30分") is a custom time and must NOT collapse
    // into a preset — otherwise "当日12:30" would wrongly select the noon preset.
    final hasNonZeroMinute = RegExp(r':(?!00)[0-5]\d').hasMatch(s) || s.contains('半') || s.contains('分');
    if (hasNonZeroMinute) continue;
    if (s == NotificationService.followUpNoon12 || s.contains('12') || s.contains('十二') || s.contains('中午')) {
      keys.add(NotificationService.followUpNoon12);
    } else if (s == NotificationService.followUpMorning9 || s.contains('9') || s.contains('九') || s.contains('上午') || s.contains('早')) {
      keys.add(NotificationService.followUpMorning9);
    }
  }
  return keys.toList();
}
