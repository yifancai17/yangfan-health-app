import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../../theme/app_theme.dart';
import '../../../providers/record_providers.dart';
import '../../../models/social_activity.dart';
import '../../../utils/date_utils.dart';
import '../../../widgets/common_widgets.dart';

const _socialTypes = ['朋友聚会', '家庭聚餐', '线上聊天', '社群活动', '其他'];

class SocialActivityScreen extends StatefulWidget {
  const SocialActivityScreen({super.key});
  @override
  State<SocialActivityScreen> createState() => _SocialActivityScreenState();
}

class _SocialActivityScreenState extends State<SocialActivityScreen> with SingleTickerProviderStateMixin {
  late TabController _tab;
  String _date = AppDateUtils.todayStr();
  final Set<String> _types = {};
  final _peopleCtrl = TextEditingController();
  int _mood = 7;
  final _notesCtrl = TextEditingController();

  @override
  void initState() { super.initState(); _tab = TabController(length: 2, vsync: this); }
  @override
  void dispose() { _tab.dispose(); _peopleCtrl.dispose(); _notesCtrl.dispose(); super.dispose(); }

  Future<void> _save() async {
    await context.read<SocialActivityProvider>().add(SocialActivity(
      date: _date, activityTypes: _types.toList(),
      peopleCount: int.tryParse(_peopleCtrl.text),
      moodScore: _mood, notes: _notesCtrl.text, createdAt: DateTime.now(),
    ));
    if (mounted) { _types.clear(); _peopleCtrl.clear(); _notesCtrl.clear(); _tab.animateTo(1); }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('社交活动记录'),
        bottom: TabBar(controller: _tab, indicatorColor: Colors.white, labelColor: Colors.white, unselectedLabelColor: Colors.white70, tabs: const [Tab(text: '记录'), Tab(text: '历史')]),
      ),
      body: TabBarView(controller: _tab, children: [
        SingleChildScrollView(padding: const EdgeInsets.all(16), child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          AppCard(child: DatePickerRow(label: '日期', value: _date, onTap: () async {
            final p = await showDatePicker(context: context, initialDate: DateTime.now(), firstDate: DateTime(2020), lastDate: DateTime.now());
            if (p != null && mounted) setState(() => _date = '${p.year}-${p.month.toString().padLeft(2,'0')}-${p.day.toString().padLeft(2,'0')}');
          })),
          const SizedBox(height: 12),
          AppCard(child: MultiSelectChips(label: '活动类型', options: _socialTypes, selected: _types, onToggle: (t) => setState(() => _types.contains(t) ? _types.remove(t) : _types.add(t)))),
          const SizedBox(height: 12),
          AppCard(child: TextField(controller: _peopleCtrl, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: '参与人数（可选）', border: InputBorder.none))),
          const SizedBox(height: 12),
          AppCard(child: ScoreSlider(label: '心情评分', value: _mood, onChanged: (v) => setState(() => _mood = v), lowLabel: '1 很差', highLabel: '10 很好')),
          const SizedBox(height: 12),
          AppCard(child: NotesField(controller: _notesCtrl)),
          const SizedBox(height: 20),
          SaveButton(onPressed: _save),
        ])),
        Consumer<SocialActivityProvider>(builder: (ctx, prov, _) {
          if (prov.records.isEmpty) return const EmptyState(message: '还没有社交活动记录', icon: Icons.people_outline);
          return ListView.builder(padding: const EdgeInsets.all(16), itemCount: prov.records.length, itemBuilder: (c, i) {
            final r = prov.records[i];
            return Dismissible(
              key: Key('sa_${r.id}'),
              direction: DismissDirection.endToStart,
              background: Container(color: AppColors.error, alignment: Alignment.centerRight, padding: const EdgeInsets.only(right: 16), child: const Icon(Icons.delete, color: Colors.white)),
              onDismissed: (_) => context.read<SocialActivityProvider>().delete(r.id!),
              child: Card(margin: const EdgeInsets.only(bottom: 10), child: ListTile(
                leading: const Icon(Icons.people, color: Color(0xFF00838F)),
                title: Text(r.activityTypes.isEmpty ? '社交活动' : r.activityTypes.join(' · ')),
                subtitle: Text('${r.date}  心情:${r.moodScore}${r.peopleCount != null ? "  ${r.peopleCount}人" : ""}'),
              )),
            );
          });
        }),
      ]),
    );
  }
}
