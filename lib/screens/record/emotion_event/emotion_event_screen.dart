import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../../theme/app_theme.dart';
import '../../../providers/record_providers.dart';
import '../../../models/emotion_event.dart';
import '../../../utils/date_utils.dart';
import '../../../widgets/common_widgets.dart';

const _eventTypes = ['争吵', '被批评', '突发事件', '关系冲突', '工作压力', '身体不适', '其他'];
const _copingMethods = ['深呼吸', '离开现场', '倾诉', '和解', '哭泣', '睡觉', '通宵', '什么都没做', '其他'];

class EmotionEventScreen extends StatefulWidget {
  const EmotionEventScreen({super.key});
  @override
  State<EmotionEventScreen> createState() => _EmotionEventScreenState();
}

class _EmotionEventScreenState extends State<EmotionEventScreen> with SingleTickerProviderStateMixin {
  late TabController _tab;
  String _date = AppDateUtils.todayStr();
  final Set<String> _eventTypes2 = {};
  int _intensity = 5;
  final _durationCtrl = TextEditingController();
  final Set<String> _copingMethods2 = {};
  final _contentCtrl = TextEditingController();

  @override
  void initState() { super.initState(); _tab = TabController(length: 2, vsync: this); }
  @override
  void dispose() { _tab.dispose(); _durationCtrl.dispose(); _contentCtrl.dispose(); super.dispose(); }

  Future<void> _save() async {
    await context.read<EmotionEventProvider>().add(EmotionEvent(
      date: _date,
      eventTypes: _eventTypes2.toList(),
      intensity: _intensity,
      durationMinutes: int.tryParse(_durationCtrl.text),
      copingMethods: _copingMethods2.toList(),
      content: _contentCtrl.text,
      createdAt: DateTime.now(),
    ));
    if (mounted) { _eventTypes2.clear(); _copingMethods2.clear(); _contentCtrl.clear(); _durationCtrl.clear(); _tab.animateTo(1); }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('情绪事件记录'),
        bottom: TabBar(controller: _tab, indicatorColor: Colors.white, labelColor: Colors.white, unselectedLabelColor: Colors.white70, tabs: const [Tab(text: '记录'), Tab(text: '历史')]),
      ),
      body: TabBarView(controller: _tab, children: [
        SingleChildScrollView(padding: const EdgeInsets.all(16), child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          AppCard(child: DatePickerRow(label: '日期时间', value: _date, onTap: () async {
            final p = await showDatePicker(context: context, initialDate: DateTime.now(), firstDate: DateTime(2020), lastDate: DateTime.now());
            if (p != null && mounted) setState(() => _date = '${p.year}-${p.month.toString().padLeft(2,'0')}-${p.day.toString().padLeft(2,'0')}');
          })),
          const SizedBox(height: 12),
          AppCard(child: MultiSelectChips(label: '事件类型', options: _eventTypes, selected: _eventTypes2, onToggle: (t) => setState(() => _eventTypes2.contains(t) ? _eventTypes2.remove(t) : _eventTypes2.add(t)))),
          const SizedBox(height: 12),
          AppCard(child: ScoreSlider(label: '情绪强度', value: _intensity, onChanged: (v) => setState(() => _intensity = v), lowLabel: '1 轻微', highLabel: '10 强烈')),
          const SizedBox(height: 12),
          AppCard(child: TextField(controller: _durationCtrl, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: '持续时间（分钟，可选）', suffixText: '分钟', border: InputBorder.none))),
          const SizedBox(height: 12),
          AppCard(child: MultiSelectChips(label: '事后处理方式', options: _copingMethods, selected: _copingMethods2, onToggle: (t) => setState(() => _copingMethods2.contains(t) ? _copingMethods2.remove(t) : _copingMethods2.add(t)))),
          const SizedBox(height: 12),
          AppCard(child: TextField(controller: _contentCtrl, maxLines: 4, decoration: const InputDecoration(hintText: '描述事件经过（可选）', border: InputBorder.none))),
          const SizedBox(height: 20),
          SaveButton(onPressed: _save),
        ])),
        Consumer<EmotionEventProvider>(builder: (ctx, prov, _) {
          if (prov.records.isEmpty) return const EmptyState(message: '还没有情绪事件记录', icon: Icons.bolt_outlined);
          return ListView.builder(padding: const EdgeInsets.all(16), itemCount: prov.records.length, itemBuilder: (c, i) {
            final r = prov.records[i];
            return Dismissible(
              key: Key('ee_${r.id}'),
              direction: DismissDirection.endToStart,
              background: Container(color: AppColors.error, alignment: Alignment.centerRight, padding: const EdgeInsets.only(right: 16), child: const Icon(Icons.delete, color: Colors.white)),
              onDismissed: (_) => context.read<EmotionEventProvider>().delete(r.id!),
              child: Card(margin: const EdgeInsets.only(bottom: 10), child: ListTile(
                leading: CircleAvatar(backgroundColor: const Color(0xFFF57C00).withAlpha(25), child: Text('${r.intensity}', style: const TextStyle(color: Color(0xFFF57C00), fontWeight: FontWeight.bold))),
                title: Text(r.eventTypes.isEmpty ? '未分类事件' : r.eventTypes.join(' · ')),
                subtitle: Text('${r.date}${r.durationMinutes != null ? "  ${r.durationMinutes}分钟" : ""}'),
              )),
            );
          });
        }),
      ]),
    );
  }
}
