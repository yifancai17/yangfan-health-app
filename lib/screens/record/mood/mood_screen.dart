import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../../theme/app_theme.dart';
import '../../../providers/mood_provider.dart';
import '../../../models/mood_record.dart';
import '../../../utils/date_utils.dart';
import '../../../widgets/common_widgets.dart';

const _defaultTags = ['平静', '焦虑', '低落', '愉快', '烦躁', '疲惫', '希望感', '孤独', '感激'];

class MoodScreen extends StatefulWidget {
  const MoodScreen({super.key});

  @override
  State<MoodScreen> createState() => _MoodScreenState();
}

class _MoodScreenState extends State<MoodScreen> with SingleTickerProviderStateMixin {
  late TabController _tab;
  int _score = 5;
  final Set<String> _tags = {};
  final _notesCtrl = TextEditingController();
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    _tab = TabController(length: 2, vsync: this);
  }

  @override
  void dispose() {
    _tab.dispose();
    _notesCtrl.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    setState(() => _saving = true);
    final record = MoodRecord(score: _score, tags: _tags.toList(), notes: _notesCtrl.text, createdAt: DateTime.now());
    await context.read<MoodProvider>().add(record);
    if (mounted) {
      setState(() { _saving = false; _tags.clear(); _notesCtrl.clear(); _score = 5; });
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('情绪记录已保存'), backgroundColor: AppColors.success));
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('情绪记录'),
        bottom: TabBar(
          controller: _tab,
          indicatorColor: Colors.white,
          labelColor: Colors.white,
          unselectedLabelColor: Colors.white70,
          tabs: const [Tab(text: '打卡'), Tab(text: '历史')],
        ),
      ),
      body: TabBarView(
        controller: _tab,
        children: [_buildCheckin(), _buildHistory()],
      ),
    );
  }

  Widget _buildCheckin() {
    return SingleChildScrollView(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          AppCard(
            child: ScoreSlider(
              label: '情绪评分',
              value: _score,
              onChanged: (v) => setState(() => _score = v),
              lowLabel: '1 很差',
              highLabel: '10 很好',
            ),
          ),
          const SizedBox(height: 12),
          AppCard(
            child: MultiSelectChips(
              label: '情绪标签',
              options: _defaultTags,
              selected: _tags,
              onToggle: (t) => setState(() => _tags.contains(t) ? _tags.remove(t) : _tags.add(t)),
            ),
          ),
          const SizedBox(height: 12),
          AppCard(child: NotesField(controller: _notesCtrl, hint: '今天感觉怎么样？（可选）')),
          const SizedBox(height: 20),
          SaveButton(onPressed: _saving ? () {} : _save, label: _saving ? '保存中...' : '保存情绪记录'),
        ],
      ),
    );
  }

  Widget _buildHistory() {
    return Consumer<MoodProvider>(
      builder: (context, provider, _) {
        final records = provider.records;
        final last7 = provider.getLastNDays(7);
        final last30 = provider.getLastNDays(30);

        if (records.isEmpty) return const EmptyState(message: '还没有情绪记录\n去打一个卡吧', icon: Icons.mood_bad_outlined);

        return CustomScrollView(
          slivers: [
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  children: [
                    AppCard(child: _MoodLineChart(records: last7, title: '近7天情绪')),
                    const SizedBox(height: 12),
                    if (last30.isNotEmpty) AppCard(child: _TagBarChart(records: last30)),
                  ],
                ),
              ),
            ),
            SliverList(
              delegate: SliverChildBuilderDelegate(
                (context, i) => _MoodRecordTile(record: records[i]),
                childCount: records.length,
              ),
            ),
            const SliverToBoxAdapter(child: SizedBox(height: 24)),
          ],
        );
      },
    );
  }
}

class _MoodLineChart extends StatelessWidget {
  final List<MoodRecord> records;
  final String title;
  const _MoodLineChart({required this.records, required this.title});

