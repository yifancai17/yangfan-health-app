import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../providers/mood_provider.dart';
import '../providers/medication_provider.dart';
import '../providers/sleep_provider.dart';
import '../providers/record_providers.dart';
import '../services/notification_service.dart';
import '../services/widget_service.dart';
import '../services/streak_service.dart';
import 'reminder/reminder_screen.dart';
import 'reminder/follow_up_screen.dart';
import 'record/record_home_screen.dart';
import 'profile/profile_screen.dart';

class MainShell extends StatefulWidget {
  const MainShell({super.key, this.initialIndex = 0});
  final int initialIndex;

  @override
  State<MainShell> createState() => _MainShellState();
}

class _MainShellState extends State<MainShell> with WidgetsBindingObserver {
  late int _index;

  // Key persisting the last calendar day the reminder data was refreshed for, so
  // a new day forces today's reminders to reset (no stale previous-day state).
  static const _lastOpenedDateKey = 'last_opened_date';

  // Captured once so listeners can be removed in dispose without context.
  late final MedicationProvider _medProvider;
  late final UpcomingAppointmentProvider _upcomingProvider;

  @override
  void initState() {
    super.initState();
    _index = widget.initialIndex;
    WidgetsBinding.instance.addObserver(this);
    // Keep the home-screen widgets in sync with medication + appointment data.
    _medProvider = context.read<MedicationProvider>();
    _upcomingProvider = context.read<UpcomingAppointmentProvider>();
    _medProvider.addListener(_pushWidgets);
    _upcomingProvider.addListener(_pushWidgets);
    _loadAllData();
  }

