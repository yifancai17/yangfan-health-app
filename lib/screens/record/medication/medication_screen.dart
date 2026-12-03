import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../../theme/app_theme.dart';
import '../../../providers/medication_provider.dart';
import '../../../models/medication.dart';
import '../../../widgets/common_widgets.dart';

class MedicationScreen extends StatefulWidget {
  const MedicationScreen({super.key});

  @override
  State<MedicationScreen> createState() => _MedicationScreenState();
}

class _MedicationScreenState extends State<MedicationScreen> with SingleTickerProviderStateMixin {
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
      appBar: AppBar(
        title: const Text('用药 & 补剂记录'),
        bottom: TabBar(
          controller: _tab,
          indicatorColor: Colors.white,
          labelColor: Colors.white,
          unselectedLabelColor: Colors.white70,
          tabs: const [Tab(text: '药品管理'), Tab(text: '服药记录')],
        ),
        actions: [
          IconButton(icon: const Icon(Icons.add), onPressed: _onAddPressed),
        ],
      ),
      body: TabBarView(
        controller: _tab,
        children: [_MedicationList(), _MedicationRecordList()],
      ),
    );
  }

  // 药品管理 tab → add a medication; 服药记录 tab → 新增服药记录.
  void _onAddPressed() {
    if (_tab.index == 1) {
      Navigator.push(context, MaterialPageRoute(builder: (_) => const _MedicationRecordEditScreen()));
    } else {
      _showAddDialog(context);
    }
  }

  void _showAddDialog(BuildContext context) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(20))),
      builder: (_) => const _AddMedicationSheet(),
    );
  }
}

class _MedicationList extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    final meds = context.watch<MedicationProvider>().medicationsByEarliestTime;
    if (meds.isEmpty) return const EmptyState(message: '还没有添加药品\n点击右上角 + 添加', icon: Icons.medication_outlined);

    return ListView.builder(
      padding: const EdgeInsets.all(16),
      itemCount: meds.length,
      itemBuilder: (context, i) => _MedicationCard(med: meds[i]),
    );
  }
}

class _MedicationCard extends StatelessWidget {
  final Medication med;
  const _MedicationCard({required this.med});

  @override
  Widget build(BuildContext context) {
    final isPrescription = med.medicationType == 'prescription';
    final tagColor = isPrescription ? AppColors.prescriptionTag : AppColors.supplementTag;

    return Card(
      margin: const EdgeInsets.only(bottom: 10),
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Row(
          children: [
            Container(width: 4, height: 50, decoration: BoxDecoration(color: tagColor, borderRadius: BorderRadius.circular(2))),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(children: [
                    Text(med.name, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 16)),
                    const SizedBox(width: 8),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                      decoration: BoxDecoration(color: tagColor.withAlpha(25), borderRadius: BorderRadius.circular(4)),
                      child: Text(isPrescription ? '处方药' : '补剂', style: TextStyle(fontSize: 11, color: tagColor, fontWeight: FontWeight.w600)),
                    ),
                  ]),
                  const SizedBox(height: 4),
                  Text('${med.dosage} ${med.unit}', style: const TextStyle(color: AppColors.textSecondary, fontSize: 13)),
                  Consumer<MedicationProvider>(
                    builder: (ctx, prov, _) {
                      final schedules = prov.schedulesFor(med.id!);
                      if (schedules.isEmpty) return const SizedBox.shrink();
                      return Text('服药时间: ${schedules.map((s) => s.scheduledTime).join(', ')}',
                          style: const TextStyle(fontSize: 12, color: AppColors.textSecondary));
                    },
                  ),
                ],
              ),
            ),
            IconButton(
              icon: const Icon(Icons.edit_outlined, color: AppColors.textSecondary),
              tooltip: '编辑',
              onPressed: () => _openEdit(context),
            ),
            IconButton(
              icon: const Icon(Icons.delete_outline, color: AppColors.error),
              tooltip: '删除',
              onPressed: () => _confirmDelete(context, med),
            ),
          ],
        ),
      ),
    );
  }

  void _openEdit(BuildContext context) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(20))),
      builder: (_) => _AddMedicationSheet(existing: med),
    );
  }

  void _confirmDelete(BuildContext context, Medication med) {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('删除药品'),
        content: Text('确认删除「${med.name}」？历史服药记录会保留。'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('取消')),
          ElevatedButton(
            onPressed: () { Navigator.pop(ctx); context.read<MedicationProvider>().deleteMedication(med.id!); },
            style: ElevatedButton.styleFrom(backgroundColor: AppColors.error),
            child: const Text('删除'),
          ),
        ],
      ),
    );
  }
}

