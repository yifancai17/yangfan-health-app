import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../../theme/app_theme.dart';
import '../../../providers/sleep_provider.dart';
import '../../../models/sleep_record.dart';
import '../../../utils/date_utils.dart';
import '../../../widgets/common_widgets.dart';

class SleepScreen extends StatefulWidget {
  const SleepScreen({super.key});
  @override
  State<SleepScreen> createState() => _SleepScreenState();
}

class _SleepScreenState extends State<SleepScreen> with SingleTickerProviderStateMixin {
  late TabController _tab;
  String _sleepTime = '22:30';
  String _wakeTime = '06:30';
  bool _earlyWake = false;
  int _quality = 7;
  final _notesCtrl = TextEditingController();

  @override
  void initState() { super.initState(); _tab = TabController(length: 2, vsync: this); }
  @override
  void dispose() { _tab.dispose(); _notesCtrl.dispose(); super.dispose(); }

  int get _durationMinutes {
    final s = _sleepTime.split(':');
    final w = _wakeTime.split(':');
    final sleepMins = int.parse(s[0]) * 60 + int.parse(s[1]);
    var wakeMins = int.parse(w[0]) * 60 + int.parse(w[1]);
    if (wakeMins <= sleepMins) wakeMins += 24 * 60;
    return wakeMins - sleepMins;
  }

  Future<void> _pickTime(bool isSleep) async {
    final init = isSleep ? _sleepTime : _wakeTime;
    final parts = init.split(':');
    final picked = await showTimePicker(
      context: context,
      initialTime: TimeOfDay(hour: int.parse(parts[0]), minute: int.parse(parts[1])),
    );
    if (picked != null && mounted) {
      final str = '${picked.hour.toString().padLeft(2,'0')}:${picked.minute.toString().padLeft(2,'0')}';
      setState(() => isSleep ? _sleepTime = str : _wakeTime = str);
    }
  }

  Future<void> _save() async {
    final record = SleepRecord(
      date: AppDateUtils.todayStr(),
      sleepTime: _sleepTime,
      wakeTime: _wakeTime,
      durationMinutes: _durationMinutes,
      earlyWake: _earlyWake ? 1 : 0,
      qualityScore: _quality,
      notes: _notesCtrl.text,
      createdAt: DateTime.now(),
    );
    await context.read<SleepProvider>().add(record);
    if (mounted) {
      _notesCtrl.clear();
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('睡眠记录已保存'), backgroundColor: AppColors.success));
      _tab.animateTo(1);
    }
  }

  @override
  Widget build(BuildContext context) {
    final dur = _durationMinutes;
    return Scaffold(
      appBar: AppBar(
        title: const Text('睡眠记录'),
        bottom: TabBar(controller: _tab, indicatorColor: Colors.white, labelColor: Colors.white, unselectedLabelColor: Colors.white70, tabs: const [Tab(text: '记录'), Tab(text: '历史')]),
      ),
      body: TabBarView(controller: _tab, children: [
        SingleChildScrollView(
          padding: const EdgeInsets.all(16),
          child: Column(children: [
            AppCard(child: Column(children: [
              GestureDetector(onTap: () => _pickTime(true), child: _TimeRow(label: '入睡时间', time: _sleepTime)),
              const Divider(height: 20),
              GestureDetector(onTap: () => _pickTime(false), child: _TimeRow(label: '起床时间', time: _wakeTime)),
              const Divider(height: 20),
              Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
                const Text('睡眠时长', style: TextStyle(color: AppColors.textSecondary)),
                Text('${dur ~/ 60}小时${dur % 60}分钟', style: const TextStyle(fontWeight: FontWeight.bold, color: AppColors.primary, fontSize: 16)),
              ]),
            ])),
            const SizedBox(height: 12),
            AppCard(child: Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
              const Text('是否早醒', style: TextStyle(fontSize: 15, fontWeight: FontWeight.w600)),
              Switch(value: _earlyWake, onChanged: (v) => setState(() => _earlyWake = v), activeThumbColor: AppColors.primary),
            ])),
            const SizedBox(height: 12),
            AppCard(child: ScoreSlider(label: '睡眠质量', value: _quality, onChanged: (v) => setState(() => _quality = v), lowLabel: '1 很差', highLabel: '10 很好')),
            const SizedBox(height: 12),
            AppCard(child: NotesField(controller: _notesCtrl)),
            const SizedBox(height: 20),
            SaveButton(onPressed: _save),
          ]),
        ),
        _SleepHistory(),
      ]),
    );
  }
}

class _TimeRow extends StatelessWidget {
  final String label;
  final String time;
  const _TimeRow({required this.label, required this.time});

  @override
  Widget build(BuildContext context) => Row(
    mainAxisAlignment: MainAxisAlignment.spaceBetween,
    children: [
      Text(label, style: const TextStyle(color: AppColors.textSecondary, fontSize: 14)),
      Row(children: [
        Text(time, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 18)),
        const SizedBox(width: 6),
        const Icon(Icons.access_time, size: 16, color: AppColors.textSecondary),
      ]),
    ],
  );
}

