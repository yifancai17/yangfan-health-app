import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../../theme/app_theme.dart';
import '../../../providers/record_providers.dart';
import '../../../models/social_activity.dart';
import '../../../utils/date_utils.dart';
import '../../../widgets/common_widgets.dart';

const _outdoorTypes = ['散步', '公园', '短途旅行', '购物', '其他'];
const _companions = ['独自', '家人', '朋友', '其他'];

class OutdoorActivityScreen extends StatefulWidget {
  const OutdoorActivityScreen({super.key});
  @override
  State<OutdoorActivityScreen> createState() => _OutdoorActivityScreenState();
}

class _OutdoorActivityScreenState extends State<OutdoorActivityScreen> with SingleTickerProviderStateMixin {
  late TabController _tab;
  String _date = AppDateUtils.todayStr();
  final _destCtrl = TextEditingController();
  final Set<String> _types = {};
  String _companion = '独自';
  int _mood = 7;
  final _notesCtrl = TextEditingController();

  @override
  void initState() { super.initState(); _tab = TabController(length: 2, vsync: this); }
  @override
  void dispose() { _tab.dispose(); _destCtrl.dispose(); _notesCtrl.dispose(); super.dispose(); }

  Future<void> _save() async {
    await context.read<OutdoorActivityProvider>().add(OutdoorActivity(
      date: _date, destination: _destCtrl.text, activityTypes: _types.toList(),
      companion: _companion, moodScore: _mood, notes: _notesCtrl.text, createdAt: DateTime.now(),
    ));
    if (mounted) { _types.clear(); _destCtrl.clear(); _notesCtrl.clear(); _tab.animateTo(1); }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('出游活动记录'),
        bottom: TabBar(controller: _tab, indicatorColor: Colors.white, labelColor: Colors.white, unselectedLabelColor: Colors.white70, tabs: const [Tab(text: '记录'), Tab(text: '历史')]),
      ),
      body: TabBarView(controller: _tab, children: [
        SingleChildScrollView(padding: const EdgeInsets.all(16), child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          AppCard(child: DatePickerRow(label: '日期', value: _date, onTap: () async {
            final p = await showDatePicker(context: context, initialDate: DateTime.now(), firstDate: DateTime(2020), lastDate: DateTime.now());
            if (p != null && mounted) setState(() => _date = '${p.year}-${p.month.toString().padLeft(2,'0')}-${p.day.toString().padLeft(2,'0')}');
          })),
          const SizedBox(height: 12),
          AppCard(child: TextField(controller: _destCtrl, decoration: const InputDecoration(labelText: '目的地（可选）', border: InputBorder.none))),
          const SizedBox(height: 12),
          AppCard(child: MultiSelectChips(label: '出游类型', options: _outdoorTypes, selected: _types, onToggle: (t) => setState(() => _types.contains(t) ? _types.remove(t) : _types.add(t)))),
          const SizedBox(height: 12),
          AppCard(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            const Text('同行人', style: TextStyle(fontSize: 15, fontWeight: FontWeight.w600)),
            const SizedBox(height: 8),
            Wrap(spacing: 8, runSpacing: 8, children: _companions.map((c) => OptionChip(label: c, selected: _companion == c, onSelected: () => setState(() => _companion = c))).toList()),
          ])),
          const SizedBox(height: 12),
          AppCard(child: ScoreSlider(label: '心情评分', value: _mood, onChanged: (v) => setState(() => _mood = v), lowLabel: '1 很差', highLabel: '10 很好')),
          const SizedBox(height: 12),
          AppCard(child: NotesField(controller: _notesCtrl)),
          const SizedBox(height: 20),
          SaveButton(onPressed: _save),
        ])),
        Consumer<OutdoorActivityProvider>(builder: (ctx, prov, _) {
          if (prov.records.isEmpty) return const EmptyState(message: '还没有出游活动记录', icon: Icons.map_outlined);
          return ListView.builder(padding: const EdgeInsets.all(16), itemCount: prov.records.length, itemBuilder: (c, i) {
            final r = prov.records[i];
            return Dismissible(
              key: Key('oa_${r.id}'),
              direction: DismissDirection.endToStart,
              background: Container(color: AppColors.error, alignment: Alignment.centerRight, padding: const EdgeInsets.only(right: 16), child: const Icon(Icons.delete, color: Colors.white)),
              onDismissed: (_) => context.read<OutdoorActivityProvider>().delete(r.id!),
              child: Card(margin: const EdgeInsets.only(bottom: 10), child: ListTile(
                leading: const Icon(Icons.map, color: Color(0xFF558B2F)),
                title: Text(r.destination.isNotEmpty ? r.destination : (r.activityTypes.isEmpty ? '出游活动' : r.activityTypes.join(' · '))),
                subtitle: Text('${r.date}  ${r.companion}  心情:${r.moodScore}'),
              )),
            );
          });
        }),
      ]),
    );
  }
}
