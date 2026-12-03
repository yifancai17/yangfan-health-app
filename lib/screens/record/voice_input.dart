import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../theme/app_theme.dart';
import '../../services/deepseek_service.dart';
import '../../services/notification_service.dart';
import '../../services/smart_reminder_options.dart';
import '../../providers/mood_provider.dart';
import '../../providers/sleep_provider.dart';
import '../../providers/record_providers.dart';
import '../../providers/medication_provider.dart';
import '../../models/mood_record.dart';
import '../../models/sleep_record.dart';
import '../../models/exercise_record.dart';
import '../../models/dream_record.dart';
import '../../models/emotion_event.dart';
import '../../models/social_activity.dart';
import '../../models/cognition_record.dart';
import '../../models/focus_record.dart';
import '../../models/mania_record.dart';
import '../../models/hallucination_record.dart';
import '../../models/compulsive_record.dart';
import '../../models/medication.dart';
import '../../models/upcoming_appointment.dart';
import '../../models/appointment.dart';

Future<void> showVoiceInput(BuildContext context) {
  return showModalBottomSheet(
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.white,
    shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(20))),
    builder: (_) => const _SmartInputSheet(),
  );
}

const _typeLabels = {
  'sleep': '睡眠记录',
  'mood': '情绪记录',
  'exercise': '运动记录',
  'dream': '梦境记录',
  'emotion_event': '情绪事件',
  'social': '社交活动',
  'outdoor': '出游活动',
  'cognition': '认知功能',
  'focus': '专注力记录',
  'mania': '躁狂状态',
  'hallucination': '幻觉记录',
  'compulsive_behavior': '强迫行为',
  'obsessive_thought': '强迫思维',
  'medication': '用药提醒',
  'appointment': '复诊提醒',
  'visit_update': '修改就诊记录',
};

// Field key → Chinese label for the editable confirmation card.
const _fieldLabels = {
  'date': '日期',
  'sleep_time': '入睡时间',
  'wake_time': '起床时间',
  'duration_minutes': '时长(分钟)',
  'quality_score': '睡眠质量',
  'score': '评分',
  'tags': '情绪标签',
  'notes': '备注',
  'type': '类型',
  'content': '内容',
  'emotion_tag': '梦境情绪',
  'event_types': '事件类型',
  'intensity': '强度',
  'coping_methods': '应对方式',
  'activity_types': '活动类型',
  'people_count': '人数',
  'mood_score': '心情评分',
  'destination': '目的地',
  'companion': '同行人',
  'focus_score': '专注评分',
  'task_completion': '任务完成',
  'distraction_count': '分心次数',
  'energy_score': '精力评分',
  'euphoria_score': '愉悦评分',
  'sleep_reduction': '睡眠减少',
  'racing_thoughts': '思维奔逸',
  'impulsive_behavior': '冲动行为',
  'severity': '严重程度',
  'distress_level': '困扰程度',
  'types': '类型',
  'name': '名称',
  'dosage': '剂量',
  'unit': '单位',
  'times': '服药时间',
  'time': '时间',
  'hospital': '医院',
  'doctor': '医生',
  'department': '科室',
  'diagnosis': '诊断',
  'prescription': '处方',
  'next_appointment_date': '下次复诊',
  'reminder_options': '提醒',
  'new_dosage': '剂量',
  'new_unit': '单位',
  'new_times': '服药时间',
};

String _fieldLabel(String key) => _fieldLabels[key] ?? key;

// One editable field within a parsed card.
class _EditField {
  final String key;
  final String label;
  final TextEditingController controller;
  _EditField(this.key, dynamic value)
      : label = _fieldLabel(key),
        controller = TextEditingController(text: value is List ? value.join('、') : (value?.toString() ?? ''));
}

