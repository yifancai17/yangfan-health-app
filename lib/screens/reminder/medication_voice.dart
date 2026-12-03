import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../theme/app_theme.dart';
import '../../services/deepseek_service.dart';
import '../../services/notification_service.dart';
import '../../services/smart_reminder_options.dart';
import '../../providers/medication_provider.dart';
import '../../providers/record_providers.dart';
import '../../models/appointment.dart';
import '../../models/medication.dart';
import '../../models/upcoming_appointment.dart';

Future<void> showMedicationVoiceInput(BuildContext context) {
  return showModalBottomSheet(
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.white,
    shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(20))),
    builder: (_) => const _MedSmartInputSheet(),
  );
}

// 已服用 / 延迟服用 / 提早服用 → status key.
String? _statusKey(String label) {
  switch (label.trim()) {
    case '已服用':
      return 'taken';
    case '延迟服用':
      return 'delayed';
    case '提早服用':
      return 'early';
    default:
      return null;
  }
}

// Every parsed plan carries a `checked` flag (checked by default); only checked
// items are saved on confirm — mirroring the 记录 tab's confirmation dialog.
class _MedPlan {
  final int medId;
  final String scheduledTime;
  final String statusKey;
  final String medName;
  final String statusLabel;
  bool checked = true;
  _MedPlan(this.medId, this.scheduledTime, this.statusKey, this.medName, this.statusLabel);
}

// A 标记已就诊 for an existing 未就诊 appointment.
class _VisitedPlan {
  final UpcomingAppointment appt;
  bool checked = true;
  _VisitedPlan(this.appt);
}

// A change to the date/time (and reminder) of an EXISTING 未就诊 appointment.
class _ApptUpdatePlan {
  final UpcomingAppointment target;
  final String newDate; // yyyy-MM-dd (resolved: new, else existing)
  final String? newTime; // HH:mm (resolved)
  final String? customReminderTime; // ISO datetime, optional
  bool checked = true;
  _ApptUpdatePlan({
    required this.target,
    required this.newDate,
    this.newTime,
    this.customReminderTime,
  });
}

// A brand-new 复诊提醒 parsed from speech ("下周三下午3点去安定医院复诊").
class _NewApptPlan {
  final String date; // yyyy-MM-dd
  final String? time; // HH:mm, optional
  final String hospital;
  final String doctor;
  final String department;
  final List<String> reminderOptions; // NotificationService follow-up keys
  final String? customReminderTime; // ISO datetime, optional
  bool checked = true;
  _NewApptPlan({
    required this.date,
    this.time,
    required this.hospital,
    required this.doctor,
    required this.department,
    required this.reminderOptions,
    this.customReminderTime,
  });
}

// A stop/adjust change to an existing medication.
class _MedChangePlan {
  final String action; // delete|update
  final String medName;
  final String? changeType; // increase|decrease|null
  final num? changeAmount;
  final String newDosage;
  final String newUnit;
  final List<String> newTimes;
  bool checked = true;
  _MedChangePlan({
    required this.action,
    required this.medName,
    this.changeType,
    this.changeAmount,
    this.newDosage = '',
    this.newUnit = '',
    this.newTimes = const [],
  });
}

enum _Phase { input, parsing, confirm, error }

class _MedSmartInputSheet extends StatefulWidget {
  const _MedSmartInputSheet();

  @override
  State<_MedSmartInputSheet> createState() => _MedSmartInputSheetState();
}

class _MedSmartInputSheetState extends State<_MedSmartInputSheet> {
  final _ctrl = TextEditingController();
  _Phase _phase = _Phase.input;
  String _error = '';
  bool _saving = false;
  List<_MedPlan> _plans = [];
  List<_VisitedPlan> _apptPlans = [];
  List<_NewApptPlan> _newAppts = [];
  List<_ApptUpdatePlan> _apptUpdates = [];
  List<_MedChangePlan> _medChanges = [];
  String _summary = '';

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  List<TodayMedItem> _pending(BuildContext context) =>
      context.read<MedicationProvider>().todayMedItems().where((m) => m.status == 'pending').toList();

  // All not-yet-attended (未就诊) appointments — used for 标记已就诊 and 修改复诊时间.
  List<UpcomingAppointment> _upcomingAppointments(BuildContext context) {
    return context.read<UpcomingAppointmentProvider>().items.where((a) => !a.missed).toList();
  }

