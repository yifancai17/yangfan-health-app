import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../../theme/app_theme.dart';
import '../../../providers/record_providers.dart';
import '../../../models/appointment.dart';
import '../../../utils/date_utils.dart';
import '../../../widgets/common_widgets.dart';

class AppointmentScreen extends StatelessWidget {
  const AppointmentScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final appointments = context.watch<AppointmentProvider>().appointments;
    return Scaffold(
      appBar: AppBar(
        title: const Text('就诊记录'),
        actions: [IconButton(icon: const Icon(Icons.add), onPressed: () => _openForm(context, null))],
      ),
      body: appointments.isEmpty
          ? const EmptyState(message: '还没有就诊记录', icon: Icons.local_hospital_outlined)
          : ListView.builder(
              padding: const EdgeInsets.all(16),
              itemCount: appointments.length,
              itemBuilder: (ctx, i) => _AppointmentCard(appt: appointments[i], onTap: () => _openForm(context, appointments[i])),
            ),
    );
  }

  void _openForm(BuildContext context, Appointment? existing) => showAppointmentForm(context, existing);
}

/// Opens the 就诊记录 add/edit bottom-sheet form. Shared so other screens
/// (e.g. 已就诊 tab) can open the same editor.
void showAppointmentForm(BuildContext context, Appointment? existing) {
  showModalBottomSheet(
    context: context,
    isScrollControlled: true,
    shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(20))),
    builder: (_) => _AppointmentForm(existing: existing),
  );
}

class _AppointmentCard extends StatelessWidget {
  final Appointment appt;
  final VoidCallback onTap;
  const _AppointmentCard({required this.appt, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return Card(
      margin: const EdgeInsets.only(bottom: 10),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(12),
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Row(children: [
              const Icon(Icons.local_hospital_outlined, color: AppColors.primary, size: 18),
              const SizedBox(width: 8),
              Expanded(child: Text(appt.hospital, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 15))),
              Text(appt.date, style: const TextStyle(fontSize: 12, color: AppColors.textSecondary)),
            ]),
            if (appt.doctor.isNotEmpty) ...[
              const SizedBox(height: 4),
              Text('${appt.department.isNotEmpty ? "${appt.department} · " : ""}${appt.doctor}', style: const TextStyle(color: AppColors.textSecondary, fontSize: 13)),
            ],
            // 诊断 / 处方 / 备注 are always shown ("无" when empty).
            const SizedBox(height: 6),
            Text('诊断: ${appt.diagnosis.isNotEmpty ? appt.diagnosis : '无'}', style: const TextStyle(fontSize: 13)),
            const SizedBox(height: 4),
            Text('处方: ${appt.prescription.isNotEmpty ? appt.prescription : '无'}', style: const TextStyle(fontSize: 13)),
            const SizedBox(height: 4),
            Text('备注: ${appt.notes.isNotEmpty ? appt.notes : '无'}', style: const TextStyle(fontSize: 13)),
          ]),
        ),
      ),
    );
  }
}

class _AppointmentForm extends StatefulWidget {
  final Appointment? existing;
  const _AppointmentForm({this.existing});
  @override
  State<_AppointmentForm> createState() => _AppointmentFormState();
}

class _AppointmentFormState extends State<_AppointmentForm> {
  late final TextEditingController _dateCtrl, _hospitalCtrl, _deptCtrl, _doctorCtrl, _diagCtrl, _rxCtrl, _notesCtrl;

  @override
  void initState() {
    super.initState();
    final a = widget.existing;
    _dateCtrl = TextEditingController(text: a?.date ?? AppDateUtils.todayStr());
    _hospitalCtrl = TextEditingController(text: a?.hospital ?? '');
    _deptCtrl = TextEditingController(text: a?.department ?? '');
    _doctorCtrl = TextEditingController(text: a?.doctor ?? '');
    _diagCtrl = TextEditingController(text: a?.diagnosis ?? '');
    _rxCtrl = TextEditingController(text: a?.prescription ?? '');
    _notesCtrl = TextEditingController(text: a?.notes ?? '');
  }