// A parsed record / reminder / medication-change, individually checkable.
class _EditItem {
  final String? type;
  final bool isReminder;
  final String? medAction; // delete|update_dosage|update_schedule (medication change)
  final String medName; // resolved medication name for a med change
  final String? medChangeType; // increase|decrease|null (relative dosage change)
  final num? medChangeAmount; // amount to add/subtract (片/粒)
  final bool isVisitUpdate; // updates today's 就诊记录 (诊断/处方)
  final String visitDate; // visit date for a visit update (yyyy-MM-dd)
  final List<_EditField> fields;
  bool checked = true;
  DateTime? customReminder; // 自定义提醒时间 for appointment reminders (精确到分)
  _EditItem({
    required this.type,
    required this.isReminder,
    this.medAction,
    this.medName = '',
    this.medChangeType,
    this.medChangeAmount,
    this.isVisitUpdate = false,
    this.visitDate = '',
    required this.fields,
  });

  bool get isMedChange => medAction != null;
  bool get isAppointment => isReminder && type == 'appointment';

  /// The appointment's own date+time from the (possibly edited) fields. When no
  /// time is set, treats it as the end of that day.
  DateTime? get apptDateTime {
    if (!isAppointment) return null;
    String val(String key) {
      for (final f in fields) {
        if (f.key == key) return f.controller.text.trim();
      }
      return '';
    }
    final d = DateTime.tryParse(val('date'));
    if (d == null) return null;
    final t = val('time');
    if (t.contains(':')) {
      final tp = t.split(':');
      return DateTime(d.year, d.month, d.day, int.tryParse(tp[0]) ?? 0, int.tryParse(tp[1]) ?? 0);
    }
    return DateTime(d.year, d.month, d.day, 23, 59, 59);
  }

  /// True when the custom reminder is not strictly before the appointment's own
  /// date+time (an invalid reminder that must be corrected before saving).
  bool get customReminderInvalid {
    if (!isAppointment || customReminder == null) return false;
    final appt = apptDateTime;
    return appt != null && !customReminder!.isBefore(appt);
  }

  /// Current (possibly edited) field values keyed by their original keys.
  Map<String, dynamic> data() => {
        for (final f in fields) f.key: f.controller.text,
        if (isMedChange) 'medication_name': medName,
        if (isMedChange && medChangeType != null) 'change_type': medChangeType,
        if (isMedChange && medChangeAmount != null) 'change_amount': medChangeAmount,
        if (isVisitUpdate) 'date': visitDate,
        if (customReminder != null) 'custom_reminder_time': customReminder!.toIso8601String(),
      };
}

// Confirmation-card title for a medication change. 删除 keeps the drug name in
// the title; 修改 shows "修改药品管理" with the drug name on its own 药品 line.
String _medChangeLabel(_EditItem item) {
  if (item.medAction == 'delete') return '删除药品：${item.medName}';
  return '修改药品管理';
}

/// Formats a number without a trailing ".0" (e.g. 2.0 → "2", 2.5 → "2.5").
String _numStr(num n) => n == n.roundToDouble() ? n.toInt().toString() : n.toString();

enum _Phase { input, parsing, confirm, error }

class _SmartInputSheet extends StatefulWidget {
  const _SmartInputSheet();

  @override
  State<_SmartInputSheet> createState() => _SmartInputSheetState();
}

class _SmartInputSheetState extends State<_SmartInputSheet> {
  final _ctrl = TextEditingController();
  _Phase _phase = _Phase.input;
  String _error = '';
  bool _saving = false;
  String _summary = '';
  final List<_EditItem> _editItems = [];

  @override
  void dispose() {
    _ctrl.dispose();
    _disposeEditItems();
    super.dispose();
  }

  void _disposeEditItems() {
    for (final item in _editItems) {
      for (final f in item.fields) {
        f.controller.dispose();
      }
    }
    _editItems.clear();
  }