  String _medListText(List<TodayMedItem> pending) {
    final byMed = <int, List<TodayMedItem>>{};
    for (final it in pending) {
      if (it.medication.id == null) continue;
      byMed.putIfAbsent(it.medication.id!, () => []).add(it);
    }
    if (byMed.isEmpty) return '（今天没有待服用的药品）';
    return byMed.values.map((items) {
      final m = items.first.medication;
      final type = m.medicationType == 'prescription' ? '处方药' : '补剂';
      final times = (items.map((e) => e.scheduledTime).toList()..sort()).join('、');
      return '- ${m.name}（$type，服药时间 $times）';
    }).join('\n');
  }

  String _apptListText(List<UpcomingAppointment> appts) {
    if (appts.isEmpty) return '（暂无待就诊的复诊安排）';
    return appts.map((a) {
      final when = a.time != null && a.time!.isNotEmpty ? '${a.date} ${a.time}' : a.date;
      final doctor = a.doctor.isNotEmpty ? '，医生：${a.doctor}' : '';
      return '- id ${a.id}：${a.hospital.isEmpty ? "复诊" : a.hospital}（$when）$doctor';
    }).join('\n');
  }

  Future<void> _parse() async {
    final text = _ctrl.text.trim();
    if (text.isEmpty) {
      setState(() {
        _phase = _Phase.error;
        _error = '请输入要记录的内容';
      });
      return;
    }
    final pending = _pending(context);
    final upcoming = _upcomingAppointments(context);
    FocusScope.of(context).unfocus();
    setState(() => _phase = _Phase.parsing);
    try {
      final parsed = await DeepSeekService().parseMedicationStatus(text, _medListText(pending), _apptListText(upcoming));
      final updates = (parsed['updates'] as List?) ?? const [];
      final visited = (parsed['appointments_visited'] as List?) ?? const [];
      final newAppts = (parsed['new_appointments'] as List?) ?? const [];
      final apptUpdatesRaw = (parsed['appointment_updates'] as List?) ?? const [];
      final medChanges = (parsed['medication_changes'] as List?) ?? const [];
      final plans = _buildPlans(updates, pending);
      final apptPlans = _buildApptPlans(visited, upcoming);
      final newApptPlans = _buildNewAppts(newAppts);
      final apptUpdatePlans = _buildApptUpdates(apptUpdatesRaw, upcoming);
      final medChangePlans = _buildMedChanges(medChanges);
      if (plans.isEmpty && apptPlans.isEmpty && newApptPlans.isEmpty && apptUpdatePlans.isEmpty && medChangePlans.isEmpty) {
        setState(() {
          _phase = _Phase.error;
          _error = '未能识别到用药或复诊信息，请换种说法再试';
        });
        return;
      }
      setState(() {
        _plans = plans;
        _apptPlans = apptPlans;
        _newAppts = newApptPlans;
        _apptUpdates = apptUpdatePlans;
        _medChanges = medChangePlans;
        _summary = parsed['summary']?.toString() ?? '';
        _phase = _Phase.confirm;
      });
    } catch (_) {
      setState(() {
        _phase = _Phase.error;
        _error = '未能识别到用药或复诊信息，请换种说法再试';
      });
    }
  }

  List<_MedPlan> _buildPlans(List updates, List<TodayMedItem> pending) {
    final plans = <_MedPlan>[];
    final seen = <String>{};
    for (final u in updates) {
      if (u is! Map) continue;
      final name = u['medication_name']?.toString().trim() ?? '';
      final statusKey = _statusKey(u['status']?.toString() ?? '');
      if (name.isEmpty || statusKey == null) continue;
      var matches = pending.where((it) => it.medication.name == name).toList();
      if (matches.isEmpty) {
        matches = pending.where((it) => it.medication.name.contains(name) || name.contains(it.medication.name)).toList();
      }
      for (final it in matches) {
        final key = '${it.medication.id}_${it.scheduledTime}';
        if (seen.add(key)) {
          plans.add(_MedPlan(it.medication.id!, it.scheduledTime, statusKey, it.medication.name, _label(statusKey)));
        }
      }
    }
    return plans;
  }