// All four user-selectable statuses shown in 服药记录.
const _recordStatuses = {'taken', 'delayed', 'early', 'not_taken'};
// Statuses that mean the medication was actually taken (for today's completion).
const _takenStatuses = {'taken', 'delayed', 'early'};

String _recStatusLabel(String s) {
  switch (s) {
    case 'taken':
      return '已服用';
    case 'delayed':
      return '延迟服用';
    case 'early':
      return '提早服用';
    case 'not_taken':
      return '未服用';
    case 'missed':
      return '漏服';
    default:
      return s;
  }
}

Color _recStatusColor(String s) {
  switch (s) {
    case 'taken':
      return AppColors.success;
    case 'delayed':
      return AppColors.warning;
    case 'early':
      return AppColors.prescriptionTag;
    case 'not_taken':
      return AppColors.error;
    default:
      return AppColors.textSecondary;
  }
}

// '2026-06-07' → '6月7日'
String _chineseDate(String ymd) {
  final parts = ymd.split('-');
  if (parts.length == 3) {
    final m = int.tryParse(parts[1]);
    final d = int.tryParse(parts[2]);
    if (m != null && d != null) return '$m月$d日';
  }
  return ymd;
}

class _MedicationRecordList extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    final provider = context.watch<MedicationProvider>();

    // All four statuses (已服用/延迟服用/提早服用/未服用) across all days, newest
    // first; auto-generated 漏服 (missed) and un-acted pending slots are excluded.
    // (provider.records already excludes 永久删除 tombstones.) Display uses ONLY the
    // record's own snapshot columns — NEVER joined to the medications table.
    final records = provider.records.where((r) => _recordStatuses.contains(r.displayStatus)).toList()
      ..sort((a, b) {
        final byDate = b.displayDate.compareTo(a.displayDate);
        return byDate != 0 ? byDate : a.displayTime.compareTo(b.displayTime);
      });

    if (records.isEmpty) return const EmptyState(message: '暂无服药记录', icon: Icons.event_note_outlined);

    // Today completion (took it / scheduled today).
    final todayItems = provider.todayMedItems();
    final completedToday = todayItems.where((m) => _takenStatuses.contains(m.status)).length;

    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        if (todayItems.isNotEmpty) ...[
          AppCard(
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                const Text('今日完成', style: TextStyle(fontWeight: FontWeight.w600)),
                Text('$completedToday / ${todayItems.length}', style: const TextStyle(color: AppColors.primary, fontWeight: FontWeight.bold, fontSize: 16)),
              ],
            ),
          ),
          const SizedBox(height: 12),
        ],
        ...records.map((rec) {
          // Display uses ONLY the record's snapshot columns. Legacy rows with no
          // snapshot show their data as-is (possibly empty) — NO medications join.
          final recName = rec.recordedMedicationName;
          final recUnit = rec.recordedUnit;
          // "[dosage][unit]" shown exactly once (guard against a legacy row whose
          // dosage already embeds the unit, e.g. "2片" + "片").
          final recDose = (recUnit.isNotEmpty && rec.recordedDosage.endsWith(recUnit))
              ? rec.recordedDosage
              : '${rec.recordedDosage}$recUnit';
          final sc = _recStatusColor(rec.displayStatus);
          final st = _recStatusLabel(rec.displayStatus);
          // Tap to edit. Delete is ONLY available inside 编辑服药记录 (no swipe).
          return Card(
            margin: const EdgeInsets.only(bottom: 8),
            child: ListTile(
              onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => _MedicationRecordEditScreen(record: rec))),
              title: Text('$recName  $recDose', style: const TextStyle(fontWeight: FontWeight.w600)),
              subtitle: Text('${_chineseDate(rec.displayDate)}  ${rec.displayTime}'),
              trailing: Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                decoration: BoxDecoration(color: sc.withAlpha(25), borderRadius: BorderRadius.circular(12)),
                child: Text(st, style: TextStyle(color: sc, fontWeight: FontWeight.w600, fontSize: 13)),
              ),
            ),
          );
        }),
      ],
    );
  }
}

