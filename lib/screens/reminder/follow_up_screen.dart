import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../theme/app_theme.dart';
import '../../providers/record_providers.dart';
import '../../services/notification_service.dart';
import '../../models/appointment.dart';
import '../../models/upcoming_appointment.dart';
import '../../utils/date_utils.dart';
import '../../widgets/common_widgets.dart';
import '../record/appointment/appointment_screen.dart' show showAppointmentForm;

// 设置提醒 options for a 未就诊 item (key → label), in display order.
const _upcomingReminderOptions = [
  (NotificationService.followUpPrevDay12, '提前一天提醒'),
  (NotificationService.followUpMorning9, '当日上午9:00提醒'),
  (NotificationService.followUpNoon12, '当日中午12:00提醒'),
];

String _fmtDate(DateTime d) =>
    '${d.year}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

String _fmtTime(TimeOfDay t) =>
    '${t.hour.toString().padLeft(2, '0')}:${t.minute.toString().padLeft(2, '0')}';

/// Picks a date, then optionally a time (cancel the time picker for date-only).
/// Returns (dateStr, timeStr?) or null if the date picker was cancelled.
Future<(String, String?)?> pickDateAndOptionalTime(BuildContext context) async {
  final now = DateTime.now();
  final date = await showDatePicker(
    context: context,
    initialDate: now,
    firstDate: now,
    lastDate: DateTime(2030),
    helpText: '选择复诊日期',
  );
  if (date == null) return null;
  if (!context.mounted) return (_fmtDate(date), null);
  final time = await showTimePicker(
    context: context,
    initialTime: TimeOfDay.now(),
    helpText: '选择时间（可选，取消则只设日期）',
  );
  return (_fmtDate(date), time != null ? _fmtTime(time) : null);
}

class FollowUpScreen extends StatefulWidget {
  const FollowUpScreen({super.key});

  @override
  State<FollowUpScreen> createState() => _FollowUpScreenState();
}

class _FollowUpScreenState extends State<FollowUpScreen> with SingleTickerProviderStateMixin {
  late TabController _tab;

  @override
  void initState() {
    super.initState();
    _tab = TabController(length: 2, vsync: this);
  }

  @override
  void dispose() {
    _tab.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        title: const Text('复诊提醒'),
        bottom: TabBar(
          controller: _tab,
          indicatorColor: Colors.white,
          labelColor: Colors.white,
          unselectedLabelColor: Colors.white70,
          tabs: const [Tab(text: '未就诊'), Tab(text: '已就诊')],
        ),
      ),
      body: TabBarView(controller: _tab, children: const [_UpcomingTab(), _CompletedTab()]),
      floatingActionButton: FloatingActionButton(
        backgroundColor: AppColors.primary,
        foregroundColor: Colors.white,
        tooltip: '新建复诊提醒',
        onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const _NewFollowUpScreen())),
        child: const Icon(Icons.add),
      ),
    );
  }
}

// All buttons on the 未就诊 cards are grey.
ButtonStyle _greyBtn() => OutlinedButton.styleFrom(
      foregroundColor: AppColors.textSecondary,
      side: const BorderSide(color: AppColors.divider),
      padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 4),
      minimumSize: const Size(0, 38),
      textStyle: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600),
    );

// ── 未就诊 tab ─────────────────────────────────────────────────────────────────

class _UpcomingTab extends StatelessWidget {
  const _UpcomingTab();