  List<_VisitedPlan> _buildApptPlans(List visited, List<UpcomingAppointment> upcoming) {
    final result = <_VisitedPlan>[];
    final seen = <int>{};
    for (final v in visited) {
      if (v is! Map) continue;
      final idStr = v['appointment_id']?.toString() ?? '';
      final hosp = v['hospital']?.toString().trim() ?? '';
      final id = int.tryParse(idStr);
      UpcomingAppointment? match;
      if (id != null) {
        for (final a in upcoming) {
          if (a.id == id) {
            match = a;
            break;
          }
        }
      }
      if (match == null && hosp.isNotEmpty) {
        for (final a in upcoming) {
          if (a.hospital.isNotEmpty && (a.hospital.contains(hosp) || hosp.contains(a.hospital))) {
            match = a;
            break;
          }
        }
      }
      if (match == null && upcoming.length == 1) match = upcoming.first;
      if (match != null && match.id != null && seen.add(match.id!)) result.add(_VisitedPlan(match));
    }
    return result;
  }

  List<_NewApptPlan> _buildNewAppts(List list) {
    final result = <_NewApptPlan>[];
    for (final a in list) {
      if (a is! Map) continue;
      final date = (a['date'] ?? '').toString().trim();
      if (date.isEmpty || DateTime.tryParse(date) == null) continue;
      final time = (a['time'] ?? '').toString().trim();
      final crtRaw = (a['custom_reminder_time'] ?? '').toString().trim();
      final crt = crtRaw.isNotEmpty ? DateTime.tryParse(crtRaw) : null;
      var options = reminderKeysFromPhrases(_strList(a['reminder_options']));
      // Only fall back to the default presets when no reminder at all was given.
      if (options.isEmpty && crt == null) {
        options = const [NotificationService.followUpPrevDay12, NotificationService.followUpMorning9];
      }
      result.add(_NewApptPlan(
        date: date,
        time: time.isNotEmpty ? time : null,
        hospital: (a['hospital'] ?? '').toString().trim(),
        doctor: (a['doctor'] ?? '').toString().trim(),
        department: (a['department'] ?? '').toString().trim(),
        reminderOptions: options,
        customReminderTime: crt?.toIso8601String(),
      ));
    }
    return result;
  }

  List<_ApptUpdatePlan> _buildApptUpdates(List list, List<UpcomingAppointment> upcoming) {
    final result = <_ApptUpdatePlan>[];
    final seen = <int>{};
    for (final u in list) {
      if (u is! Map) continue;
      final id = int.tryParse((u['appointment_id'] ?? '').toString());
      UpcomingAppointment? match;
      if (id != null) {
        for (final a in upcoming) {
          if (a.id == id) {
            match = a;
            break;
          }
        }
      }
      // Fall back to the sole upcoming appointment when the id wasn't resolved.
      if (match == null && upcoming.length == 1) match = upcoming.first;
      if (match == null || match.id == null || !seen.add(match.id!)) continue;
      final newDate = (u['new_date'] ?? '').toString().trim();
      final newTime = (u['new_time'] ?? '').toString().trim();
      final crtRaw = (u['custom_reminder_time'] ?? '').toString().trim();
      final crt = crtRaw.isNotEmpty ? DateTime.tryParse(crtRaw) : null;
      final resolvedDate = (newDate.isNotEmpty && DateTime.tryParse(newDate) != null) ? newDate : match.date;
      result.add(_ApptUpdatePlan(
        target: match,
        newDate: resolvedDate,
        newTime: newTime.isNotEmpty ? newTime : match.time,
        customReminderTime: crt?.toIso8601String(),
      ));
    }
    return result;
  }

  List<_MedChangePlan> _buildMedChanges(List list) {
    final result = <_MedChangePlan>[];
    for (final c in list) {
      if (c is! Map) continue;
      final action = (c['action'] ?? '').toString().trim();
      final name = (c['medication_name'] ?? '').toString().trim();
      if ((action != 'delete' && action != 'update') || name.isEmpty) continue;
      final ct = (c['change_type'] ?? '').toString().trim();
      result.add(_MedChangePlan(
        action: action,
        medName: name,
        changeType: (ct == 'increase' || ct == 'decrease') ? ct : null,
        changeAmount: _numOf(c['change_amount']),
        newDosage: (c['new_dosage'] ?? '').toString().trim(),
        newUnit: (c['new_unit'] ?? '').toString().trim(),
        newTimes: _strList(c['new_times']).where((t) => RegExp(r'^\d{1,2}:\d{2}$').hasMatch(t)).toList(),
      ));
    }
    return result;
  }