// ── 服药记录 新增 / 编辑 screen ─────────────────────────────────────────────────
// One screen for both: `record == null` → 新增服药记录 (保存 only); otherwise →
// 编辑服药记录 (保存 + 删除记录). All fields are freely editable in both.

const _editStatusOptions = [
  ('not_taken', '未服用'),
  ('taken', '已服用'),
  ('delayed', '延迟服用'),
  ('early', '提早服用'),
];

// 单位 options for 服药记录 (same set + style as 药品管理).
const _recordUnitOptions = ['mg', '片', 'ml'];

class _MedicationRecordEditScreen extends StatefulWidget {
  final MedicationRecord? record;   // null → 新增
  const _MedicationRecordEditScreen({this.record});

  @override
  State<_MedicationRecordEditScreen> createState() => _MedicationRecordEditScreenState();
}

class _MedicationRecordEditScreenState extends State<_MedicationRecordEditScreen> {
  late final TextEditingController _nameCtrl;
  late final TextEditingController _doseCtrl; // dosage number only (e.g. "2")
  late String _unit; // 'mg' | '片' | 'ml'
  late String _time; // HH:mm
  late String _date; // yyyy-MM-dd
  late String _status;

  bool get _isEdit => widget.record != null;

  static String _ymd(DateTime d) =>
      '${d.year}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';
  static String _hm(int h, int m) =>
      '${h.toString().padLeft(2, '0')}:${m.toString().padLeft(2, '0')}';

  // Splits a stored dosage into (number, unit). Handles legacy rows where the
  // unit was embedded in the dosage string (e.g. "2片") so the number field never
  // contains the unit — preventing a doubled "2片片" on re-save.
  static (String, String) _splitDose(String dosage, String unit) {
    final m = RegExp(r'^\s*([0-9.]+)\s*(\S*)\s*$').firstMatch(dosage);
    final number = m != null ? m.group(1)! : dosage.trim();
    final embedded = m != null ? m.group(2)!.trim() : '';
    return (number, unit.isNotEmpty ? unit : embedded);
  }

  @override
  void initState() {
    super.initState();
    final r = widget.record;
    if (r != null) {
      // Edit values come ONLY from the record's own snapshot columns — never a
      // medications-table join. Legacy rows show their data as-is (may be empty).
      final (number, unit) = _splitDose(r.recordedDosage, r.recordedUnit);
      _nameCtrl = TextEditingController(text: r.recordedMedicationName);
      _doseCtrl = TextEditingController(text: number);
      _unit = _recordUnitOptions.contains(unit) ? unit : '片';
      _time = r.displayTime;
      _date = r.displayDate;
      _status = r.displayStatus;
    } else {
      final now = DateTime.now();
      _nameCtrl = TextEditingController();
      _doseCtrl = TextEditingController();
      _unit = '片';
      _time = _hm(now.hour, now.minute);
      _date = _ymd(now);
      _status = 'taken';
    }
  }