  Future<void> _markVisited(BuildContext context, UpcomingAppointment u) async {
    // Capture providers/messenger before awaits to avoid using context across async gaps.
    final apptProvider = context.read<AppointmentProvider>();
    final upcomingProvider = context.read<UpcomingAppointmentProvider>();
    final messenger = ScaffoldMessenger.of(context);
    // Auto-create a 就诊记录 with date/hospital/doctor/department pre-filled.
    final appt = Appointment(
      date: u.date,
      hospital: u.hospital,
      doctor: u.doctor,
      department: u.department,
      notes: (u.time != null && u.time!.isNotEmpty) ? '复诊时间 ${u.time}' : '',
      createdAt: DateTime.now(),
    );
    await apptProvider.add(appt);
    if (u.id != null) {
      await upcomingProvider.delete(u.id!);
      try {
        await NotificationService.instance.cancelUpcomingReminders(u.id!);
      } catch (_) {/* notifications unavailable */}
    }
    messenger.showSnackBar(
      const SnackBar(content: Text('已标记就诊，记录已添加到就诊记录'), backgroundColor: AppColors.success, behavior: SnackBarBehavior.floating),
    );
  }

  // 标记未就诊: the user did not attend — keep it in the list (greyed) and cancel
  // its reminders. No 就诊记录 is created.
  Future<void> _markMissed(BuildContext context, UpcomingAppointment u) async {
    if (u.id == null) return;
    final prov = context.read<UpcomingAppointmentProvider>();
    final messenger = ScaffoldMessenger.of(context);
    await prov.update(u.copyWith(missed: true));
    try {
      await NotificationService.instance.cancelUpcomingReminders(u.id!);
    } catch (_) {/* notifications unavailable */}
    messenger.showSnackBar(
      const SnackBar(content: Text('已标记为未就诊'), behavior: SnackBarBehavior.floating),
    );
  }

  Future<void> _delete(BuildContext context, UpcomingAppointment u) async {
    if (u.id == null) return;
    await context.read<UpcomingAppointmentProvider>().delete(u.id!);
    try {
      await NotificationService.instance.cancelUpcomingReminders(u.id!);
    } catch (_) {/* notifications unavailable */}
  }

  @override
  Widget build(BuildContext context) {
    final all = context.watch<UpcomingAppointmentProvider>().items;
    if (all.isEmpty) {
      return const EmptyState(message: '暂无待就诊的复诊计划', icon: Icons.event_available_outlined);
    }
    // Newest appointment date at top, oldest at bottom.
    final items = [...all]..sort((a, b) => b.date.compareTo(a.date));

    return ListView.builder(
      padding: const EdgeInsets.all(16),
      itemCount: items.length,
      itemBuilder: (ctx, i) {
        final u = items[i];
        final missed = u.missed;
        final titleColor = missed ? AppColors.textHint : AppColors.textPrimary;
        final subColor = missed ? AppColors.textHint : AppColors.textSecondary;
        final iconColor = missed ? AppColors.textHint : AppColors.primary;
        final badgeColor = missed ? AppColors.textSecondary : AppColors.accent;
        final hasTime = u.time != null && u.time!.isNotEmpty;
        final dateLabel = hasTime ? '${u.date} ${u.time}' : u.date;
        final info = [u.hospital, u.department, u.doctor].where((s) => s.isNotEmpty).join(' · ');
        // Reminder times shown directly on 未就诊 cards only (not 已就诊 / 已标记未就诊).
        final reminderLabels = missed
            ? const <String>[]
            : NotificationService.reminderLabels(
                date: u.date, time: u.time, options: u.reminderOptions, customReminderTime: u.customReminderTime);
        return Card(
          color: missed ? const Color(0xFFF0F0F0) : null,
          margin: const EdgeInsets.only(bottom: 10),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            // Tap the body to open the detail/edit screen.
            InkWell(
              onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => _UpcomingDetailScreen(upcoming: u))),
              borderRadius: const BorderRadius.vertical(top: Radius.circular(12)),
              child: Padding(
                padding: const EdgeInsets.fromLTRB(14, 14, 14, 8),
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Row(children: [
                    Icon(Icons.event_outlined, color: iconColor, size: 18),
                    const SizedBox(width: 8),
                    Expanded(child: Text(dateLabel, style: TextStyle(fontWeight: FontWeight.w700, fontSize: 15, color: titleColor))),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                      decoration: BoxDecoration(color: badgeColor.withAlpha(30), borderRadius: BorderRadius.circular(12)),
                      child: Text(missed ? '未就诊' : AppDateUtils.relativeDate(u.date), style: TextStyle(fontSize: 12, color: badgeColor, fontWeight: FontWeight.w600)),
                    ),
                    const SizedBox(width: 4),
                    Icon(Icons.chevron_right, size: 18, color: subColor),
                  ]),
                  if (info.isNotEmpty) ...[
                    const SizedBox(height: 6),
                    Text(info, style: TextStyle(color: subColor, fontSize: 13)),
                  ],
                  if (reminderLabels.isNotEmpty) ...[
                    const SizedBox(height: 6),
                    Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      const Icon(Icons.notifications_active_outlined, size: 14, color: AppColors.accent),
                      const SizedBox(width: 4),
                      Expanded(
                        child: Text('提醒：${reminderLabels.join(' | ')}',
                            style: const TextStyle(fontSize: 12, color: AppColors.accent, fontWeight: FontWeight.w600)),
                      ),
                    ]),
                  ],
                ]),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(14, 0, 14, 12),
              child: Row(children: [
                Expanded(child: OutlinedButton(onPressed: missed ? null : () => _markVisited(context, u), style: _greyBtn(), child: const Text('标记已就诊'))),
                const SizedBox(width: 6),
                Expanded(child: OutlinedButton(onPressed: missed ? null : () => _markMissed(context, u), style: _greyBtn(), child: const Text('标记未就诊'))),
                const SizedBox(width: 6),
                Expanded(child: OutlinedButton(onPressed: () => _delete(context, u), style: _greyBtn(), child: const Text('删除'))),
              ]),
            ),
          ]),
        );
      },
    );
  }
}