  void _buildEditItems(Map<String, dynamic> parsed) {
    _disposeEditItems();
    for (final r in (parsed['records'] as List?) ?? const []) {
      if (r is Map) {
        final data = _asMap(r['data']);
        _editItems.add(_EditItem(
          type: r['type']?.toString(),
          isReminder: false,
          fields: data.entries.map((e) => _EditField(e.key, e.value)).toList(),
        ));
      }
    }
    for (final r in (parsed['reminders'] as List?) ?? const []) {
      if (r is Map) {
        final type = r['type']?.toString();
        final data = _flattenReminder(_asMap(r['data']));
        // A specific reminder time parsed by the AI ("12:30提醒我") pre-populates
        // the appointment's custom reminder instead of showing as an editable field.
        DateTime? customReminder;
        if (type == 'appointment') {
          final crt = _s(data['custom_reminder_time']);
          if (crt.isNotEmpty) customReminder = DateTime.tryParse(crt);
        }
        // The appointment's own date is the visit date; the redundant
        // next_appointment_date is not shown on the confirmation card.
        final fields = data.entries
            .where((e) => e.key != 'next_appointment_date' && e.key != 'custom_reminder_time')
            .map((e) => _EditField(e.key, e.value))
            .toList();
        final item = _EditItem(
          type: type,
          isReminder: true,
          fields: fields,
        );
        item.customReminder = customReminder;
        _editItems.add(item);
      }
    }
    for (final c in (parsed['medication_changes'] as List?) ?? const []) {
      if (c is Map) {
        final action = c['action']?.toString();
        if (action == null) continue;
        final name = c['medication_name']?.toString() ?? '';
        final changeType = c['change_type']?.toString();
        final changeAmount = _numOf(c['change_amount']);
        // For 'update', only the parts the user actually changed become editable
        // fields; the medication name and a summary appear in the card title.
        final fields = <_EditField>[];
        if (action == 'update') {
          if (_s(c['new_dosage']).isNotEmpty) fields.add(_EditField('new_dosage', c['new_dosage']));
          if (_s(c['new_unit']).isNotEmpty) fields.add(_EditField('new_unit', c['new_unit']));
          final t = _l(c['new_times']);
          if (t.isNotEmpty) fields.add(_EditField('new_times', t));
        }
        _editItems.add(_EditItem(
          type: action,
          isReminder: false,
          medAction: action,
          medName: name,
          medChangeType: (changeType == 'increase' || changeType == 'decrease') ? changeType : null,
          medChangeAmount: changeAmount,
          fields: fields,
        ));
      }
    }
    // Visit results: update today's 就诊记录 (诊断 / 处方).
    for (final v in (parsed['visit_updates'] as List?) ?? const []) {
      if (v is Map) {
        final m = _asMap(v);
        final date = _s(m['date']).isNotEmpty ? _s(m['date']) : _todayStr();
        _editItems.add(_EditItem(
          type: 'visit_update',
          isReminder: false,
          isVisitUpdate: true,
          visitDate: date,
          fields: [
            _EditField('diagnosis', m['diagnosis']),
            _EditField('prescription', m['prescription']),
          ],
        ));
      }
    }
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
    FocusScope.of(context).unfocus();
    setState(() => _phase = _Phase.parsing);
    try {
      final parsed = await DeepSeekService().parseVoiceInput(text);
      final records = (parsed['records'] as List?) ?? const [];
      final reminders = (parsed['reminders'] as List?) ?? const [];
      final medChanges = (parsed['medication_changes'] as List?) ?? const [];
      final visits = (parsed['visit_updates'] as List?) ?? const [];
      if (records.isEmpty && reminders.isEmpty && medChanges.isEmpty && visits.isEmpty) {
        setState(() {
          _phase = _Phase.error;
          _error = '未能识别出可保存的记录，请换种说法再试';
        });
        return;
      }
      _buildEditItems(parsed);
      setState(() {
        _summary = parsed['summary']?.toString() ?? '';
        _phase = _Phase.confirm;
      });
    } catch (e) {
      setState(() {
        _phase = _Phase.error;
        _error = '解析失败：$e';
      });
    }
  }