  String _label(String key) => key == 'taken' ? '已服用' : key == 'delayed' ? '延迟服用' : '提早服用';

  Future<void> _confirm() async {
    setState(() => _saving = true);
    final messenger = ScaffoldMessenger.of(context);
    final prov = context.read<MedicationProvider>();
    final apptProv = context.read<AppointmentProvider>();
    final upProv = context.read<UpcomingAppointmentProvider>();
    final now = DateTime.now();

    // Only checked items are saved/applied.
    final plans = _plans.where((p) => p.checked).toList();
    final apptPlans = _apptPlans.where((a) => a.checked).toList();
    final newAppts = _newAppts.where((a) => a.checked).toList();
    final apptUpdates = _apptUpdates.where((p) => p.checked).toList();
    final medChanges = _medChanges.where((c) => c.checked).toList();

    for (final p in plans) {
      await prov.setMedicationStatus(medicationId: p.medId, scheduledTime: p.scheduledTime, status: p.statusKey);
    }
    for (final v in apptPlans) {
      final a = v.appt;
      await apptProv.add(Appointment(
        date: a.date,
        hospital: a.hospital,
        doctor: a.doctor,
        notes: a.time != null ? '复诊时间 ${a.time}' : '',
        createdAt: now,
      ));
      if (a.id != null) await upProv.delete(a.id!);
    }
    for (final a in newAppts) {
      await _saveNewAppt(upProv, a, now);
    }
    for (final p in apptUpdates) {
      await _applyApptUpdate(upProv, p);
    }
    for (final c in medChanges) {
      await _applyMedChange(prov, c);
    }

    if (!mounted) return;
    final total = plans.length + apptPlans.length + newAppts.length + apptUpdates.length + medChanges.length;
    Navigator.pop(context);
    messenger.showSnackBar(SnackBar(
      content: Text('已记录 $total 条内容'),
      backgroundColor: AppColors.success,
      behavior: SnackBarBehavior.floating,
    ));
  }

  // Creates a 未就诊 record carrying all appointment details + reminders, then
  // schedules its alarms (mirrors the 记录 tab's appointment-reminder save).
  Future<void> _saveNewAppt(UpcomingAppointmentProvider upProv, _NewApptPlan a, DateTime now) async {
    final upId = await upProv.add(UpcomingAppointment(
      date: a.date,
      time: a.time,
      hospital: a.hospital,
      doctor: a.doctor,
      department: a.department,
      reminderOptions: a.reminderOptions,
      customReminderTime: a.customReminderTime,
      createdAt: now,
    ));
    final dt = DateTime.tryParse(a.date);
    if (dt == null) return;
    try {
      final ids = await NotificationService.instance.scheduleUpcomingReminders(
        upcomingId: upId,
        hospital: a.hospital,
        date: dt,
        options: a.reminderOptions,
        time: a.time,
        customReminderTime: a.customReminderTime,
        doctor: a.doctor,
        department: a.department,
      );
      if (ids.isNotEmpty) {
        await upProv.update(upProv.items.firstWhere((u) => u.id == upId).copyWith(reminderNotificationIds: ids));
      }
    } catch (_) {/* notifications unavailable */}
  }

  // Updates an existing 未就诊 appointment's date/time + custom reminder, then
  // reschedules its alarms.
  Future<void> _applyApptUpdate(UpcomingAppointmentProvider upProv, _ApptUpdatePlan p) async {
    final u = p.target;
    if (u.id == null) return;
    await upProv.update(u.copyWith(
      date: p.newDate,
      time: p.newTime,
      customReminderTime: p.customReminderTime,
      clearCustomReminderTime: p.customReminderTime == null,
    ));
    final dt = DateTime.tryParse(p.newDate);
    if (dt == null) return;
    try {
      final ids = await NotificationService.instance.scheduleUpcomingReminders(
        upcomingId: u.id!,
        hospital: u.hospital,
        date: dt,
        options: u.reminderOptions,
        time: p.newTime,
        customReminderTime: p.customReminderTime,
        doctor: u.doctor,
        department: u.department,
      );
      if (ids.isNotEmpty) {
        await upProv.update(upProv.items.firstWhere((x) => x.id == u.id).copyWith(reminderNotificationIds: ids));
      }
    } catch (_) {/* notifications unavailable */}
  }