// ── 未就诊 detail / edit screen ────────────────────────────────────────────────

class _UpcomingDetailScreen extends StatefulWidget {
  final UpcomingAppointment upcoming;
  const _UpcomingDetailScreen({required this.upcoming});

  @override
  State<_UpcomingDetailScreen> createState() => _UpcomingDetailScreenState();
}

class _UpcomingDetailScreenState extends State<_UpcomingDetailScreen> {
  late final TextEditingController _dateCtrl, _timeCtrl, _hospitalCtrl, _deptCtrl, _doctorCtrl, _questionsCtrl;
  late final Set<String> _reminders;
  DateTime? _customReminder; // 自定义提醒时间 (精确到分)

  @override
  void initState() {
    super.initState();
    final u = widget.upcoming;
    _dateCtrl = TextEditingController(text: u.date);
    _timeCtrl = TextEditingController(text: u.time ?? '');
    _hospitalCtrl = TextEditingController(text: u.hospital);
    _deptCtrl = TextEditingController(text: u.department);
    _doctorCtrl = TextEditingController(text: u.doctor);
    _questionsCtrl = TextEditingController(text: u.doctorQuestions);
    _reminders = {...u.reminderOptions};
    _customReminder = (u.customReminderTime != null && u.customReminderTime!.isNotEmpty)
        ? DateTime.tryParse(u.customReminderTime!)
        : null;
  }