  @override
  Widget build(BuildContext context) {
    if (records.isEmpty) return const SizedBox.shrink();
    final reversed = records.reversed.toList();
    final spots = reversed.asMap().entries.map((e) => FlSpot(e.key.toDouble(), e.value.score.toDouble())).toList();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(title, style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 14)),
        const SizedBox(height: 12),
        SizedBox(
          height: 120,
          child: LineChart(LineChartData(
            minY: 1, maxY: 10,
            gridData: FlGridData(show: true, getDrawingHorizontalLine: (_) => FlLine(color: AppColors.divider, strokeWidth: 0.5)),
            borderData: FlBorderData(show: false),
            titlesData: FlTitlesData(
              leftTitles: AxisTitles(sideTitles: SideTitles(showTitles: true, reservedSize: 24, getTitlesWidget: (v, _) => Text('${v.toInt()}', style: const TextStyle(fontSize: 10)))),
              bottomTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
              topTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
              rightTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
            ),
            lineBarsData: [LineChartBarData(
              spots: spots,
              isCurved: true,
              color: const Color(0xFFE91E63),
              barWidth: 2,
              dotData: FlDotData(show: spots.length <= 7),
              belowBarData: BarAreaData(show: true, color: const Color(0xFFE91E63).withAlpha(20)),
            )],
          )),
        ),
      ],
    );
  }
}

class _TagBarChart extends StatelessWidget {
  final List<MoodRecord> records;
  const _TagBarChart({required this.records});

  @override
  Widget build(BuildContext context) {
    final freq = <String, int>{};
    for (final r in records) {
      for (final t in r.tags) freq[t] = (freq[t] ?? 0) + 1;
    }
    if (freq.isEmpty) return const SizedBox.shrink();

    final sorted = freq.entries.toList()..sort((a, b) => b.value.compareTo(a.value));
    final top = sorted.take(6).toList();
    final maxVal = top.first.value.toDouble();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text('情绪标签频率（近30天）', style: TextStyle(fontWeight: FontWeight.w600, fontSize: 14)),
        const SizedBox(height: 12),
        SizedBox(
          height: 120,
          child: BarChart(BarChartData(
            alignment: BarChartAlignment.spaceAround,
            maxY: maxVal + 1,
            gridData: const FlGridData(show: false),
            borderData: FlBorderData(show: false),
            titlesData: FlTitlesData(
              bottomTitles: AxisTitles(sideTitles: SideTitles(
                showTitles: true, reservedSize: 20,
                getTitlesWidget: (v, _) {
                  final idx = v.toInt();
                  if (idx >= top.length) return const SizedBox.shrink();
                  return Text(top[idx].key, style: const TextStyle(fontSize: 9), overflow: TextOverflow.ellipsis);
                },
              )),
              leftTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
              topTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
              rightTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
            ),
            barGroups: top.asMap().entries.map((e) => BarChartGroupData(
              x: e.key,
              barRods: [BarChartRodData(toY: e.value.value.toDouble(), color: const Color(0xFFE91E63), width: 16, borderRadius: BorderRadius.circular(4))],
            )).toList(),
          )),
        ),
      ],
    );
  }
}

class _MoodRecordTile extends StatelessWidget {
  final MoodRecord record;
  const _MoodRecordTile({required this.record});

  @override
  Widget build(BuildContext context) {
    return Dismissible(
      key: Key('mood_${record.id}'),
      direction: DismissDirection.endToStart,
      background: Container(color: AppColors.error, alignment: Alignment.centerRight, padding: const EdgeInsets.only(right: 16), child: const Icon(Icons.delete, color: Colors.white)),
      onDismissed: (_) => context.read<MoodProvider>().delete(record.id!),
      child: ListTile(
        leading: CircleAvatar(
          backgroundColor: const Color(0xFFE91E63).withAlpha(25),
          child: Text('${record.score}', style: const TextStyle(color: Color(0xFFE91E63), fontWeight: FontWeight.bold)),
        ),
        title: record.tags.isEmpty ? const Text('无标签') : Text(record.tags.join(' · ')),
        subtitle: Text(AppDateUtils.formatDateTime(record.createdAt), style: const TextStyle(fontSize: 12)),
        trailing: record.notes.isNotEmpty ? const Icon(Icons.notes, size: 16, color: AppColors.textHint) : null,
      ),
    );
  }
}
