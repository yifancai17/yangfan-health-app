import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../../theme/app_theme.dart';
import '../../../providers/record_providers.dart';
import '../../../models/compulsive_record.dart';
import '../../../utils/date_utils.dart';
import '../../../widgets/common_widgets.dart';

class CompulsiveBehaviorScreen extends StatefulWidget {
  const CompulsiveBehaviorScreen({super.key});
  @override
  State<CompulsiveBehaviorScreen> createState() => _CompulsiveBehaviorScreenState();
}

class _CompulsiveBehaviorScreenState extends State<CompulsiveBehaviorScreen> with SingleTickerProviderStateMixin {
  late TabController _tab;
  String _date = AppDateUtils.todayStr();
  int _distress = 5;
  final _contentCtrl = TextEditingController();

  @override
  void initState() { super.initState(); _tab = TabController(length: 2, vsync: this); }
  @override
  void dispose() { _tab.dispose(); _contentCtrl.dispose(); super.dispose(); }

  Future<void> _save() async {
    await context.read<CompulsiveBehaviorProvider>().add(CompulsiveBehaviorRecord(date: _date, distressLevel: _distress, content: _contentCtrl.text, createdAt: DateTime.now()));
    if (mounted) { _contentCtrl.clear(); _tab.animateTo(1); }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('强迫行为记录'),
        bottom: TabBar(controller: _tab, indicatorColor: Colors.white, labelColor: Colors.white, unselectedLabelColor: Colors.white70, tabs: const [Tab(text: '记录'), Tab(text: '历史')]),
      ),
      body: TabBarView(controller: _tab, children: [
        SingleChildScrollView(padding: const EdgeInsets.all(16), child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          AppCard(child: DatePickerRow(label: '日期', value: _date, onTap: () async {
            final p = await showDatePicker(context: context, initialDate: DateTime.now(), firstDate: DateTime(2020), lastDate: DateTime.now());
            if (p != null && mounted) setState(() => _date = '${p.year}-${p.month.toString().padLeft(2,'0')}-${p.day.toString().padLeft(2,'0')}');
          })),
          const SizedBox(height: 12),
          AppCard(child: TextField(controller: _contentCtrl, maxLines: 5, decoration: const InputDecoration(hintText: '记录今天出现的强迫行为、频率、持续时间……', border: InputBorder.none))),
          const SizedBox(height: 12),
          AppCard(child: ScoreSlider(label: '困扰程度', value: _distress, onChanged: (v) => setState(() => _distress = v), lowLabel: '1 轻微', highLabel: '10 严重')),
          const SizedBox(height: 20),
          SaveButton(onPressed: _save),
        ])),
        Consumer<CompulsiveBehaviorProvider>(builder: (ctx, prov, _) {
          if (prov.records.isEmpty) return const EmptyState(message: '还没有强迫行为记录', icon: Icons.loop_outlined);
          return ListView.builder(padding: const EdgeInsets.all(16), itemCount: prov.records.length, itemBuilder: (c, i) {
            final r = prov.records[i];
            return Dismissible(
              key: Key('cb_${r.id}'),
              direction: DismissDirection.endToStart,
              background: Container(color: AppColors.error, alignment: Alignment.centerRight, padding: const EdgeInsets.only(right: 16), child: const Icon(Icons.delete, color: Colors.white)),
              onDismissed: (_) => context.read<CompulsiveBehaviorProvider>().delete(r.id!),
              child: Card(margin: const EdgeInsets.only(bottom: 10), child: ListTile(
                leading: CircleAvatar(backgroundColor: const Color(0xFFC62828).withAlpha(25), child: Text('${r.distressLevel}', style: const TextStyle(color: Color(0xFFC62828), fontWeight: FontWeight.bold))),
                title: Text(r.content.isEmpty ? '无描述' : (r.content.length > 50 ? '${r.content.substring(0, 50)}...' : r.content)),
                subtitle: Text(r.date),
              )),
            );
          });
        }),
      ]),
    );
  }
}