  @override
  void dispose() {
    for (final c in [_dateCtrl, _timeCtrl, _hospitalCtrl, _deptCtrl, _doctorCtrl, _questionsCtrl]) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _pickDate() async {
    final init = DateTime.tryParse(_dateCtrl.text) ?? DateTime.now();
    final picked = await showDatePicker(context: context, initialDate: init, firstDate: DateTime(2020), lastDate: DateTime(2030));
    if (picked != null && mounted) setState(() => _dateCtrl.text = _fmtDate(picked));
  }

  Future<void> _pickTime() async {
    final picked = await showTimePicker(context: context, initialTime: TimeOfDay.now());
    if (picked != null && mounted) setState(() => _timeCtrl.text = _fmtTime(picked));
  }

  /// The appointment's own date+time. When no time is set, treats it as the end
  /// of that day so a same-day custom reminder is still allowed.
  DateTime? _apptDateTime() {
    final d = DateTime.tryParse(_dateCtrl.text);
    if (d == null) return null;
    final t = _timeCtrl.text.trim();
    if (t.contains(':')) {
      final tp = t.split(':');
      return DateTime(d.year, d.month, d.day, int.tryParse(tp[0]) ?? 0, int.tryParse(tp[1]) ?? 0);
    }
    return DateTime(d.year, d.month, d.day, 23, 59, 59);
  }

  Future<void> _pickCustomReminder() async {
    final apptDt = _apptDateTime();
    final base = _customReminder ?? DateTime.now();
    final date = await showDatePicker(
      context: context,
      initialDate: base,
      firstDate: DateTime(2020),
      lastDate: DateTime(2030),
      helpText: '选择提醒日期',
    );
    if (date == null || !mounted) return;
    final time = await showTimePicker(
      context: context,
      initialTime: TimeOfDay.fromDateTime(base),
      helpText: '选择提醒时间',
    );
    if (time == null || !mounted) return;
    final picked = DateTime(date.year, date.month, date.day, time.hour, time.minute);
    if (apptDt != null && !picked.isBefore(apptDt)) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('提醒时间必须早于复诊时间')));
      return;
    }
    setState(() => _customReminder = picked);
  }

  String _fmtCustom(DateTime d) =>
      '${_fmtDate(d)} ${d.hour.toString().padLeft(2, '0')}:${d.minute.toString().padLeft(2, '0')}';

  Future<void> _save() async {
    if (_dateCtrl.text.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('请选择日期')));
      return;
    }
    if (_hospitalCtrl.text.trim().isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('请填写医院')));
      return;
    }
    // A custom reminder must fall before the appointment date+time.
    final apptDt = _apptDateTime();
    if (_customReminder != null && apptDt != null && !_customReminder!.isBefore(apptDt)) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('提醒时间必须早于复诊时间')));
      return;
    }
    final prov = context.read<UpcomingAppointmentProvider>();
    final time = _timeCtrl.text.trim();
    final customIso = _customReminder?.toIso8601String();
    debugPrint('[Appt] Custom reminder saved: $customIso (upcomingId=${widget.upcoming.id}, date=${_dateCtrl.text} $time)');

    // Schedule first so the resulting notification ids can be persisted.
    List<int> ids = const [];
    final dt = DateTime.tryParse(_dateCtrl.text);
    if (dt != null && widget.upcoming.id != null) {
      try {
        ids = await NotificationService.instance.scheduleUpcomingReminders(
          upcomingId: widget.upcoming.id!,
          hospital: _hospitalCtrl.text.trim(),
          date: dt,
          options: _reminders.toList(),
          time: time.isNotEmpty ? time : null,
          customReminderTime: customIso,
          doctor: _doctorCtrl.text.trim(),
          department: _deptCtrl.text.trim(),
        );
        debugPrint('[Appt] Scheduled upcoming reminders, ids=$ids');
      } catch (e) {
        debugPrint('[Appt] schedule upcoming reminders FAILED: $e');
      }
    } else {
      debugPrint('[Appt] NOT scheduling: dt=$dt upcomingId=${widget.upcoming.id}');
    }

    final updated = widget.upcoming.copyWith(
      date: _dateCtrl.text,
      time: time.isNotEmpty ? time : '',
      hospital: _hospitalCtrl.text.trim(),
      department: _deptCtrl.text.trim(),
      doctor: _doctorCtrl.text.trim(),
      reminderOptions: _reminders.toList(),
      customReminderTime: customIso,
      clearCustomReminderTime: customIso == null,
      reminderNotificationIds: ids,
      doctorQuestions: _questionsCtrl.text.trim(),
    );
    await prov.update(updated);
    if (mounted) Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(title: const Text('复诊详情')),
      body: ListView(padding: const EdgeInsets.all(20), children: [
        Row(children: [
          Expanded(
            flex: 3,
            child: GestureDetector(onTap: _pickDate, child: AbsorbPointer(child: TextField(controller: _dateCtrl, decoration: const InputDecoration(labelText: '日期 *', suffixIcon: Icon(Icons.calendar_today_outlined))))),
          ),
          const SizedBox(width: 10),
          Expanded(
            flex: 2,
            child: GestureDetector(onTap: _pickTime, child: AbsorbPointer(child: TextField(controller: _timeCtrl, decoration: const InputDecoration(labelText: '时间（可选）', suffixIcon: Icon(Icons.access_time))))),
          ),
        ]),
        const SizedBox(height: 12),
        TextField(controller: _hospitalCtrl, decoration: const InputDecoration(labelText: '医院 *')),
        const SizedBox(height: 12),
        Row(children: [
          Expanded(child: TextField(controller: _deptCtrl, decoration: const InputDecoration(labelText: '科室（可选）'))),
          const SizedBox(width: 10),
          Expanded(child: TextField(controller: _doctorCtrl, decoration: const InputDecoration(labelText: '医生（可选）'))),
        ]),
        const SizedBox(height: 20),
        const Text('复诊提醒', style: TextStyle(fontSize: 14, fontWeight: FontWeight.w600)),
        const SizedBox(height: 4),
        ..._upcomingReminderOptions.map((o) {
          final sel = _reminders.contains(o.$1);
          return CheckboxListTile(
            value: sel,
            onChanged: (v) => setState(() => v == true ? _reminders.add(o.$1) : _reminders.remove(o.$1)),
            title: Text(o.$2, style: const TextStyle(fontSize: 14)),
            activeColor: AppColors.primary,
            controlAffinity: ListTileControlAffinity.leading,
            contentPadding: EdgeInsets.zero,
            dense: true,
          );
        }),
        // 自定义提醒时间 (精确到分) — must be before the appointment date+time.
        CheckboxListTile(
          value: _customReminder != null,
          onChanged: (v) {
            if (v == true) {
              _pickCustomReminder();
            } else {
              setState(() => _customReminder = null);
            }
          },
          title: const Text('自定义提醒时间', style: TextStyle(fontSize: 14)),
          subtitle: _customReminder != null
              ? Text(_fmtCustom(_customReminder!), style: const TextStyle(fontSize: 12, color: AppColors.primary))
              : null,
          secondary: _customReminder != null
              ? TextButton(onPressed: _pickCustomReminder, child: const Text('修改', style: TextStyle(fontSize: 13)))
              : null,
          activeColor: AppColors.primary,
          controlAffinity: ListTileControlAffinity.leading,
          contentPadding: EdgeInsets.zero,
          dense: true,
        ),
        const SizedBox(height: 20),
        TextField(
          controller: _questionsCtrl,
          maxLines: 5,
          minLines: 3,
          keyboardType: TextInputType.multiline,
          decoration: const InputDecoration(
            labelText: '想问医生的 / 复诊备忘录',
            hintText: '记录想问医生的问题、本次复诊想聊的内容...',
            hintMaxLines: 2,
            alignLabelWithHint: true,
            border: OutlineInputBorder(),
          ),
        ),
        const SizedBox(height: 20),
        SaveButton(onPressed: _save),
      ]),
    );
  }
}