  Future<void> _confirmSave() async {
    setState(() => _saving = true);
    final messenger = ScaffoldMessenger.of(context);
    final saver = _RecordSaver.fromContext(context);
    var count = 0;
    for (final item in _editItems.where((i) => i.checked)) {
      final data = item.data();
      if (item.isMedChange) {
        await saver.saveMedChange(item.medAction!, item.medName, data);
      } else if (item.isVisitUpdate) {
        await saver.saveVisitUpdate(data);
      } else if (item.isReminder) {
        await saver.saveReminder(item.type, data);
      } else {
        await saver.saveRecord(item.type, data);
      }
      count++;
    }
    if (!mounted) return;
    Navigator.pop(context);
    messenger.showSnackBar(SnackBar(
      content: Text('已保存 $count 条内容'),
      backgroundColor: AppColors.success,
      behavior: SnackBarBehavior.floating,
    ));
  }

  Future<void> _pickCustomReminder(_EditItem item) async {
    final apptDt = item.apptDateTime;
    final base = item.customReminder ?? DateTime.now();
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
    setState(() => item.customReminder = picked);
  }

  // Exact date + time, e.g. "6月9日 12:30".
  String _fmtCustomReminder(DateTime d) =>
      '${d.month}月${d.day}日 ${d.hour.toString().padLeft(2, '0')}:${d.minute.toString().padLeft(2, '0')}';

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
        maxLines: 6,
        keyboardType: TextInputType.multiline,
        decoration: const InputDecoration(
          hintText: '用自己的话描述，例如：今天睡了7小时，情绪还不错；明天上午9点去安定医院复诊',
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
        Text('AI 正在解析…', style: TextStyle(color: AppColors.textSecondary)),
      ]),
    );
  }

  Widget _buildConfirm() {
    final anyChecked = _editItems.any((i) => i.checked);
    // Block saving while any checked appointment has an invalid reminder time.
    final hasInvalidReminder = _editItems.any((i) => i.checked && i.customReminderInvalid);
    return Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
      const Text('识别到以下内容，请确认：', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700)),
      if (_summary.isNotEmpty) ...[
        const SizedBox(height: 4),
        Text(_summary, style: const TextStyle(fontSize: 12, color: AppColors.textSecondary)),
      ],
      const SizedBox(height: 12),
      Flexible(
        child: SingleChildScrollView(
          child: Column(children: _editItems.map(_editCard).toList()),
        ),
      ),
      const SizedBox(height: 16),
      Row(children: [
        Expanded(child: OutlinedButton(onPressed: _saving ? null : () => Navigator.pop(context), child: const Text('取消'))),
        const SizedBox(width: 12),
        Expanded(
          child: ElevatedButton(
            onPressed: (_saving || !anyChecked || hasInvalidReminder) ? null : _confirmSave,
            child: _saving
                ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                : const Text('确认保存'),
          ),
        ),
      ]),
    ]);
  }

  // A read-only "label: value" row matching the editable field row layout.
  Widget _infoRow(String label, String value) => Padding(
        padding: const EdgeInsets.fromLTRB(12, 4, 0, 4),
        child: Row(children: [
          SizedBox(width: 80, child: Text(label, style: const TextStyle(fontSize: 13, color: AppColors.textSecondary))),
          Expanded(child: Text(value, style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600))),
        ]),
      );

  Widget _editCard(_EditItem item) {
    final isDelete = item.medAction == 'delete';
    final label = item.isMedChange
        ? _medChangeLabel(item)
        : (_typeLabels[item.type] ?? (item.type ?? '记录'));
    final IconData icon = item.isMedChange
        ? (isDelete ? Icons.delete_outline : Icons.edit_outlined)
        : item.isVisitUpdate
            ? Icons.local_hospital_outlined
            : (item.isReminder ? Icons.notifications_active_outlined : Icons.check_circle_outline);
    final color = isDelete ? AppColors.error : AppColors.primary;
    return Card(
      margin: const EdgeInsets.only(bottom: 10),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(4, 4, 12, 12),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            Checkbox(
              value: item.checked,
              activeColor: AppColors.primary,
              onChanged: (v) => setState(() => item.checked = v ?? false),
            ),
            Icon(icon, color: color, size: 20),
            const SizedBox(width: 6),
            Expanded(child: Text(label, style: TextStyle(fontWeight: FontWeight.w700, fontSize: 15, color: color))),
          ]),
          const SizedBox(height: 4),
          // 修改药品管理: show the drug name (and any relative dosage change) as
          // read-only lines above the editable 剂量/服药时间 fields.
          if (item.isMedChange && item.medAction == 'update') ...[
            if (item.medName.isNotEmpty) _infoRow('药品', item.medName),
            if (item.medChangeAmount != null && (item.medChangeType == 'increase' || item.medChangeType == 'decrease'))
              _infoRow('剂量调整', '${item.medChangeType == 'increase' ? '增加' : '减少'}${_numStr(item.medChangeAmount!)}粒'),
          ],
          ...item.fields.map((f) => Padding(
            padding: const EdgeInsets.fromLTRB(12, 4, 0, 4),
            child: Row(crossAxisAlignment: CrossAxisAlignment.center, children: [
              SizedBox(width: 80, child: Text(f.label, style: const TextStyle(fontSize: 13, color: AppColors.textSecondary))),
              Expanded(
                child: TextField(
                  controller: f.controller,
                  style: const TextStyle(fontSize: 14),
                  // Rebuild so the med-change summary in the title reflects edits.
                  onChanged: item.isMedChange ? (_) => setState(() {}) : null,
                  decoration: const InputDecoration(
                    isDense: true,
                    contentPadding: EdgeInsets.symmetric(vertical: 6),
                    hintText: '点击编辑',
                  ),
                ),
              ),
            ]),
          )),
          if (item.isAppointment)
            Padding(
              padding: const EdgeInsets.fromLTRB(12, 4, 0, 0),
              child: Row(children: [
                const SizedBox(width: 80, child: Text('自定义提醒', style: TextStyle(fontSize: 13, color: AppColors.textSecondary))),
                Expanded(
                  child: item.customReminder == null
                      ? Align(
                          alignment: Alignment.centerLeft,
                          child: TextButton.icon(
                            onPressed: () => _pickCustomReminder(item),
                            icon: const Icon(Icons.add_alarm, size: 18),
                            label: const Text('设置提醒时间', style: TextStyle(fontSize: 13)),
                            style: TextButton.styleFrom(padding: EdgeInsets.zero, alignment: Alignment.centerLeft),
                          ),
                        )
                      : Row(children: [
                          Expanded(child: Text(_fmtCustomReminder(item.customReminder!), style: const TextStyle(fontSize: 14, color: AppColors.primary))),
                          IconButton(
                            visualDensity: VisualDensity.compact,
                            icon: const Icon(Icons.edit_outlined, size: 18, color: AppColors.textSecondary),
                            onPressed: () => _pickCustomReminder(item),
                          ),
                          IconButton(
                            visualDensity: VisualDensity.compact,
                            icon: const Icon(Icons.close, size: 18, color: AppColors.textSecondary),
                            onPressed: () => setState(() => item.customReminder = null),
                          ),
                        ]),
                ),
              ]),
            ),
          if (item.isAppointment && item.customReminderInvalid)
            const Padding(
              padding: EdgeInsets.fromLTRB(12, 4, 0, 0),
              child: Text('提醒时间须早于复诊时间', style: TextStyle(fontSize: 12, color: AppColors.error, fontWeight: FontWeight.w600)),
            ),
        ]),
      ),
    );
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
}

