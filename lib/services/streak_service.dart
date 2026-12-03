import 'package:flutter/widgets.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../providers/mood_provider.dart';
import '../providers/medication_provider.dart';
import '../providers/sleep_provider.dart';
import '../providers/record_providers.dart';

/// 连续打卡天数, derived from the database so it survives app updates.
///
/// A "check-in day" = a day on which at least one record exists in ANY health
/// table (medication, mood, sleep, diary, exercise, dream, cognition,
/// hallucination, compulsive behaviour, obsessive thought, emotion event,
/// social, outdoor, focus, mania, 就诊记录). The streak is the number of
/// consecutive such days ending today (or yesterday if today has no records
/// yet). Cached to SharedPreferences ('checkin_streak') so it's carried in
/// backups.
class StreakService {
  static const prefsKey = 'checkin_streak';

  static String _dayKey(DateTime d) =>
      '${d.year}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

  /// Distinct check-in days ('yyyy-MM-dd') gathered from every health table.
  /// Pass `listen: true` from a build method (so the UI rebuilds when records
  /// change) and `listen: false` elsewhere.
  ///
  /// Auto-generated 漏服 (missed) medication rows are skipped — they are created
  /// by the system for un-acted past doses, not by the user, so they must not
  /// count as a check-in.
  static Set<String> collectCheckInDays(BuildContext context, {required bool listen}) {
    final days = <String>{};
    void addDate(String d) {
      final t = d.trim();
      if (t.length >= 10) days.add(t.substring(0, 10)); // normalize to yyyy-MM-dd
    }
    void addTime(DateTime d) => days.add(_dayKey(d));

    P prov<P>() => Provider.of<P>(context, listen: listen);

    for (final r in prov<MedicationProvider>().records) {
      if (r.status != 'missed') addDate(r.date);
    }
    for (final r in prov<MoodProvider>().records) addTime(r.createdAt);
    for (final r in prov<SleepProvider>().records) addDate(r.date);
    for (final r in prov<DiaryProvider>().entries) addTime(r.createdAt);
    for (final r in prov<ExerciseProvider>().records) addDate(r.date);
    for (final r in prov<DreamProvider>().records) addDate(r.date);
    for (final r in prov<CognitionProvider>().records) addDate(r.date);
    for (final r in prov<HallucinationProvider>().records) addDate(r.date);
    for (final r in prov<CompulsiveBehaviorProvider>().records) addDate(r.date);
    for (final r in prov<ObsessiveThoughtProvider>().records) addDate(r.date);
    for (final r in prov<EmotionEventProvider>().records) addDate(r.date);
    for (final r in prov<SocialActivityProvider>().records) addDate(r.date);
    for (final r in prov<OutdoorActivityProvider>().records) addDate(r.date);
    for (final r in prov<FocusProvider>().records) addDate(r.date);
    for (final r in prov<ManiaProvider>().records) addDate(r.date);
    for (final a in prov<AppointmentProvider>().appointments) addDate(a.date);
    return days;
  }

  /// Consecutive check-in days ending today, or yesterday if today has no record
  /// yet so an in-progress streak isn't shown as lost.
  static int computeStreak(Set<String> days) {
    if (days.isEmpty) return 0;
    final now = DateTime.now();
    var cursor = DateTime(now.year, now.month, now.day);
    if (!days.contains(_dayKey(cursor))) {
      cursor = cursor.subtract(const Duration(days: 1));
      if (!days.contains(_dayKey(cursor))) return 0;
    }
    var streak = 0;
    while (days.contains(_dayKey(cursor))) {
      streak++;
      cursor = cursor.subtract(const Duration(days: 1));
    }
    return streak;
  }

  /// Computes the streak from [days] and caches it. Called on app start and
  /// after a backup restore so the cached value always matches the database.
  static Future<int> recalculateAndStore(Set<String> days) async {
    final streak = computeStreak(days);
    final prefs = await SharedPreferences.getInstance();
    await prefs.setInt(prefsKey, streak);
    return streak;
  }
}