// ── 已就诊 tab ─────────────────────────────────────────────────────────────────

class _CompletedTab extends StatelessWidget {
  const _CompletedTab();

  Future<void> _setNext(BuildContext context, Appointment a) async {
    if (a.nextAppointmentSet) return; // one-shot per 就诊记录
    final picked = await pickDateAndOptionalTime(context);
    if (picked == null || !context.mounted) return;
    final (dateStr, timeStr) = picked;
    // Create the new 未就诊 reminder, pre-filled from this record.
    await context.read<UpcomingAppointmentProvider>().add(UpcomingAppointment(
          date: dateStr,
          time: timeStr,
          hospital: a.hospital,
          doctor: a.doctor,
          department: a.department,
          createdAt: DateTime.now(),
        ));
    // Mark the one-shot flag so the button greys out and can't be used again.
    if (a.id != null && context.mounted) {
      await context.read<AppointmentProvider>().update(a.copyWith(nextAppointmentSet: true));
    }
    if (context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('已设置下次复诊：$dateStr${timeStr != null ? ' $timeStr' : ''}'), backgroundColor: AppColors.success, behavior: SnackBarBehavior.floating),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final records = context.watch<AppointmentProvider>().appointments;
    if (records.isEmpty) {
      return const EmptyState(message: '还没有就诊记录', icon: Icons.local_hospital_outlined);
    }
    return ListView.builder(
      padding: const EdgeInsets.all(16),
      itemCount: records.length,
      itemBuilder: (ctx, i) {
        final a = records[i];
        return Card(
          margin: const EdgeInsets.only(bottom: 10),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            // Tap the card to edit the 就诊记录.
            InkWell(
              onTap: () => showAppointmentForm(context, a),
              borderRadius: const BorderRadius.vertical(top: Radius.circular(12)),
              child: Padding(
                padding: const EdgeInsets.fromLTRB(14, 14, 14, 8),
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Row(children: [
                    const Icon(Icons.local_hospital_outlined, color: AppColors.primary, size: 18),
                    const SizedBox(width: 8),
                    Expanded(child: Text(a.hospital.isNotEmpty ? a.hospital : '就诊记录', style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 15))),
                    Text(a.date, style: const TextStyle(fontSize: 12, color: AppColors.textSecondary)),
                    const SizedBox(width: 4),
                    const Icon(Icons.chevron_right, size: 18, color: AppColors.textHint),
                  ]),
                  if (a.doctor.isNotEmpty) ...[
                    const SizedBox(height: 4),
                    Text('${a.department.isNotEmpty ? "${a.department} · " : ""}${a.doctor}', style: const TextStyle(color: AppColors.textSecondary, fontSize: 13)),
                  ],
                  // 诊断 / 处方 / 备注 are always shown ("无" when empty).
                  const SizedBox(height: 6),
                  Text('诊断: ${a.diagnosis.isNotEmpty ? a.diagnosis : '无'}', style: const TextStyle(fontSize: 13)),
                  const SizedBox(height: 4),
                  Text('处方: ${a.prescription.isNotEmpty ? a.prescription : '无'}', style: const TextStyle(fontSize: 13)),
                  const SizedBox(height: 4),
                  Text('备注: ${a.notes.isNotEmpty ? a.notes : '无'}', style: const TextStyle(fontSize: 13)),
                ]),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(14, 0, 14, 12),
              // 设置下次复诊 is a one-shot: once used, the button greys out and is
              // disabled (tracked by the next_appointment_set flag).
              child: SizedBox(
                width: double.infinity,
                child: OutlinedButton.icon(
                  icon: const Icon(Icons.event_repeat_outlined, size: 18),
                  label: Text(a.nextAppointmentSet ? '已设置下次复诊' : '设置下次复诊'),
                  onPressed: a.nextAppointmentSet ? null : () => _setNext(context, a),
                  style: OutlinedButton.styleFrom(
                    foregroundColor: a.nextAppointmentSet ? AppColors.textHint : AppColors.primary,
                    side: BorderSide(color: a.nextAppointmentSet ? AppColors.divider : AppColors.primary),
                  ),
                ),
              ),
            ),
          ]),
        );
      },
    );
  }
}