class _SleepHistory extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    final provider = context.watch<SleepProvider>();
    final records = provider.records;
    if (records.isEmpty) return const EmptyState(message: '还没有睡眠记录', icon: Icons.bedtime_outlined);

    final last7 = provider.getLastNDays(7);

    return CustomScrollView(slivers: [
      SliverToBoxAdapter(child: Padding(padding: const EdgeInsets.all(16), child: AppCard(child: _SleepChart(records: last7)))),
      SliverList(delegate: SliverChildBuilderDelegate(
        (ctx, i) {
          final r = records[i];
          return Dismissible(
            key: Key('sleep_${r.id}'),
            direction: DismissDirection.endToStart,
            background: Container(color: AppColors.error, alignment: Alignment.centerRight, padding: const EdgeInsets.only(right: 16), child: const Icon(Icons.delete, color: Colors.white)),
            onDismissed: (_) => context.read<SleepProvider>().delete(r.id!),
            child: ListTile(
              leading: const Icon(Icons.bedtime, color: Color(0xFF7C4DFF)),
              title: Text('${r.sleepTime} → ${r.wakeTime}'),
              subtitle: Text('${r.durationMinutes ~/ 60}h${r.durationMinutes % 60}m  质量:${r.qualityScore}  ${r.earlyWake == 1 ? '早醒' : ''}'),
              trailing: Text(r.date, style: const TextStyle(fontSize: 12, color: AppColors.textSecondary)),
            ),
          );
        },
        childCount: records.length,
      )),
      const SliverToBoxAdapter(child: SizedBox(height: 24)),
    ]);
  }
}

class _SleepChart extends StatelessWidget {
  final List<SleepRecord> records;
  const _SleepChart({required this.records});

  @override
  Widget build(BuildContext context) {
    if (records.isEmpty) return const SizedBox.shrink();
    final rev = records.reversed.toList();
    final durSpots = rev.asMap().entries.map((e) => FlSpot(e.key.toDouble(), e.value.durationMinutes / 60)).toList();
    final qualSpots = rev.asMap().entries.map((e) => FlSpot(e.key.toDouble(), e.value.qualityScore.toDouble())).toList();

    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      const Text('近7天睡眠', style: TextStyle(fontWeight: FontWeight.w600, fontSize: 14)),
      const SizedBox(height: 12),
      SizedBox(height: 200, child: LineChart(LineChartData(
        minY: 6,
        maxY: 14,
        gridData: FlGridData(show: true, horizontalInterval: 1, getDrawingHorizontalLine: (_) => FlLine(color: AppColors.divider, strokeWidth: 0.5)),
        borderData: FlBorderData(show: false),
        titlesData: FlTitlesData(
          // Y axis: one label per hour from 6 to 14.
          leftTitles: AxisTitles(sideTitles: SideTitles(showTitles: true, interval: 1, reservedSize: 28, getTitlesWidget: (v, _) {
            if (v < 6 || v > 14 || v != v.roundToDouble()) return const SizedBox.shrink();
            return Text(v.toInt().toString(), style: const TextStyle(fontSize: 10));
          })),
          bottomTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
          topTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
          rightTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
        ),
        // Tapping a point shows two lines: 时长 (purple, "10h30m"/"8h") + 质量 (orange, "质量: 7.0").
        lineTouchData: LineTouchData(
          touchTooltipData: LineTouchTooltipData(
            getTooltipColor: (_) => Colors.black87,
            getTooltipItems: (spots) => spots.map((s) {
              final i = s.x.toInt();
              if (s.barIndex == 0) {
                final m = (i >= 0 && i < rev.length) ? rev[i].durationMinutes : (s.y * 60).round();
                final h = m ~/ 60;
                final mm = m % 60;
                return LineTooltipItem(
                  mm == 0 ? '${h}h' : '${h}h${mm}m',
                  const TextStyle(color: Color(0xFF7C4DFF), fontWeight: FontWeight.w600, fontSize: 12),
                );
              }
              final q = (i >= 0 && i < rev.length) ? rev[i].qualityScore : s.y.round();
              return LineTooltipItem(
                '质量: ${q.toDouble().toStringAsFixed(1)}',
                const TextStyle(color: Colors.orange, fontWeight: FontWeight.w600, fontSize: 12),
              );
            }).toList(),
          ),
        ),
        lineBarsData: [
          LineChartBarData(spots: durSpots, isCurved: true, color: const Color(0xFF7C4DFF), barWidth: 2, dotData: const FlDotData(show: true)),
          LineChartBarData(spots: qualSpots, isCurved: true, color: AppColors.accent, barWidth: 2, dotData: const FlDotData(show: false), dashArray: [4, 4]),
        ],
      ))),
      const SizedBox(height: 6),
      Row(children: [
        _Legend(color: const Color(0xFF7C4DFF), label: '时长(h)'),
        const SizedBox(width: 16),
        _Legend(color: AppColors.accent, label: '质量'),
      ]),
    ]);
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
    Text(label, style: const TextStyle(fontSize: 11, color: AppColors.textSecondary)),
  ]);
}
