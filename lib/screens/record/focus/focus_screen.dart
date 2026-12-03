import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../../theme/app_theme.dart';
import '../../../providers/record_providers.dart';
import '../../../models/focus_record.dart';
import '../../../utils/date_utils.dart';
import '../../../widgets/common_widgets.dart';

const _taskOptions = ['全部完成', '部分完成', '基本未完成'];

class FocusScreen extends StatefulWidget {
  const FocusScreen({super.key});
  @override
  State<FocusScreen> createState() => _FocusScreenState();
}

class _FocusScreenState extends State<FocusScreen>
    with SingleTickerProviderStateMixin {
  late TabController _tab;
  String _date = AppDateUtils.todayStr();
  int _focusScore = 6;
  String _taskCompletion = '部分完成';
  final _distractionCtrl = TextEditingController();
  final _notesCtrl = TextEditingController();

  @override
  void initState() {
    super.initState();
    _tab = TabController(length: 2, vsync: this);
  }

  @override
  void dispose() {
    _tab.dispose();
    _distractionCtrl.dispose();
    _notesCtrl.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    await context.read<FocusProvider>().add(FocusRecord(
          date: _date,
          focusScore: _focusScore,
          taskCompletion: _taskCompletion,
          distractionCount: int.tryParse(_distractionCtrl.text),
          notes: _notesCtrl.text,
          createdAt: DateTime.now(),
        ));
    if (mounted) {
      _distractionCtrl.clear();
      _notesCtrl.clear();
      _tab.animateTo(1);
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('专注力记录已保存'), backgroundColor: AppColors.success),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('专注力记录'),
        bottom: TabBar(
          controller: _tab,
          indicatorColor: Colors.white,
          labelColor: Colors.white,
          unselectedLabelColor: Colors.white70,
          tabs: const [Tab(text: '记录'), Tab(text: '历史')],
        ),
      ),
      body: TabBarView(
        controller: _tab,
        children: [_buildForm(), _buildHistory()],
      ),
    );
  }

  Widget _buildForm() {
    return SingleChildScrollView(
      padding: const EdgeInsets.all(16),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        AppCard(
          child: DatePickerRow(
            label: '日期',
            value: _date,
            onTap: () async {
              final p = await showDatePicker(
                context: context,
                initialDate: DateTime.now(),
                firstDate: DateTime(2020),
                lastDate: DateTime.now(),
              );
              if (p != null && mounted) {
                setState(() => _date =
                    '${p.year}-${p.month.toString().padLeft(2, '0')}-${p.day.toString().padLeft(2, '0')}');
              }
            },
          ),
        ),
        const SizedBox(height: 12),
        AppCard(
          child: ScoreSlider(
            label: '专注力评分',
            value: _focusScore,
            onChanged: (v) => setState(() => _focusScore = v),
            lowLabel: '1 完全无法专注',
            highLabel: '10 高度专注',
          ),
        ),
        const SizedBox(height: 12),
        AppCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text('任务完成情况',
                  style: TextStyle(fontSize: 15, fontWeight: FontWeight.w600)),
              const SizedBox(height: 10),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: _taskOptions
                    .map((o) => OptionChip(
                          label: o,
                          selected: _taskCompletion == o,
                          onSelected: () =>
                              setState(() => _taskCompletion = o),
                        ))
                    .toList(),
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),
        AppCard(
          child: TextField(
            controller: _distractionCtrl,
            keyboardType: TextInputType.number,
            decoration: const InputDecoration(
              labelText: '分心次数（可选）',
              hintText: '今天大概被打断了几次？',
              border: InputBorder.none,
            ),
          ),
        ),
        const SizedBox(height: 12),
        AppCard(
          child: NotesField(
            controller: _notesCtrl,
            hint: '记录今天专注时的状态、影响因素……',
          ),
        ),
        const SizedBox(height: 20),
        SaveButton(onPressed: _save),
      ]),
    );
  }

  Widget _buildHistory() {
    return Consumer<FocusProvider>(
      builder: (context, prov, _) {
        if (prov.records.isEmpty) {
          return const EmptyState(
            message: '还没有专注力记录',
            icon: Icons.center_focus_strong_outlined,
          );
        }
        final last7 = prov.getLastNDays(7);
        final rev = last7.reversed.toList();
        final spots = rev
            .asMap()
            .entries
            .map((e) => FlSpot(e.key.toDouble(), e.value.focusScore.toDouble()))
            .toList();

        return CustomScrollView(
          slivers: [
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: AppCard(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text('近7天专注力',
                          style: TextStyle(
                              fontWeight: FontWeight.w600, fontSize: 14)),
                      const SizedBox(height: 12),
                      if (spots.length >= 2)
                        SizedBox(
                          height: 120,
                          child: LineChart(LineChartData(
                            minY: 1,
                            maxY: 10,
                            gridData: FlGridData(
                              show: true,
                              getDrawingHorizontalLine: (_) => FlLine(
                                  color: AppColors.divider, strokeWidth: 0.5),
                            ),
                            borderData: FlBorderData(show: false),
                            titlesData: FlTitlesData(
                              leftTitles: AxisTitles(
                                sideTitles: SideTitles(
                                  showTitles: true,
                                  reservedSize: 24,
                                  getTitlesWidget: (v, _) => Text(
                                      v.toInt().toString(),
                                      style: const TextStyle(fontSize: 10)),
                                ),
                              ),
                              bottomTitles: const AxisTitles(
                                  sideTitles:
                                      SideTitles(showTitles: false)),
                              topTitles: const AxisTitles(
                                  sideTitles:
                                      SideTitles(showTitles: false)),
                              rightTitles: const AxisTitles(
                                  sideTitles:
                                      SideTitles(showTitles: false)),
                            ),
                            lineBarsData: [
                              LineChartBarData(
                                spots: spots,
                                isCurved: true,
                                color: const Color(0xFF0277BD),
                                barWidth: 2,
                                dotData: const FlDotData(show: true),
                                belowBarData: BarAreaData(
                                    show: true,
                                    color: const Color(0xFF0277BD)
                                        .withAlpha(20)),
                              ),
                            ],
                          )),
                        )
                      else
                        const Text('记录更多数据后显示趋势图',
                            style: TextStyle(
                                color: AppColors.textSecondary,
                                fontSize: 13)),
                    ],
                  ),
                ),
              ),
            ),
            SliverList(
              delegate: SliverChildBuilderDelegate(
                (ctx, i) {
                  final r = prov.records[i];
                  return Dismissible(
                    key: Key('focus_${r.id}'),
                    direction: DismissDirection.endToStart,
                    background: Container(
                      color: AppColors.error,
                      alignment: Alignment.centerRight,
                      padding: const EdgeInsets.only(right: 16),
                      child: const Icon(Icons.delete, color: Colors.white),
                    ),
                    onDismissed: (_) =>
                        context.read<FocusProvider>().delete(r.id!),
                    child: ListTile(
                      leading: CircleAvatar(
                        backgroundColor:
                            const Color(0xFF0277BD).withAlpha(25),
                        child: Text(
                          '${r.focusScore}',
                          style: const TextStyle(
                              color: Color(0xFF0277BD),
                              fontWeight: FontWeight.bold),
                        ),
                      ),
                      title: Text(r.taskCompletion,
                          style: const TextStyle(fontWeight: FontWeight.w600)),
                      subtitle: Text(
                          '${r.date}${r.distractionCount != null ? "  分心${r.distractionCount}次" : ""}'),
                      trailing: r.notes.isNotEmpty
                          ? const Icon(Icons.notes,
                              size: 16, color: AppColors.textHint)
                          : null,
                    ),
                  );
                },
                childCount: prov.records.length,
              ),
            ),
            const SliverToBoxAdapter(child: SizedBox(height: 24)),
          ],
        );
      },
    );
  }
}
