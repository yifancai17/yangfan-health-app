import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../../theme/app_theme.dart';
import '../../../providers/record_providers.dart';
import '../../../models/mania_record.dart';
import '../../../utils/date_utils.dart';
import '../../../widgets/common_widgets.dart';

const _sleepReductionOptions = [
  '正常',
  '比平时少1-2小时',
  '少3小时以上',
  '几乎不需要睡眠',
];

const _maniaColor = Color(0xFFE65100);

class ManiaScreen extends StatefulWidget {
  const ManiaScreen({super.key});
  @override
  State<ManiaScreen> createState() => _ManiaScreenState();
}

class _ManiaScreenState extends State<ManiaScreen>
    with SingleTickerProviderStateMixin {
  late TabController _tab;
  String _date = AppDateUtils.todayStr();
  int _energy = 5;
  int _euphoria = 5;
  String _sleepReduction = '正常';
  final _racingCtrl = TextEditingController();
  final _impulsiveCtrl = TextEditingController();

  @override
  void initState() {
    super.initState();
    _tab = TabController(length: 2, vsync: this);
  }

  @override
  void dispose() {
    _tab.dispose();
    _racingCtrl.dispose();
    _impulsiveCtrl.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    await context.read<ManiaProvider>().add(ManiaRecord(
          date: _date,
          energyScore: _energy,
          euphoriaScore: _euphoria,
          sleepReduction: _sleepReduction,
          racingThoughts: _racingCtrl.text,
          impulsiveBehavior: _impulsiveCtrl.text,
          createdAt: DateTime.now(),
        ));
    if (mounted) {
      _racingCtrl.clear();
      _impulsiveCtrl.clear();
      _tab.animateTo(1);
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
            content: Text('躁狂状态记录已保存'),
            backgroundColor: AppColors.success),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('躁狂状态记录'),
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
            label: '精力/活动水平',
            value: _energy,
            onChanged: (v) => setState(() => _energy = v),
            lowLabel: '1 极度低落',
            highLabel: '10 精力充沛',
          ),
        ),
        const SizedBox(height: 12),
        AppCard(
          child: ScoreSlider(
            label: '情绪高涨程度',
            value: _euphoria,
            onChanged: (v) => setState(() => _euphoria = v),
            lowLabel: '1 情绪低落',
            highLabel: '10 极度高涨',
          ),
        ),
        const SizedBox(height: 12),
        AppCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text('睡眠变化',
                  style: TextStyle(fontSize: 15, fontWeight: FontWeight.w600)),
              const SizedBox(height: 10),
              ..._sleepReductionOptions.map((o) {
                final selected = _sleepReduction == o;
                return GestureDetector(
                  onTap: () => setState(() => _sleepReduction = o),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(vertical: 5),
                    child: Row(children: [
                      Icon(
                        selected
                            ? Icons.radio_button_checked
                            : Icons.radio_button_unchecked,
                        color: selected ? _maniaColor : AppColors.textSecondary,
                        size: 20,
                      ),
                      const SizedBox(width: 10),
                      Text(
                        o,
                        style: TextStyle(
                          color: selected ? _maniaColor : AppColors.textPrimary,
                          fontWeight: selected
                              ? FontWeight.w600
                              : FontWeight.normal,
                        ),
                      ),
                    ]),
                  ),
                );
              }),
            ],
          ),
        ),
        const SizedBox(height: 12),
        AppCard(
          child: TextField(
            controller: _racingCtrl,
            maxLines: 4,
            decoration: const InputDecoration(
              hintText: '记录今天脑子里快速涌现的想法……',
              labelText: '思维奔逸（可选）',
              border: InputBorder.none,
              alignLabelWithHint: true,
            ),
          ),
        ),
        const SizedBox(height: 12),
        AppCard(
          child: TextField(
            controller: _impulsiveCtrl,
            maxLines: 4,
            decoration: const InputDecoration(
              hintText: '记录今天是否有冲动消费、冲动决策或其他冲动行为……',
              labelText: '冲动行为（可选）',
              border: InputBorder.none,
              alignLabelWithHint: true,
            ),
          ),
        ),
        const SizedBox(height: 20),
        SaveButton(onPressed: _save),
      ]),
    );
  }

  Widget _buildHistory() {
    return Consumer<ManiaProvider>(
      builder: (context, prov, _) {
        if (prov.records.isEmpty) {
          return const EmptyState(
            message: '还没有躁狂状态记录',
            icon: Icons.electric_bolt_outlined,
          );
        }

        final last7 = prov.getLastNDays(7);
        final rev = last7.reversed.toList();
        final energySpots = rev
            .asMap()
            .entries
            .map((e) =>
                FlSpot(e.key.toDouble(), e.value.energyScore.toDouble()))
            .toList();
        final euphoriaSpots = rev
            .asMap()
            .entries
            .map((e) =>
                FlSpot(e.key.toDouble(), e.value.euphoriaScore.toDouble()))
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
                      const Text('近7天状态趋势',
                          style: TextStyle(
                              fontWeight: FontWeight.w600, fontSize: 14)),
                      const SizedBox(height: 12),
                      if (energySpots.length >= 2)
                        SizedBox(
                          height: 120,
                          child: LineChart(LineChartData(
                            minY: 1,
                            maxY: 10,
                            gridData: FlGridData(
                              show: true,
                              getDrawingHorizontalLine: (_) => FlLine(
                                  color: AppColors.divider,
                                  strokeWidth: 0.5),
                            ),
                            borderData: FlBorderData(show: false),
                            titlesData: FlTitlesData(
                              leftTitles: AxisTitles(
                                sideTitles: SideTitles(
                                  showTitles: true,
                                  reservedSize: 24,
                                  getTitlesWidget: (v, _) => Text(
                                      v.toInt().toString(),
                                      style:
                                          const TextStyle(fontSize: 10)),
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
                                spots: energySpots,
                                isCurved: true,
                                color: _maniaColor,
                                barWidth: 2,
                                dotData: const FlDotData(show: true),
                              ),
                              LineChartBarData(
                                spots: euphoriaSpots,
                                isCurved: true,
                                color: AppColors.accent,
                                barWidth: 2,
                                dotData: const FlDotData(show: false),
                                dashArray: [4, 4],
                              ),
                            ],
                          )),
                        )
                      else
                        const Text('记录更多数据后显示趋势图',
                            style: TextStyle(
                                color: AppColors.textSecondary,
                                fontSize: 13)),
                      const SizedBox(height: 8),
                      Row(children: [
                        _Legend(color: _maniaColor, label: '精力'),
                        const SizedBox(width: 16),
                        _Legend(color: AppColors.accent, label: '情绪高涨'),
                      ]),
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
                    key: Key('mania_${r.id}'),
                    direction: DismissDirection.endToStart,
                    background: Container(
                      color: AppColors.error,
                      alignment: Alignment.centerRight,
                      padding: const EdgeInsets.only(right: 16),
                      child: const Icon(Icons.delete, color: Colors.white),
                    ),
                    onDismissed: (_) =>
                        context.read<ManiaProvider>().delete(r.id!),
                    child: Card(
                      margin: const EdgeInsets.symmetric(
                          horizontal: 16, vertical: 4),
                      child: Padding(
                        padding: const EdgeInsets.all(12),
                        child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(children: [
                                Text(r.date,
                                    style: const TextStyle(
                                        fontWeight: FontWeight.w600,
                                        fontSize: 14)),
                                const Spacer(),
                                _ScoreBadge(
                                    label: '精力',
                                    value: r.energyScore,
                                    color: _maniaColor),
                                const SizedBox(width: 6),
                                _ScoreBadge(
                                    label: '情绪',
                                    value: r.euphoriaScore,
                                    color: AppColors.accent),
                              ]),
                              const SizedBox(height: 4),
                              Text('睡眠：${r.sleepReduction}',
                                  style: const TextStyle(
                                      fontSize: 13,
                                      color: AppColors.textSecondary)),
                              if (r.racingThoughts.isNotEmpty) ...[
                                const SizedBox(height: 4),
                                Text(
                                  r.racingThoughts.length > 60
                                      ? '${r.racingThoughts.substring(0, 60)}...'
                                      : r.racingThoughts,
                                  style: const TextStyle(fontSize: 13),
                                ),
                              ],
                            ]),
                      ),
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

class _Legend extends StatelessWidget {
  final Color color;
  final String label;
  const _Legend({required this.color, required this.label});

  @override
  Widget build(BuildContext context) => Row(children: [
        Container(width: 12, height: 3, color: color),
        const SizedBox(width: 4),
        Text(label,
            style: const TextStyle(
                fontSize: 11, color: AppColors.textSecondary)),
      ]);
}

class _ScoreBadge extends StatelessWidget {
  final String label;
  final int value;
  final Color color;
  const _ScoreBadge(
      {required this.label, required this.value, required this.color});

  @override
  Widget build(BuildContext context) => Container(
        padding:
            const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
        decoration: BoxDecoration(
          color: color.withAlpha(25),
          borderRadius: BorderRadius.circular(12),
        ),
        child: Text('$label $value',
            style: TextStyle(
                color: color,
                fontSize: 12,
                fontWeight: FontWeight.w600)),
      );
}