Map<String, dynamic> _asMap(dynamic v) => v is Map ? v.map((k, val) => MapEntry(k.toString(), val)) : <String, dynamic>{};

// Reminder data may be nested as {medication:{...}} or {appointment:{...}};
// flatten the inner object for preview display.
Map<String, dynamic> _flattenReminder(Map<String, dynamic> d) {
  if (d['medication'] is Map) return _asMap(d['medication']);
  if (d['appointment'] is Map) return _asMap(d['appointment']);
  return d;
}

// ── Saving parsed data into the right providers ──────────────────────────────

class _RecordSaver {
  final MoodProvider mood;
  final SleepProvider sleep;
  final ExerciseProvider exercise;
  final DreamProvider dream;
  final EmotionEventProvider emotion;
  final SocialActivityProvider social;
  final OutdoorActivityProvider outdoor;
  final CognitionProvider cognition;
  final FocusProvider focus;
  final ManiaProvider mania;
  final HallucinationProvider hallucination;
  final CompulsiveBehaviorProvider compulsive;
  final ObsessiveThoughtProvider obsessive;
  final MedicationProvider medication;
  final UpcomingAppointmentProvider upcoming;
  final AppointmentProvider appointment;

  _RecordSaver({
    required this.mood,
    required this.sleep,
    required this.exercise,
    required this.dream,
    required this.emotion,
    required this.social,
    required this.outdoor,
    required this.cognition,
    required this.focus,
    required this.mania,
    required this.hallucination,
    required this.compulsive,
    required this.obsessive,
    required this.medication,
    required this.upcoming,
    required this.appointment,
  });