  @override
  void dispose() {
    _nameCtrl.dispose();
    _doseCtrl.dispose();
    super.dispose();
  }

  Future<void> _pickDate() async {
    final init = DateTime.tryParse(_date) ?? DateTime.now();
    final picked = await showDatePicker(context: context, initialDate: init, firstDate: DateTime(2020), lastDate: DateTime.now());
    if (picked != null && mounted) setState(() => _date = _ymd(picked));
  }

  Future<void> _pickTime() async {
    final parts = _time.split(':');
    final init = TimeOfDay(
      hour: int.tryParse(parts.isNotEmpty ? parts[0] : '') ?? 8,
      minute: int.tryParse(parts.length > 1 ? parts[1] : '') ?? 0,
    );
    final picked = await showTimePicker(context: context, initialTime: init);
    if (picked != null && mounted) setState(() => _time = _hm(picked.hour, picked.minute));
  }

  Future<void> _save() async {
    final name = _nameCtrl.text.trim();
    if (name.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('请填写药品名称')));
      return;
    }
    final dose = _doseCtrl.text.trim();
    final prov = context.read<MedicationProvider>();
    final r = widget.record;
    // Manual 新增/编辑 is the single source of truth: operative fields AND the
    // snapshot fields are both set from what the user entered. Dosage number and
    // unit are stored SEPARATELY so display shows "[dosage][unit]" exactly once.
    // A manually-created record links to no medication (medication_id = -1).
    final rec = MedicationRecord(
      id: r?.id,
      medicationId: r?.medicationId ?? -1,
      scheduledTime: _time,
      actualTime: r?.actualTime,
      status: _status,
      date: _date,
      notes: r?.notes ?? '',
      recordedMedicationName: name,
      recordedDosage: dose,
      recordedUnit: _unit,
      recordedScheduledTime: _time,
      recordedDate: _date,
      recordedStatus: _status,
    );
    if (_isEdit) {
      await prov.updateRecord(rec);
    } else {
      await prov.addRecord(rec);
    }
    if (mounted) Navigator.pop(context);
  }

  void _confirmDelete() {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('删除记录'),
        content: const Text('确认删除这条服药记录？'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('取消')),
          ElevatedButton(
            onPressed: () async {
              Navigator.pop(ctx);
              await context.read<MedicationProvider>().deleteRecord(widget.record!.id!);
              if (mounted) Navigator.pop(context);
            },
            style: ElevatedButton.styleFrom(backgroundColor: AppColors.error),
            child: const Text('删除'),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(title: Text(_isEdit ? '编辑服药记录' : '新增服药记录')),
      body: Padding(
        padding: const EdgeInsets.fromLTRB(20, 20, 20, 0),
        child: SingleChildScrollView(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // 服用日期 (date picker)
              GestureDetector(
                onTap: _pickDate,
                child: AbsorbPointer(
                  child: TextField(
                    controller: TextEditingController(text: _date),
                    decoration: const InputDecoration(labelText: '服用日期', suffixIcon: Icon(Icons.calendar_today_outlined)),
                  ),
                ),
              ),
              const SizedBox(height: 12),
              // 药品名称 (free text)
              TextField(controller: _nameCtrl, decoration: const InputDecoration(labelText: '药品名称')),
              const SizedBox(height: 12),
              // 剂量 (number) + 单位 chips side by side.
              Row(crossAxisAlignment: CrossAxisAlignment.center, children: [
                Expanded(
                  child: TextField(
                    controller: _doseCtrl,
                    keyboardType: const TextInputType.numberWithOptions(decimal: true),
                    decoration: const InputDecoration(labelText: '剂量'),
                  ),
                ),
                const SizedBox(width: 12),
                ..._recordUnitOptions.map((u) => Padding(
                      padding: const EdgeInsets.only(left: 6),
                      child: OptionChip(label: u, selected: _unit == u, onSelected: () => setState(() => _unit = u)),
                    )),
              ]),
              const SizedBox(height: 12),
              // 服药时间 (time picker)
              GestureDetector(
                onTap: _pickTime,
                child: AbsorbPointer(
                  child: TextField(
                    controller: TextEditingController(text: _time),
                    decoration: const InputDecoration(labelText: '服药时间', suffixIcon: Icon(Icons.access_time)),
                  ),
                ),
              ),
              const SizedBox(height: 20),
              const Text('服用状态', style: TextStyle(fontSize: 15, fontWeight: FontWeight.w600)),
              const SizedBox(height: 10),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: _editStatusOptions.map((o) => OptionChip(
                      label: o.$2,
                      selected: _status == o.$1,
                      onSelected: () => setState(() => _status = o.$1),
                    )).toList(),
              ),
              const SizedBox(height: 24),
              ElevatedButton(onPressed: _save, child: const Text('保存')),
              // 删除记录 only in edit mode: red border + red text, 16px below 保存.
              if (_isEdit) ...[
                const SizedBox(height: 16),
                OutlinedButton(
                  onPressed: _confirmDelete,
                  style: OutlinedButton.styleFrom(foregroundColor: AppColors.error, side: const BorderSide(color: AppColors.error)),
                  child: const Text('删除记录'),
                ),
              ],
              SizedBox(height: MediaQuery.of(context).padding.bottom + 16),
            ],
          ),
        ),
      ),
    );
  }
}