  // Applies a stop/adjust change to an existing medication.
  Future<void> _applyMedChange(MedicationProvider prov, _MedChangePlan c) async {
    final med = _findMed(prov, c.medName);
    if (med == null || med.id == null) return;
    if (c.action == 'delete') {
      await prov.deleteMedication(med.id!);
      return;
    }
    // Explicit new_dosage wins; otherwise apply a relative increase/decrease to
    // the current numeric dosage; otherwise keep the dosage unchanged.
    String dosage;
    if (c.newDosage.isNotEmpty) {
      dosage = c.newDosage;
    } else if (c.changeAmount != null && c.changeType != null) {
      final current = double.tryParse(med.dosage) ?? 0;
      var next = current + (c.changeType == 'increase' ? c.changeAmount! : -c.changeAmount!);
      if (next < 0) next = 0;
      dosage = _numStr(next);
    } else {
      dosage = med.dosage;
    }
    final unit = c.newUnit.isNotEmpty ? c.newUnit : med.unit;
    final sched = prov.schedulesFor(med.id!);
    final times = c.newTimes.isNotEmpty ? c.newTimes : sched.map((s) => s.scheduledTime).toList();
    final offset = sched.isEmpty ? 0 : sched.first.reminderOffsetMinutes;
    await prov.updateMedication(
      Medication(id: med.id, name: med.name, dosage: dosage, unit: unit, notes: med.notes, medicationType: med.medicationType, createdAt: med.createdAt),
      times,
      reminderOffsetMinutes: offset,
    );
  }

  // ── UI ──────────────────────────────────────────────────────────────────────