  factory _RecordSaver.fromContext(BuildContext c) => _RecordSaver(
        mood: c.read<MoodProvider>(),
        sleep: c.read<SleepProvider>(),
        exercise: c.read<ExerciseProvider>(),
        dream: c.read<DreamProvider>(),
        emotion: c.read<EmotionEventProvider>(),
        social: c.read<SocialActivityProvider>(),
        outdoor: c.read<OutdoorActivityProvider>(),
        cognition: c.read<CognitionProvider>(),
        focus: c.read<FocusProvider>(),
        mania: c.read<ManiaProvider>(),
        hallucination: c.read<HallucinationProvider>(),
        compulsive: c.read<CompulsiveBehaviorProvider>(),
        obsessive: c.read<ObsessiveThoughtProvider>(),
        medication: c.read<MedicationProvider>(),
        upcoming: c.read<UpcomingAppointmentProvider>(),
        appointment: c.read<AppointmentProvider>(),
      );

  /// Updates today's (or the given date's) 就诊记录 diagnosis/prescription. If no
  /// appointment exists on that date, creates one.
  Future<void> saveVisitUpdate(Map<String, dynamic> d) async {
    final dateStr = _s(d['date']).isNotEmpty ? _s(d['date']) : _todayStr();
    final diagnosis = _s(d['diagnosis']).trim();
    final prescription = _s(d['prescription']).trim();
    Appointment? existing;
    for (final a in appointment.appointments) {
      if (a.date == dateStr) {
        existing = a;
        break;
      }
    }
    if (existing != null) {
      await appointment.update(Appointment.fromMap({
        ...existing.toMap(),
        if (diagnosis.isNotEmpty) 'diagnosis': diagnosis,
        if (prescription.isNotEmpty) 'prescription': prescription,
      }));
    } else {
      await appointment.add(Appointment(
        date: dateStr,
        hospital: '',
        diagnosis: diagnosis,
        prescription: prescription,
        createdAt: DateTime.now(),
      ));
    }
  }