  @override
  void dispose() {
    for (final c in [_dateCtrl, _hospitalCtrl, _deptCtrl, _doctorCtrl, _diagCtrl, _rxCtrl, _notesCtrl]) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _save() async {
    if (_hospitalCtrl.text.trim().isEmpty) { ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('请填写医院'))); return; }
    final p = context.read<AppointmentProvider>();
    final existing = widget.existing;
    // 就诊记录 only owns the visit fields; any follow-up / reminder data attached
    // to an existing record is preserved untouched (managed via 复诊提醒).
    final appt = Appointment(
      id: existing?.id,
      date: _dateCtrl.text,
      hospital: _hospitalCtrl.text.trim(),
      department: _deptCtrl.text.trim(),
      doctor: _doctorCtrl.text.trim(),
      diagnosis: _diagCtrl.text.trim(),
      prescription: _rxCtrl.text.trim(),
      nextAppointmentDate: existing?.nextAppointmentDate,
      nextAppointmentTime: existing?.nextAppointmentTime,
      reminderOptions: existing?.reminderOptions ?? const [],
      customReminderTime: existing?.customReminderTime,
      reminderNotificationIds: existing?.reminderNotificationIds ?? const [],
      doctorQuestions: existing?.doctorQuestions ?? '',
      nextAppointmentSet: existing?.nextAppointmentSet ?? false,
      notes: _notesCtrl.text.trim(),
      createdAt: existing?.createdAt ?? DateTime.now(),
    );
    if (existing == null) {
      await p.add(appt);
    } else {
      await p.update(appt);
    }
    if (mounted) Navigator.pop(context);
  }

  Future<void> _pickDate(TextEditingController ctrl) async {
    final picked = await showDatePicker(context: context, initialDate: DateTime.tryParse(ctrl.text) ?? DateTime.now(), firstDate: DateTime(2020), lastDate: DateTime(2030));
    if (picked != null && mounted) {
      setState(() => ctrl.text = '${picked.year}-${picked.month.toString().padLeft(2,'0')}-${picked.day.toString().padLeft(2,'0')}');
    }
  }

  @override
  Widget build(BuildContext context) {
    final mq = MediaQuery.of(context);
    // Bottom padding clears the keyboard (viewInsets) AND the system navigation
    // bar (padding.bottom), plus a comfortable margin, so the 删除记录 button is
    // never hidden behind the nav bar.
    return Padding(
      padding: EdgeInsets.fromLTRB(20, 20, 20, mq.viewInsets.bottom + mq.padding.bottom + 32),
      child: SingleChildScrollView(
        child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(widget.existing == null ? '添加就诊记录' : '编辑就诊记录', style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
          const SizedBox(height: 16),
          GestureDetector(onTap: () => _pickDate(_dateCtrl), child: AbsorbPointer(child: TextField(controller: _dateCtrl, decoration: const InputDecoration(labelText: '就诊日期 *', suffixIcon: Icon(Icons.calendar_today_outlined))))),
          const SizedBox(height: 12),
          TextField(controller: _hospitalCtrl, decoration: const InputDecoration(labelText: '医院 *')),
          const SizedBox(height: 12),
          Row(children: [
            Expanded(child: TextField(controller: _deptCtrl, decoration: const InputDecoration(labelText: '科室'))),
            const SizedBox(width: 10),
            Expanded(child: TextField(controller: _doctorCtrl, decoration: const InputDecoration(labelText: '医生'))),
          ]),
          const SizedBox(height: 12),
          TextField(controller: _diagCtrl, decoration: const InputDecoration(labelText: '诊断')),
          const SizedBox(height: 12),
          TextField(controller: _rxCtrl, maxLines: 2, decoration: const InputDecoration(labelText: '处方')),
          const SizedBox(height: 12),
          TextField(controller: _notesCtrl, maxLines: 2, decoration: const InputDecoration(labelText: '备注')),
          const SizedBox(height: 20),
          SizedBox(width: double.infinity, child: ElevatedButton(onPressed: _save, child: const Text('保存'))),
          if (widget.existing != null) ...[
            const SizedBox(height: 16),
            SizedBox(width: double.infinity, child: OutlinedButton(
              onPressed: () { context.read<AppointmentProvider>().delete(widget.existing!.id!); Navigator.pop(context); },
              style: OutlinedButton.styleFrom(foregroundColor: AppColors.error, side: const BorderSide(color: AppColors.error)),
              child: const Text('删除记录'),
            )),
          ],
        ]),
      ),
    );
  }
}
