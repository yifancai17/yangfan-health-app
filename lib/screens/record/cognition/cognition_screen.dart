import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../../theme/app_theme.dart';
import '../../../providers/record_providers.dart';
import '../../../models/cognition_record.dart';
import '../../../utils/date_utils.dart';
import '../../../widgets/common_widgets.dart';

class CognitionScreen extends StatefulWidget {
  const CognitionScreen({super.key});
  @override
  State<CognitionScreen> createState() => _CognitionScreenState();
}

class _CognitionScreenState extends State<CognitionScreen> with SingleTickerProviderStateMixin {
  late TabController _tab;
  String _date = AppDateUtils.todayStr();
  int _score = 5;
  final _contentCtrl = TextEditingController();

  @override
  void initState() { super.initState(); _tab = TabController(length: 2, vsync: this); }
  @override
  void dispose() { _tab.dispose(); _contentCtrl.dispose(); super.dispose(); }

  Future<void> _save() async {
    await context.read<CognitionProvider>().add(CognitionRecord(date: _date, score: _score, content: _contentCtrl.text, createdAt: DateTime.now()));
    if (mounted) { _contentCtrl.clear(); _tab.animateTo(1); }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('认知功能记录'),
        bottom: TabBar(controller: _tab, indicatorColor: Colors.white, labelColor: Colors.white, unselectedLabelColor: Colors.white70, tabs: const [Tab(text: '记录'), Tab(text: '历史')]),
      ),
      body: TabBarView(controller: _tab, children: [
        SingleChildScrollView(padding: const EdgeInsets.all(16), child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          AppCard(child: DatePickerRow(label: '日期', value: _date, onTap: () async {
            final p = await showDatePicker(context: context, initialDate: DateTime.now(), firstDate: DateTime(2020), lastDate: DateTime.now());
            if (p != null && mounted) setState(() => _date = '${p.year}-${p.month.toString().padLeft(2,'0')}-${p.day.toString().padLeft(2,'0')}');
          })),
          const SizedBox(height: 12),
          AppCard(child: ScoreSlider(label: '认知功能评分', value: _score, onChanged: (v) => setState(() => _score = v), lowLabel: '1 极差', highLabel: '10 极好')),
          const SizedBox(height: 12),
          AppCard(child: TextField(controller: _contentCtrl, maxLines: 5, decoration: const InputDecoration(hintText: '记录今天的注意力、记忆力、思维清晰度……', border: InputBorder.none))),
          const SizedBox(height: 20),
          SaveButton(onPressed: _save),
        ])),
        Consumer<CognitionProvider>(builder: (ctx, prov, _) {
          if (prov.records.isEmpty) return const EmptyState(message: '还没有认知功能记录', icon: Icons.psychology_outlined);
          final rev = prov.records.reversed.toList().take(7).toList().reversed.toList();
          final spots = rev.asMap().entries.map((e) => FlSpot(e.key.toDouble(), e.value.score.toDouble())).toList();
          return CustomScrollView(slivers: [
            SliverToBoxAdapter(child: Padding(padding: const EdgeInsets.all(16), child: AppCard(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              const Text('近7天认知功能', style: TextStyle(fontWeight: FontWeight.w600, fontSize: 14)),
              const SizedBox(height: 12),
              SizedBox(height: 120, child: LineChart(LineChartData(
                minY: 1, maxY: 10,
                gridData: const FlGridData(show: true, drawVerticalLine: false, horizontalInterval: 3),
                borderData: FlBorderData(show: false),
                titlesData: FlTitlesData(
                  show: true,
                  leftTitles: AxisTitles(
                    sideTitles: SideTitles(
                      showTitles: true,
                      interval: 3,
                      reservedSize: 26,
                      getTitlesWidget: (value, meta) => Padding(
                        padding: const EdgeInsets.only(right: 4),
                        child: Text(value.toInt().toString(), style: const TextStyle(fontSize: 10, color: AppColors.textSecondary)),
                      ),
                    ),
                  ),
                  rightTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
                  topTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
                  bottomTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
                ),
                lineBarsData: [LineChartBarData(spots: spots, isCurved: true, color: const Color(0xFF2E7D32), barWidth: 2, dotData: const FlDotData(show: true))],
              ))),
            ])))),
            SliverList(delegate: SliverChildBuilderDelegate(
              (c, i) {
                final r = prov.records[i];
                return Dismissible(
                  key: Key('cog_${r.id}'),
                  direction: DismissDirection.endToStart,
                  background: Container(color: AppColors.error, alignment: Alignment.centerRight, padding: const EdgeInsets.only(right: 16), child: const Icon(Icons.delete, color: Colors.white)),
                  onDismissed: (_) => context.read<CognitionProvider>().delete(r.id!),
                  child: ListTile(
                    leading: CircleAvatar(backgroundColor: const Color(0xFF2E7D32).withAlpha(25), child: Text('${r.score}', style: const TextStyle(color: Color(0xFF2E7D32), fontWeight: FontWeight.bold))),
                    title: Text(r.content.isEmpty ? '无描述' : (r.content.length > 50 ? '${r.content.substring(0, 50)}...' : r.content)),
                    subtitle: Text(r.date),
                  ),
                );
              },
              childCount: prov.records.length,
            )),
            const SliverToBoxAdapter(child: SizedBox(height: 24)),
          ]);
        }),
      ]),
    );
  }
}