class _AddMedicationSheet extends StatefulWidget {
  final Medication? existing;
  const _AddMedicationSheet({this.existing});

  @override
  State<_AddMedicationSheet> createState() => _AddMedicationSheetState();
}

// Preset 服药时间 options (multi-select); custom times can be added too.
const _presetMedTimes = ['09:00', '12:30', '20:00', '22:30'];

// 提醒设置 options (single-select): minutes-before-time → label.
const _reminderOffsetOptions = [
  (15, '提前15分钟提醒'),
  (10, '提前10分钟提醒'),
  (3, '提前3分钟提醒'),
  (0, '准时提醒'),
];

class _AddMedicationSheetState extends State<_AddMedicationSheet> {
  final _nameCtrl = TextEditingController();
  final _dosageCtrl = TextEditingController();
  String _unit = 'mg';
  String _type = 'prescription';
  final List<String> _times = [];
  int _reminderOffset = 0; // 准时提醒 by default
  final _notesCtrl = TextEditingController();

  void _toggleTime(String t) {
    setState(() => _times.contains(t) ? _times.remove(t) : _times.add(t));
  }

  @override
  void initState() {
    super.initState();
    final e = widget.existing;
    if (e != null) {
      _nameCtrl.text = e.name;
      _dosageCtrl.text = e.dosage;
      _unit = e.unit;
      _type = e.medicationType;
      _notesCtrl.text = e.notes;
      final scheds = context.read<MedicationProvider>().schedulesFor(e.id!);
      _times.addAll(scheds.map((s) => s.scheduledTime));
      if (scheds.isNotEmpty) _reminderOffset = scheds.first.reminderOffsetMinutes;
    }
  }