  Future<void> saveRecord(String? type, Map<String, dynamic> d) async {
    final now = DateTime.now();
    switch (type) {
      case 'sleep':
        await sleep.add(SleepRecord(date: _date(d), sleepTime: _s(d['sleep_time']), wakeTime: _s(d['wake_time']), durationMinutes: _i(d['duration_minutes'], 0), qualityScore: _i(d['quality_score'], 5), notes: _s(d['notes']), createdAt: now));
        break;
      case 'mood':
        await mood.add(MoodRecord(score: _i(d['score'], 5), tags: _l(d['tags']), notes: _s(d['notes']), createdAt: now));
        break;
      case 'exercise':
        await exercise.add(ExerciseRecord(date: _date(d), type: _s(d['type'], '其他'), durationMinutes: _i(d['duration_minutes'], 0), notes: _s(d['notes']), createdAt: now));
        break;
      case 'dream':
        await dream.add(DreamRecord(date: _date(d), content: _s(d['content']), emotionTag: _s(d['emotion_tag'], '普通'), createdAt: now));
        break;
      case 'emotion_event':
        await emotion.add(EmotionEvent(date: _date(d), eventTypes: _l(d['event_types']), intensity: _i(d['intensity'], 5), copingMethods: _l(d['coping_methods']), content: _s(d['content']), createdAt: now));
        break;
      case 'social':
        await social.add(SocialActivity(date: _date(d), activityTypes: _l(d['activity_types']), peopleCount: _iN(d['people_count']), moodScore: _i(d['mood_score'], 5), notes: _s(d['notes']), createdAt: now));
        break;
      case 'outdoor':
        await outdoor.add(OutdoorActivity(date: _date(d), destination: _s(d['destination']), activityTypes: _l(d['activity_types']), companion: _s(d['companion'], '独自'), moodScore: _i(d['mood_score'], 5), notes: _s(d['notes']), createdAt: now));
        break;
      case 'cognition':
        await cognition.add(CognitionRecord(date: _date(d), score: _i(d['score'], 5), content: _s(d['content']), createdAt: now));
        break;
      case 'focus':
        await focus.add(FocusRecord(date: _date(d), focusScore: _i(d['focus_score'], 5), taskCompletion: _s(d['task_completion'], '部分完成'), distractionCount: _iN(d['distraction_count']), notes: _s(d['notes']), createdAt: now));
        break;
      case 'mania':
        await mania.add(ManiaRecord(date: _date(d), energyScore: _i(d['energy_score'], 5), euphoriaScore: _i(d['euphoria_score'], 5), sleepReduction: _s(d['sleep_reduction']), racingThoughts: _s(d['racing_thoughts']), impulsiveBehavior: _s(d['impulsive_behavior']), createdAt: now));
        break;
      case 'hallucination':
        await hallucination.add(HallucinationRecord(date: _date(d), types: _l(d['types']), severity: _i(d['severity'], 5), content: _s(d['content']), createdAt: now));
        break;
      case 'compulsive_behavior':
        await compulsive.add(CompulsiveBehaviorRecord(date: _date(d), distressLevel: _i(d['distress_level'], 5), content: _s(d['content']), createdAt: now));
        break;
      case 'obsessive_thought':
        await obsessive.add(ObsessiveThoughtRecord(date: _date(d), distressLevel: _i(d['distress_level'], 5), content: _s(d['content']), createdAt: now));
        break;
    }
  }

  Future<void> saveReminder(String? type, Map<String, dynamic> d) async {
    final now = DateTime.now();
    if (type == 'medication') {
      final m = d['medication'] is Map ? _asMap(d['medication']) : d;
      await medication.addMedication(
        Medication(name: _s(m['name'], '药品'), dosage: _s(m['dosage']), unit: _s(m['unit'], '片'), notes: _s(m['notes']), createdAt: now),
        _l(m['times']),
      );
    } else if (type == 'appointment') {
      final customIso = _s(d['custom_reminder_time']);
      final a = d['appointment'] is Map ? _asMap(d['appointment']) : d;
      final dateStr = _s(a['date']).isNotEmpty ? _s(a['date']) : (_s(a['next_appointment_date']).isNotEmpty ? _s(a['next_appointment_date']) : _todayStr());
      final hospital = _s(a['hospital']);
      final time = _s(a['time']);
      // Map any parsed reminder phrases to keys. Only fall back to the default
      // presets when NO reminder (preset or custom) was given — a custom time
      // must not get noisy presets stacked on top of it.
      var options = reminderKeysFromPhrases(_l(a['reminder_options']));
      if (options.isEmpty && customIso.isEmpty) {
        options = const [NotificationService.followUpPrevDay12, NotificationService.followUpMorning9];
      }
      // ONE unified 未就诊 record carrying all the appointment details + reminders.
      final upId = await upcoming.add(UpcomingAppointment(
        date: dateStr,
        time: time.isNotEmpty ? time : null,
        hospital: hospital,
        doctor: _s(a['doctor']),
        department: _s(a['department']),
        reminderOptions: options,
        customReminderTime: customIso.isNotEmpty ? customIso : null,
        createdAt: now,
      ));
      final dt = DateTime.tryParse(dateStr);
      if (dt != null) {
        try {
          final ids = await NotificationService.instance.scheduleUpcomingReminders(
            upcomingId: upId,
            hospital: hospital,
            date: dt,
            options: options,
            time: time.isNotEmpty ? time : null,
            customReminderTime: customIso.isNotEmpty ? customIso : null,
            doctor: _s(a['doctor']),
            department: _s(a['department']),
          );
          if (ids.isNotEmpty) {
            await upcoming.update(upcoming.items.firstWhere((u) => u.id == upId).copyWith(reminderNotificationIds: ids));
          }
        } catch (_) {/* notifications unavailable */}
      }
    }
  }