  @override
  void dispose() {
    _medProvider.removeListener(_pushWidgets);
    _upcomingProvider.removeListener(_pushWidgets);
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  void _pushWidgets() => WidgetService.update(_upcomingProvider);

  // Recompute 连续打卡 from the (now-loaded) records across all tables and cache it.
  Future<void> _recalcStreak() async {
    final days = StreakService.collectCheckInDays(context, listen: false);
    await StreakService.recalculateAndStore(days);
  }

  // Re-check the day whenever the app returns to the foreground: if it has rolled
  // over to a new day while backgrounded, reload so the reminder list resets.
  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      _refreshIfNewDay();
      _pushWidgets();
      _consumeWidgetLaunchTarget();
    }
  }

  // When opened by tapping a widget, jump to the matching destination.
  Future<void> _consumeWidgetLaunchTarget() async {
    final target = await WidgetService.consumeLaunchTarget();
    if (!mounted) return;
    if (target == 'follow_up') {
      Navigator.push(context, MaterialPageRoute(builder: (_) => const FollowUpScreen()));
    } else if (target == 'reminder') {
      setState(() => _index = 0);
    }
  }

  static String _todayStr() {
    final n = DateTime.now();
    return '${n.year}-${n.month.toString().padLeft(2, '0')}-${n.day.toString().padLeft(2, '0')}';
  }

  Future<void> _loadAllData() async {
    await Future.wait([
      context.read<MoodProvider>().load(),
      context.read<MedicationProvider>().load(),
      context.read<SleepProvider>().load(),
      context.read<DiaryProvider>().load(),
      context.read<AppointmentProvider>().load(),
      context.read<UpcomingAppointmentProvider>().load(),
      context.read<ExerciseProvider>().load(),
      context.read<DreamProvider>().load(),
      context.read<CognitionProvider>().load(),
      context.read<HallucinationProvider>().load(),
      context.read<CompulsiveBehaviorProvider>().load(),
      context.read<ObsessiveThoughtProvider>().load(),
      context.read<EmotionEventProvider>().load(),
      context.read<SocialActivityProvider>().load(),
      context.read<OutdoorActivityProvider>().load(),
      context.read<FocusProvider>().load(),
      context.read<ManiaProvider>().load(),
    ]);
    if (mounted) {
      await _rescheduleNotifications();
      await _recalcStreak();
    }
    // Record the day this startup load covered.
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_lastOpenedDateKey, _todayStr());
    // Push fresh data to the home-screen widgets and honor a widget tap.
    if (mounted) {
      _pushWidgets();
      await _consumeWidgetLaunchTarget();
    }
  }

  // If the calendar day has changed since data was last refreshed, reload the
  // medication + appointment data so today's reminders reset. Querying always
  // uses today's date (todayMedItems derives slots live), so this just forces a
  // rebuild with no caching of the previous day's state. Safe to call often.
  Future<void> _refreshIfNewDay() async {
    final prefs = await SharedPreferences.getInstance();
    final today = _todayStr();
    if (prefs.getString(_lastOpenedDateKey) == today) return;
    if (!mounted) return;
    await Future.wait([
      context.read<MedicationProvider>().load(),
      context.read<AppointmentProvider>().load(),
      context.read<UpcomingAppointmentProvider>().load(),
    ]);
    await prefs.setString(_lastOpenedDateKey, today);
  }

  // Reschedule all alarms from the database on startup (also recovers after a
  // device reboot once the app is next opened).
  Future<void> _rescheduleNotifications() async {
    try {
      final medProvider = context.read<MedicationProvider>();
      final upcoming = context.read<UpcomingAppointmentProvider>().items;
      final appointments = context.read<AppointmentProvider>().appointments;
      await medProvider.syncAlarms();
      // 未就诊 appointment reminders (options and/or a custom reminder time).
      for (final u in upcoming) {
        final dt = DateTime.tryParse(u.date);
        if (u.id == null || dt == null || u.missed) continue;
        if (u.reminderOptions.isEmpty && (u.customReminderTime == null || u.customReminderTime!.isEmpty)) continue;
        await NotificationService.instance.scheduleUpcomingReminders(
          upcomingId: u.id!,
          hospital: u.hospital,
          date: dt,
          options: u.reminderOptions,
          time: u.time,
          customReminderTime: u.customReminderTime,
          doctor: u.doctor,
          department: u.department,
        );
      }
      // Completed-record follow-up reminders.
      for (final a in appointments) {
        if (a.id == null || a.nextAppointmentDate == null) continue;
        if (a.reminderOptions.isEmpty && (a.customReminderTime == null || a.customReminderTime!.isEmpty)) continue;
        final dt = DateTime.tryParse(a.nextAppointmentDate!);
        if (dt == null) continue;
        await NotificationService.instance.scheduleFollowUpReminders(
          appointmentId: a.id!,
          hospital: a.hospital,
          date: dt,
          options: a.reminderOptions,
          time: a.nextAppointmentTime,
          customReminderTime: a.customReminderTime,
          doctor: a.doctor,
          department: a.department,
        );
      }
    } catch (_) {/* notifications unavailable */}
  }

  static const _tabs = [
    _TabItem(icon: Icons.notifications_outlined, activeIcon: Icons.notifications, label: '提醒'),
    _TabItem(icon: Icons.edit_note_outlined, activeIcon: Icons.edit_note, label: '记录'),
    _TabItem(icon: Icons.person_outline, activeIcon: Icons.person, label: '我的'),
  ];

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: IndexedStack(
        index: _index,
        children: const [
          ReminderScreen(),
          RecordHomeScreen(),
          ProfileScreen(),
        ],
      ),
      bottomNavigationBar: BottomNavigationBar(
        currentIndex: _index,
        onTap: (i) {
          setState(() => _index = i);
          // Opening the 提醒 tab re-checks the day so reminders reset on rollover.
          if (i == 0) _refreshIfNewDay();
        },
        items: _tabs.map((t) => BottomNavigationBarItem(
          icon: Icon(t.icon),
          activeIcon: Icon(t.activeIcon),
          label: t.label,
        )).toList(),
      ),
    );
  }
}

class _TabItem {
  final IconData icon;
  final IconData activeIcon;
  final String label;
  const _TabItem({required this.icon, required this.activeIcon, required this.label});
}
