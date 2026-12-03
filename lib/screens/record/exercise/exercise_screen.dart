import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../../theme/app_theme.dart';
import '../../../providers/record_providers.dart';
import '../../../models/exercise_record.dart';
import '../../../utils/date_utils.dart';
import '../../../widgets/common_widgets.dart';

const _exerciseTypes = ['步行', '跑步', '骑行', '游泳', '瑜伽', '乒乓球', '篮球', '羽毛球', '普拉提', '健美操', '舞蹈', '其他'];

class ExerciseScreen extends StatelessWidget {
  const ExerciseScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final records = context.watch<ExerciseProvider>().records;
    final last7 = context.watch<ExerciseProvider>().getLastNDays(7);

    return Scaffold(
      appBar: AppBar(
        title: const Text('运动记录'),
        actions: [IconButton(icon: const Icon(Icons.add), onPressed: () => _openForm(context))],
      ),
      body: records.isEmpty
          ? const EmptyState(message: '还没有运动记录', icon: Icons.directions_run_outlined)
          : CustomScrollView(slivers: [
              SliverToBoxAdapter(child: Padding(padding: const EdgeInsets.all(16), child: AppCard(child: _ExerciseChart(records: last7)))),
              SliverList(delegate: SliverChildBuilderDelegate(
                (ctx, i) {
                  final r = records[i];
                  return Dismissible(
                    key: Key('ex_${r.id}'),
                    direction: DismissDirection.endToStart,
                    background: Container(color: AppColors.error, alignment: Alignment.centerRight, padding: const EdgeInsets.only(right: 16), child: const Icon(Icons.delete, color: Colors.white)),
                    onDismissed: (_) => context.read<ExerciseProvider>().delete(r.id!),
                    child: ListTile(
                      leading: const Icon(Icons.directions_run, color: Color(0xFFFF6D00)),
                      title: Text(r.type, style: const TextStyle(fontWeight: FontWeight.w600)),
                      subtitle: Text('${r.durationMinutes}分钟  ${r.date}'),
                      trailing: r.notes.isNotEmpty ? const Icon(Icons.notes, size: 16, color: AppColors.textHint) : null,
                    ),
                  );
                },
                childCount: records.length,
              )),
              const SliverToBoxAdapter(child: SizedBox(height: 24)),
            ]),
    );
  }

  void _openForm(BuildContext context) {
    showModalBottomSheet(
      context: context, isScrollControlled: true,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(20))),
      builder: (_) => const _ExerciseForm(),
    );
  }
}

class _ExerciseChart extends StatelessWidget {
  final List<ExerciseRecord> records;
  const _ExerciseChart({required this.records});

  @override
  Widget build(BuildContext context) {
    if (records.isEmpty) return const Text('暂无近7天运动数据', style: TextStyle(color: AppColors.textSecondary));
    final byDate = <String, int>{};
    for (final r in records) byDate[r.date] = (byDate[r.date] ?? 0) + r.durationMinutes;
    final sorted = byDate.entries.toList()..sort((a, b) => a.key.compareTo(b.key));

    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      const Text('近7天运动时长（分钟）', style: TextStyle(fontWeight: FontWeight.w600, fontSize: 14)),
      const SizedBox(height: 12),
      SizedBox(height: 100, child: BarChart(BarChartData(
        alignment: BarChartAlignment.spaceAround,
        gridData: const FlGridData(show: false),
        borderData: FlBorderData(show: false),
        titlesData: FlTitlesData(
          bottomTitles: AxisTitles(sideTitles: SideTitles(showTitles: true, reservedSize: 18, getTitlesWidget: (v, _) {
            final i = v.toInt();
            if (i >= sorted.length) return const SizedBox.shrink();
            return Text(sorted[i].key.substring(5), style: const TextStyle(fontSize: 9));
          })),
          leftTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
          topTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
          rightTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
        ),
        barGroups: sorted.asMap().entries.map((e) => BarChartGroupData(
          x: e.key,
          barRods: [BarChartRodData(toY: e.value.value.toDouble(), color: const Color(0xFFFF6D00), width: 16, borderRadius: BorderRadius.circular(4))],
        )).toList(),
      ))),
    ]);
  }
}

class _ExerciseForm extends StatefulWidget {
  const _ExerciseForm();
  @override
  State<_ExerciseForm> createState() => _ExerciseFormState();
}

class _ExerciseFormState extends State<_ExerciseForm> {
  String _date = AppDateUtils.todayStr();
  String _type = '步行';
  final _durationCtrl = TextEditingController();
  final _notesCtrl = TextEditingController();

  @override
  void dispose() { _durationCtrl.dispose(); _notesCtrl.dispose(); super.dispose(); }

  Future<void> _save() async {
    final dur = int.tryParse(_durationCtrl.text);
    if (dur == null || dur <= 0) { ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('请填写运动时长'))); return; }
    await context.read<ExerciseProvider>().add(ExerciseRecord(date: _date, type: _type, durationMinutes: dur, notes: _notesCtrl.text, createdAt: DateTime.now()));
    if (mounted) Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.fromLTRB(20, 20, 20, MediaQuery.of(context).viewInsets.bottom + 20),
      child: SingleChildScrollView(child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
        const Text('记录运动', style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
        const SizedBox(height: 16),
        DatePickerRow(label: '日期', value: _date, onTap: () async {
          final p = await showDatePicker(context: context, initialDate: DateTime.now(), firstDate: DateTime(2020), lastDate: DateTime.now());
          if (p != null && mounted) setState(() => _date = '${p.year}-${p.month.toString().padLeft(2,'0')}-${p.day.toString().padLeft(2,'0')}');
        }),
        const SizedBox(height: 12),
        const Text('运动类型', style: TextStyle(fontSize: 15, fontWeight: FontWeight.w600)),
        const SizedBox(height: 8),
        Wrap(spacing: 8, runSpacing: 8, children: _exerciseTypes.map((t) => OptionChip(label: t, selected: _type == t, onSelected: () => setState(() => _type = t))).toList()),
        const SizedBox(height: 12),
        TextField(controller: _durationCtrl, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: '时长（分钟） *', suffixText: '分钟')),
        const SizedBox(height: 12),
        NotesField(controller: _notesCtrl),
        const SizedBox(height: 20),
        SaveButton(onPressed: _save),
      ])),
    );
  }
}