  /// Applies a change to an existing medication (delete / dosage / schedule).
  Future<void> saveMedChange(String action, String name, Map<String, dynamic> d) async {
    final med = _findMed(name);
    if (med == null || med.id == null) return;
    switch (action) {
      case 'delete':
        await medication.deleteMedication(med.id!);
        break;
      case 'update':
        // Apply whichever parts were provided; keep the rest unchanged.
        final newDosage = _s(d['new_dosage']).trim();
        final newUnit = _s(d['new_unit']).trim();
        final changeType = _s(d['change_type']);
        final changeAmount = _numOf(d['change_amount']);
        final newTimes = _l(d['new_times']).where((t) => RegExp(r'^\d{1,2}:\d{2}$').hasMatch(t)).toList();
        // Relative increase/decrease applies to the current numeric dosage; an
        // explicit new_dosage takes precedence; otherwise the dosage is unchanged.
        String dosage;
        if (newDosage.isNotEmpty) {
          dosage = newDosage;
        } else if (changeAmount != null && (changeType == 'increase' || changeType == 'decrease')) {
          final current = double.tryParse(med.dosage) ?? 0;
          var next = current + (changeType == 'increase' ? changeAmount : -changeAmount);
          if (next < 0) next = 0;
          dosage = _numStr(next);
        } else {
          dosage = med.dosage;
        }
        final unit = newUnit.isNotEmpty ? newUnit : med.unit;
        final times = newTimes.isNotEmpty ? newTimes : _existingTimes(med);
        await medication.updateMedication(
          Medication(id: med.id, name: med.name, dosage: dosage, unit: unit, notes: med.notes, medicationType: med.medicationType, createdAt: med.createdAt),
          times,
          reminderOffsetMinutes: _existingOffset(med),
        );
        break;
    }
  }

  Medication? _findMed(String name) {
    if (name.trim().isEmpty) return null;
    for (final m in medication.medications) {
      if (m.name == name) return m;
    }
    for (final m in medication.medications) {
      if (m.name.contains(name) || name.contains(m.name)) return m;
    }
    return null;
  }

  List<String> _existingTimes(Medication med) =>
      medication.schedulesFor(med.id!).map((s) => s.scheduledTime).toList();

  int _existingOffset(Medication med) {
    final sched = medication.schedulesFor(med.id!);
    return sched.isEmpty ? 0 : sched.first.reminderOffsetMinutes;
  }
}

String _todayStr() {
  final n = DateTime.now();
  return '${n.year}-${n.month.toString().padLeft(2, '0')}-${n.day.toString().padLeft(2, '0')}';
}

String _date(Map<String, dynamic> d) => _s(d['date']).isNotEmpty ? _s(d['date']) : _todayStr();
String _s(dynamic v, [String def = '']) => v == null ? def : v.toString();
int _i(dynamic v, int def) {
  if (v is int) return v;
  if (v is num) return v.toInt();
  if (v is String) return int.tryParse(v) ?? def;
  return def;
}

int? _iN(dynamic v) {
  if (v is int) return v;
  if (v is num) return v.toInt();
  if (v is String) return int.tryParse(v);
  return null;
}

num? _numOf(dynamic v) {
  if (v is num) return v;
  if (v is String) return num.tryParse(v.trim());
  return null;
}

List<String> _l(dynamic v) {
  if (v is List) return v.map((e) => e.toString()).toList();
  if (v is String && v.trim().isNotEmpty) {
    // Split edited/AI text on common Chinese & ASCII separators.
    return v.split(RegExp(r'[、,，;；]')).map((e) => e.trim()).where((e) => e.isNotEmpty).toList();
  }
  return [];
}