// ── 新建复诊提醒 screen ─────────────────────────────────────────────────────────
// Same content as the 未就诊 detail screen, but creates a brand-new 未就诊 record.

class _NewFollowUpScreen extends StatefulWidget {
  const _NewFollowUpScreen();

  @override
  State<_NewFollowUpScreen> createState() => _NewFollowUpScreenState();
}

class _NewFollowUpScreenState extends State<_NewFollowUpScreen> {
  final _dateCtrl = TextEditingController();
  final _timeCtrl = TextEditingController();
  final _hospitalCtrl = TextEditingController();
  final _deptCtrl = TextEditingController();
  final _doctorCtrl = TextEditingController();
  final _questionsCtrl = TextEditingController();
  final Set<String> _reminders = {};
  DateTime? _customReminder; // 自定义提醒时间 (精确到分)

  @override
  void dispose() {
    for (final c in [_dateCtrl, _timeCtrl, _hospitalCtrl, _deptCtrl, _doctorCtrl, _questionsCtrl]) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _pickDate() async {
    final init = DateTime.tryParse(_dateCtrl.text) ?? DateTime.now();
    final picked = await showDatePicker(context: context, initialDate: init, firstDate: DateTime(2020), lastDate: DateTime(2030));
    if (picked != null && mounted) setState(() => _dateCtrl.text = _fmtDate(picked));
  }

  Future<void> _pickTime() async {
    final picked = await showTimePicker(context: context, initialTime: TimeOfDay.now());
    if (picked != null && mounted) setState(() => _timeCtrl.text = _fmtTime(picked));
  }

  /// The appointment's own date+time; no time → end of that day so a same-day
  /// custom reminder is still allowed.
  DateTime? _apptDateTime() {
    final d = DateTime.tryParse(_dateCtrl.text);
    if (d == null) return null;
    final t = _timeCtrl.text.trim();
    if (t.contains(':')) {
      final tp = t.split(':');
      return DateTime(d.year, d.month, d.day, int.tryParse(tp[0]) ?? 0, int.tryParse(tp[1]) ?? 0);
    }
    return DateTime(d.year, d.month, d.day, 23, 59, 59);
  }

  Future<void> _pickCustomReminder() async {
    final apptDt = _apptDateTime();
    final base = _customReminder ?? DateTime.now();
    final date = await showDatePicker(context: context, initialDate: base, firstDate: DateTime(2020), lastDate: DateTime(2030), helpText: '选择提醒日期');
    if (date == null || !mounted) return;
    final time = await showTimePicker(context: context, initialTime: TimeOfDay.fromDateTime(base), helpText: '选择提醒时间');
    if (time == null || !mounted) return;
    final picked = DateTime(date.year, date.month, date.day, time.hour, time.minute);
    if (apptDt != null && !picked.isBefore(apptDt)) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('提醒时间必须早于复诊时间')));
      return;
    }
    setState(() => _customReminder = picked);
  }

  String _fmtCustom(DateTime d) =>
      '${_fmtDate(d)} ${d.hour.toString().padLeft(2, '0')}:${d.minute.toString().padLeft(2, '0')}';

  Future<void> _save() async {
    if (_dateCtrl.text.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('请选择日期')));
      return;
    }
    final apptDt = _apptDateTime();
    if (_customReminder != null && apptDt != null && !_customReminder!.isBefore(apptDt)) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('提醒时间必须早于复诊时间')));
      return;
    }
    final prov = context.read<UpcomingAppointmentProvider>();
    final time = _timeCtrl.text.trim();
    final customIso = _customReminder?.toIso8601String();
    final options = _reminders.toList();
    final id = await prov.add(UpcomingAppointment(
      date: _dateCtrl.text,
      time: time.isNotEmpty ? time : null,
      hospital: _hospitalCtrl.text.trim(),
      department: _deptCtrl.text.trim(),
      doctor: _doctorCtrl.text.trim(),
      reminderOptions: options,
      customReminderTime: customIso,
      doctorQuestions: _questionsCtrl.text.trim(),
      createdAt: DateTime.now(),
    ));
    // Schedule the reminders against the new record's id and persist the ids.
    final dt = DateTime.tryParse(_dateCtrl.text);
    if (dt != null && (options.isNotEmpty || customIso != null)) {
      try {
        final ids = await NotificationService.instance.scheduleUpcomingReminders(
          upcomingId: id,
          hospital: _hospitalCtrl.text.trim(),
          date: dt,
          options: options,
          time: time.isNotEmpty ? time : null,
          customReminderTime: customIso,
          doctor: _doctorCtrl.text.trim(),
          department: _deptCtrl.text.trim(),
        );
        if (ids.isNotEmpty) {
          await prov.update(prov.items.firstWhere((u) => u.id == id).copyWith(reminderNotificationIds: ids));
        }
      } catch (_) {/* notifications unavailable */}
    }
    if (mounted) Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(title: const Text('新建复诊提醒')),
      body: ListView(padding: const EdgeInsets.all(20), children: [
        Row(children: [
          Expanded(
            flex: 3,
            child: GestureDetector(onTap: _pickDate, child: AbsorbPointer(child: TextField(controller: _dateCtrl, decoration: const InputDecoration(labelText: '日期 *', suffixIcon: Icon(Icons.calendar_today_outlined))))),
          ),
          const SizedBox(width: 10),
          Expanded(
            flex: 2,
            child: GestureDetector(onTap: _pickTime, child: AbsorbPointer(child: TextField(controller: _timeCtrl, decoration: const InputDecoration(labelText: '时间（可选）', suffixIcon: Icon(Icons.access_time))))),
          ),
        ]),
        const SizedBox(height: 12),
        TextField(controller: _hospitalCtrl, decoration: const InputDecoration(labelText: '医院（可选）')),
        const SizedBox(height: 12),
        Row(children: [
          Expanded(child: TextField(controller: _deptCtrl, decoration: const InputDecoration(labelText: '科室（可选）'))),
          const SizedBox(width: 10),
          Expanded(child: TextField(controller: _doctorCtrl, decoration: const InputDecoration(labelText: '医生（可选）'))),
        ]),
        const SizedBox(height: 20),
        const Text('复诊提醒', style: TextStyle(fontSize: 14, fontWeight: FontWeight.w600)),
        const SizedBox(height: 4),
        ..._upcomingReminderOptions.map((o) {
          final sel = _reminders.contains(o.$1);
          return CheckboxListTile(
            value: sel,
            onChanged: (v) => setState(() => v == true ? _reminders.add(o.$1) : _reminders.remove(o.$1)),
            title: Text(o.$2, style: const TextStyle(fontSize: 14)),
            activeColor: AppColors.primary,
            controlAffinity: ListTileControlAffinity.leading,
            contentPadding: EdgeInsets.zero,
            dense: true,
          );
        }),
        CheckboxListTile(
          value: _customReminder != null,
          onChanged: (v) {
            if (v == true) {
              _pickCustomReminder();
            } else {
              setState(() => _customReminder = null);
            }
          },
          title: const Text('自定义提醒时间', style: TextStyle(fontSize: 14)),
          subtitle: _customReminder != null
              ? Text(_fmtCustom(_customReminder!), style: const TextStyle(fontSize: 12, color: AppColors.primary))
              : null,
          secondary: _customReminder != null
              ? TextButton(onPressed: _pickCustomReminder, child: const Text('修改', style: TextStyle(fontSize: 13)))
              : null,
          activeColor: AppColors.primary,
          controlAffinity: ListTileControlAffinity.leading,
          contentPadding: EdgeInsets.zero,
          dense: true,
        ),
        const SizedBox(height: 20),
        TextField(
          controller: _questionsCtrl,
          maxLines: 5,
          minLines: 3,
          keyboardType: TextInputType.multiline,
          decoration: const InputDecoration(
            labelText: '想问医生的 / 复诊备忘录',
            hintText: '记录想问医生的问题、本次复诊想聊的内容...',
            hintMaxLines: 2,
            alignLabelWithHint: true,
            border: OutlineInputBorder(),
          ),
        ),
        const SizedBox(height: 20),
        SaveButton(onPressed: _save),
      ]),
    );
  }
}