  @override
  Widget build(BuildContext context) {
    final mq = MediaQuery.of(context);
    // The buttons must always clear the keyboard AND the system navigation bar.
    // A modal bottom sheet can zero out both `padding.bottom` and `viewPadding`
    // in its own MediaQuery, so read the nav-bar inset from the root view (which
    // the modal route cannot strip). When the keyboard is open it already covers
    // the nav-bar area, so the larger of the two is enough.
    final navBar = MediaQueryData.fromView(View.of(context)).viewPadding.bottom;
    final bottomGap = (mq.viewInsets.bottom > navBar ? mq.viewInsets.bottom : navBar) + 16;
    return Padding(
      padding: EdgeInsets.fromLTRB(20, 16, 20, bottomGap),
      child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Center(child: Container(width: 40, height: 4, margin: const EdgeInsets.only(bottom: 16), decoration: BoxDecoration(color: AppColors.divider, borderRadius: BorderRadius.circular(2)))),
        switch (_phase) {
          _Phase.input => _buildInput(),
          _Phase.parsing => _buildParsing(),
          _Phase.confirm => _buildConfirm(),
          _Phase.error => _buildError(),
        },
      ]),
    );
  }

  Widget _buildInput() {
    return Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
      Row(children: const [
        Icon(Icons.auto_awesome, color: AppColors.primary, size: 20),
        SizedBox(width: 8),
        Text('智能记录', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700)),
      ]),
      const SizedBox(height: 12),
      TextField(
        controller: _ctrl,
        autofocus: true,
        minLines: 3,
        maxLines: 5,
        keyboardType: TextInputType.multiline,
        decoration: const InputDecoration(
          hintText: '用自己的话描述，例如：补剂都按时吃了；下周三下午3点去安定医院复诊，12:30提醒我',
          hintMaxLines: 3,
          border: OutlineInputBorder(),
        ),
      ),
      const SizedBox(height: 8),
      const Text('支持键盘语音输入（搜狗 / 讯飞等）', style: TextStyle(fontSize: 12, color: AppColors.textSecondary)),
      const SizedBox(height: 16),
      Row(children: [
        Expanded(child: OutlinedButton(onPressed: () => Navigator.pop(context), child: const Text('取消'))),
        const SizedBox(width: 12),
        Expanded(child: ElevatedButton(onPressed: _parse, child: const Text('确认'))),
      ]),
    ]);
  }

  Widget _buildParsing() {
    return const Padding(
      padding: EdgeInsets.symmetric(vertical: 28),
      child: Column(mainAxisSize: MainAxisSize.min, children: [
        CircularProgressIndicator(color: AppColors.primary),
        SizedBox(height: 16),
        Text('AI 正在识别…', style: TextStyle(color: AppColors.textSecondary)),
      ]),
    );
  }

  // A confirmation card with a leading checkbox (checked by default). Unchecked
  // items are not saved — mirrors the 记录 tab confirmation dialog.
  Widget _checkableCard({required bool checked, required ValueChanged<bool> onToggle, required Widget tile}) {
    return Card(
      margin: const EdgeInsets.only(bottom: 8),
      child: Row(children: [
        Checkbox(
          value: checked,
          activeColor: AppColors.primary,
          onChanged: (v) => onToggle(v ?? false),
        ),
        Expanded(child: tile),
      ]),
    );
  }

  Widget _buildConfirm() {
    final anyChecked = _plans.any((p) => p.checked) ||
        _apptPlans.any((a) => a.checked) ||
        _newAppts.any((a) => a.checked) ||
        _apptUpdates.any((p) => p.checked) ||
        _medChanges.any((c) => c.checked);
    return Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
      const Text('确认以下记录？', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700)),
      if (_summary.isNotEmpty) ...[
        const SizedBox(height: 4),
        Text(_summary, style: const TextStyle(fontSize: 12, color: AppColors.textSecondary)),
      ],
      const SizedBox(height: 12),
      Flexible(
        child: SingleChildScrollView(
          child: Column(
            children: [
              ..._plans.map((p) => _checkableCard(
                checked: p.checked,
                onToggle: (v) => setState(() => p.checked = v),
                tile: ListTile(
                  dense: true,
                  leading: const Icon(Icons.medication_outlined, color: AppColors.primary, size: 22),
                  title: Text(p.medName, style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 14)),
                  subtitle: Text('预定时间 ${p.scheduledTime}', style: const TextStyle(fontSize: 12)),
                  trailing: Text(p.statusLabel, style: const TextStyle(color: AppColors.primary, fontWeight: FontWeight.w600, fontSize: 13)),
                ),
              )),
              ..._apptPlans.map((v) {
                final a = v.appt;
                return _checkableCard(
                  checked: v.checked,
                  onToggle: (val) => setState(() => v.checked = val),
                  tile: ListTile(
                    dense: true,
                    leading: const Icon(Icons.local_hospital_outlined, color: AppColors.primary, size: 22),
                    title: Text(a.hospital.isEmpty ? '复诊' : a.hospital, style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 14)),
                    subtitle: Text('${a.date}${a.doctor.isNotEmpty ? ' · ${a.doctor}' : ''}', style: const TextStyle(fontSize: 12)),
                    trailing: const Text('已就诊', style: TextStyle(color: AppColors.primary, fontWeight: FontWeight.w600, fontSize: 13)),
                  ),
                );
              }),
              ..._newAppts.map((a) => _checkableCard(
                checked: a.checked,
                onToggle: (v) => setState(() => a.checked = v),
                tile: ListTile(
                  dense: true,
                  leading: const Icon(Icons.notifications_active_outlined, color: AppColors.primary, size: 22),
                  title: Text(a.hospital.isEmpty ? '复诊提醒' : a.hospital, style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 14)),
                  subtitle: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(_newApptSubtitle(a), style: const TextStyle(fontSize: 12)),
                      if (_newApptReminderInvalid(a))
                        const Text('提醒时间须早于复诊时间', style: TextStyle(fontSize: 12, color: AppColors.error, fontWeight: FontWeight.w600)),
                    ],
                  ),
                  trailing: const Text('新建', style: TextStyle(color: AppColors.primary, fontWeight: FontWeight.w600, fontSize: 13)),
                ),
              )),
              ..._apptUpdates.map((p) => _checkableCard(
                checked: p.checked,
                onToggle: (v) => setState(() => p.checked = v),
                tile: ListTile(
                  dense: true,
                  leading: const Icon(Icons.edit_calendar_outlined, color: AppColors.primary, size: 22),
                  title: const Text('修改复诊时间', style: TextStyle(fontWeight: FontWeight.w600, fontSize: 14)),
                  subtitle: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(_apptUpdateSubtitle(p), style: const TextStyle(fontSize: 12)),
                      if (_apptUpdateReminderInvalid(p))
                        const Text('提醒时间须早于复诊时间', style: TextStyle(fontSize: 12, color: AppColors.error, fontWeight: FontWeight.w600)),
                    ],
                  ),
                  trailing: const Text('修改', style: TextStyle(color: AppColors.primary, fontWeight: FontWeight.w600, fontSize: 13)),
                ),
              )),
              ..._medChanges.map((c) => _checkableCard(
                checked: c.checked,
                onToggle: (v) => setState(() => c.checked = v),
                tile: ListTile(
                  dense: true,
                  leading: Icon(c.action == 'delete' ? Icons.delete_outline : Icons.edit_outlined,
                      color: c.action == 'delete' ? AppColors.error : AppColors.primary, size: 22),
                  title: Text(c.medName, style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 14)),
                  subtitle: Text(_medChangeSubtitle(c), style: const TextStyle(fontSize: 12)),
                  trailing: Text(c.action == 'delete' ? '停药' : '调整',
                      style: TextStyle(color: c.action == 'delete' ? AppColors.error : AppColors.primary, fontWeight: FontWeight.w600, fontSize: 13)),
                ),
              )),
            ],
          ),
        ),
      ),
      const SizedBox(height: 16),
      Row(children: [
        Expanded(child: OutlinedButton(onPressed: _saving ? null : () => Navigator.pop(context), child: const Text('取消'))),
        const SizedBox(width: 12),
        Expanded(
          child: ElevatedButton(
            onPressed: (_saving || !anyChecked || _hasInvalidReminder) ? null : _confirm,
            child: _saving
                ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                : const Text('确认保存'),
          ),
        ),
      ]),
    ]);
  }

  Widget _buildError() {
    return Column(mainAxisSize: MainAxisSize.min, children: [
      const Icon(Icons.error_outline, color: AppColors.warning, size: 40),
      const SizedBox(height: 12),
      Text(_error, textAlign: TextAlign.center, style: const TextStyle(fontSize: 14, color: AppColors.textPrimary)),
      const SizedBox(height: 20),
      Row(children: [
        Expanded(child: OutlinedButton(onPressed: () => Navigator.pop(context), child: const Text('关闭'))),
        const SizedBox(width: 12),
        Expanded(child: ElevatedButton(onPressed: () => setState(() => _phase = _Phase.input), child: const Text('重新录入'))),
      ]),
    ]);
  }

  // "日期 2026-06-10 周三 15:00" plus a "提醒 …" line when a reminder is set.
  String _newApptSubtitle(_NewApptPlan a) {
    final lines = <String>['日期 ${_fmtApptDate(a.date, a.time)}'];
    final r = _reminderSummary(a);
    if (r.isNotEmpty) lines.add('提醒 $r');
    return lines.join('\n');
  }

  String _fmtApptDate(String date, String? time) {
    final d = DateTime.tryParse(date);
    if (d == null) return date;
    const wd = ['周一', '周二', '周三', '周四', '周五', '周六', '周日'];
    final w = wd[(d.weekday - 1) % 7];
    return '$date $w${(time != null && time.isNotEmpty) ? ' $time' : ''}';
  }

  String _reminderSummary(_NewApptPlan a) {
    // Custom time → exact date+time "6月9日 12:30"; presets → fixed labels.
    final crt = a.customReminderTime;
    if (crt != null) {
      final dt = DateTime.tryParse(crt);
      if (dt != null) {
        return '${dt.month}月${dt.day}日 ${dt.hour.toString().padLeft(2, '0')}:${dt.minute.toString().padLeft(2, '0')}';
      }
    }
    return a.reminderOptions.map((o) {
      switch (o) {
        case NotificationService.followUpPrevDay12:
          return '提前一天';
        case NotificationService.followUpMorning9:
          return '当日上午9:00';
        case NotificationService.followUpNoon12:
          return '当日中午12:00';
        default:
          return '';
      }
    }).where((s) => s.isNotEmpty).join('、');
  }

  // The appointment's own date+time (defaults to end of day when no time given).
  DateTime? _apptDateTime(_NewApptPlan a) {
    final d = DateTime.tryParse(a.date);
    if (d == null) return null;
    final t = a.time;
    if (t != null && t.contains(':')) {
      final tp = t.split(':');
      return DateTime(d.year, d.month, d.day, int.tryParse(tp[0]) ?? 0, int.tryParse(tp[1]) ?? 0);
    }
    return DateTime(d.year, d.month, d.day, 23, 59, 59);
  }

  /// True when a parsed custom reminder is not strictly before the appointment.
  bool _newApptReminderInvalid(_NewApptPlan a) {
    final crt = a.customReminderTime;
    if (crt == null) return false;
    final r = DateTime.tryParse(crt);
    final appt = _apptDateTime(a);
    return r != null && appt != null && !r.isBefore(appt);
  }

  // Only a checked appointment with an invalid reminder blocks saving — an
  // unchecked one won't be saved, so it shouldn't gate the button.
  bool get _hasInvalidReminder =>
      _newAppts.any((a) => a.checked && _newApptReminderInvalid(a)) ||
      _apptUpdates.any((p) => p.checked && _apptUpdateReminderInvalid(p));

  // "时间：2026-07-07 15:00" plus a "提醒：7月7日 12:30" line when a reminder is set.
  String _apptUpdateSubtitle(_ApptUpdatePlan p) {
    final lines = <String>['时间：${p.newDate}${(p.newTime != null && p.newTime!.isNotEmpty) ? ' ${p.newTime}' : ''}'];
    final crt = p.customReminderTime;
    if (crt != null) {
      final dt = DateTime.tryParse(crt);
      if (dt != null) {
        lines.add('提醒：${dt.month}月${dt.day}日 ${dt.hour.toString().padLeft(2, '0')}:${dt.minute.toString().padLeft(2, '0')}');
      }
    }
    return lines.join('\n');
  }

  DateTime? _apptUpdateDateTime(_ApptUpdatePlan p) {
    final d = DateTime.tryParse(p.newDate);
    if (d == null) return null;
    final t = p.newTime;
    if (t != null && t.contains(':')) {
      final tp = t.split(':');
      return DateTime(d.year, d.month, d.day, int.tryParse(tp[0]) ?? 0, int.tryParse(tp[1]) ?? 0);
    }
    return DateTime(d.year, d.month, d.day, 23, 59, 59);
  }

  bool _apptUpdateReminderInvalid(_ApptUpdatePlan p) {
    final crt = p.customReminderTime;
    if (crt == null) return false;
    final r = DateTime.tryParse(crt);
    final appt = _apptUpdateDateTime(p);
    return r != null && appt != null && !r.isBefore(appt);
  }

  String _medChangeSubtitle(_MedChangePlan c) {
    if (c.action == 'delete') return '停止服用';
    final parts = <String>[];
    if (c.changeAmount != null && c.changeType != null) {
      parts.add('剂量${c.changeType == 'increase' ? '+' : '-'}${_numStr(c.changeAmount!)}片');
    }
    if (c.newDosage.isNotEmpty) parts.add('${c.newDosage}${c.newUnit}');
    if (c.newTimes.isNotEmpty) parts.add('每天${c.newTimes.join('、')}');
    return parts.isEmpty ? '调整用药' : parts.join('，');
  }

  Medication? _findMed(MedicationProvider prov, String name) {
    if (name.trim().isEmpty) return null;
    for (final m in prov.medications) {
      if (m.name == name) return m;
    }
    for (final m in prov.medications) {
      if (m.name.contains(name) || name.contains(m.name)) return m;
    }
    return null;
  }
}

// Formats a number without a trailing ".0" (2.0 → "2", 2.5 → "2.5").
String _numStr(num n) => n == n.roundToDouble() ? n.toInt().toString() : n.toString();

num? _numOf(dynamic v) {
  if (v is num) return v;
  if (v is String) return num.tryParse(v.trim());
  return null;
}

List<String> _strList(dynamic v) {
  if (v is List) return v.map((e) => e.toString()).toList();
  if (v is String && v.trim().isNotEmpty) {
    return v.split(RegExp(r'[、,，;；]')).map((e) => e.trim()).where((e) => e.isNotEmpty).toList();
  }
  return [];
}