  @override
  void dispose() {
    _nameCtrl.dispose();
    _dosageCtrl.dispose();
    _notesCtrl.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (_nameCtrl.text.isEmpty || _dosageCtrl.text.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('请填写药品名称和剂量')));
      return;
    }
    if (_times.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('请选择至少一个服药时间')));
      return;
    }
    final med = Medication(
      id: widget.existing?.id,
      name: _nameCtrl.text,
      dosage: _dosageCtrl.text,
      unit: _unit,
      notes: _notesCtrl.text,
      medicationType: _type,
      createdAt: widget.existing?.createdAt ?? DateTime.now(),
    );
    final prov = context.read<MedicationProvider>();
    if (widget.existing == null) {
      await prov.addMedication(med, _times, reminderOffsetMinutes: _reminderOffset);
    } else {
      await prov.updateMedication(med, _times, reminderOffsetMinutes: _reminderOffset);
    }
    if (mounted) Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.fromLTRB(20, 20, 20, MediaQuery.of(context).viewInsets.bottom + 20),
      child: SingleChildScrollView(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(widget.existing == null ? '添加药品 / 补剂' : '编辑药品 / 补剂', style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
            const SizedBox(height: 16),
            Row(children: [
              Expanded(child: TextField(controller: _nameCtrl, decoration: const InputDecoration(labelText: '名称 *'))),
              const SizedBox(width: 10),
              Expanded(child: TextField(controller: _dosageCtrl, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: '剂量 *'))),
            ]),
            const SizedBox(height: 12),
            Row(children: [
              const Text('单位: ', style: TextStyle(fontSize: 14)),
              ...['mg', '片', 'ml'].map((u) => Padding(
                padding: const EdgeInsets.only(right: 8),
                child: OptionChip(label: u, selected: _unit == u, onSelected: () => setState(() => _unit = u)),
              )),
            ]),
            const SizedBox(height: 12),
            Row(children: [
              const Text('类型: ', style: TextStyle(fontSize: 14)),
              ...['prescription', 'supplement'].map((t) {
                final label = t == 'prescription' ? '💊 处方药' : '🌿 补剂';
                return Padding(
                  padding: const EdgeInsets.only(right: 8),
                  child: OptionChip(label: label, selected: _type == t, onSelected: () => setState(() => _type = t)),
                );
              }),
            ]),
            const SizedBox(height: 12),
            Row(
              children: [
                const Text('服药时间', style: TextStyle(fontSize: 14, fontWeight: FontWeight.w600)),
                const Spacer(),
                TextButton.icon(
                  icon: const Icon(Icons.add, size: 16),
                  label: const Text('添加时间'),
                  onPressed: () async {
                    final picked = await showTimePicker(context: context, initialTime: TimeOfDay.now());
                    if (picked != null && mounted) {
                      final t = '${picked.hour.toString().padLeft(2, '0')}:${picked.minute.toString().padLeft(2, '0')}';
                      setState(() { if (!_times.contains(t)) _times.add(t); });
                    }
                  },
                ),
              ],
            ),
            Builder(builder: (context) {
              final customTimes = _times.where((t) => !_presetMedTimes.contains(t)).toList()..sort();
              final displayTimes = [..._presetMedTimes, ...customTimes];
              return Wrap(
                spacing: 8,
                runSpacing: 8,
                children: displayTimes.map((t) {
                  final sel = _times.contains(t);
                  return FilterChip(
                    label: Text(t),
                    selected: sel,
                    onSelected: (_) => _toggleTime(t),
                    backgroundColor: const Color(0xFFE8E8E8),
                    selectedColor: AppColors.primary,
                    checkmarkColor: Colors.white,
                    labelStyle: TextStyle(
                      fontSize: 13,
                      color: sel ? Colors.white : const Color(0xFF333333),
                      fontWeight: sel ? FontWeight.w600 : FontWeight.normal,
                    ),
                    side: BorderSide(color: sel ? AppColors.primary : const Color(0xFFCCCCCC)),
                  );
                }).toList(),
              );
            }),
            const SizedBox(height: 16),
            const Text('提醒设置', style: TextStyle(fontSize: 14, fontWeight: FontWeight.w600)),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: _reminderOffsetOptions.map((o) => OptionChip(
                label: o.$2,
                selected: _reminderOffset == o.$1,
                onSelected: () => setState(() => _reminderOffset = o.$1),
              )).toList(),
            ),
            const SizedBox(height: 12),
            TextField(controller: _notesCtrl, decoration: const InputDecoration(labelText: '备注（可选）')),
            const SizedBox(height: 20),
            SaveButton(onPressed: _save),
          ],
        ),
      ),
    );
  }
}
