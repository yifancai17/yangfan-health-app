import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../../theme/app_theme.dart';
import '../../../providers/record_providers.dart';
import '../../../models/hallucination_record.dart';
import '../../../utils/date_utils.dart';
import '../../../widgets/common_widgets.dart';

const _hallucinationTypes = ['听幻觉', '视幻觉', '嗅幻觉', '触幻觉', '其他'];

class HallucinationScreen extends StatefulWidget {
  const HallucinationScreen({super.key});
  @override
  State<HallucinationScreen> createState() => _HallucinationScreenState();
}

class _HallucinationScreenState extends State<HallucinationScreen> with SingleTickerProviderStateMixin {
  late TabController _tab;
  String _date = AppDateUtils.todayStr();
  final Set<String> _types = {};
  int _severity = 5;
  final _contentCtrl = TextEditingController();

  @override
  void initState() { super.initState(); _tab = TabController(length: 2, vsync: this); }
  @override
  void dispose() { _tab.dispose(); _contentCtrl.dispose(); super.dispose(); }

  Future<void> _save() async {
    await context.read<HallucinationProvider>().add(HallucinationRecord(date: _date, types: _types.toList(), severity: _severity, content: _contentCtrl.text, createdAt: DateTime.now()));
    if (mounted) { _types.clear(); _contentCtrl.clear(); _tab.animateTo(1); }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('幻觉记录'),
        bottom: TabBar(controller: _tab, indicatorColor: Colors.white, labelColor: Colors.white, unselectedLabelColor: Colors.white70, tabs: const [Tab(text: '记录'), Tab(text: '历史')]),
      ),
      body: TabBarView(controller: _tab, children: [
        SingleChildScrollView(padding: const EdgeInsets.all(16), child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          AppCard(child: DatePickerRow(label: '日期', value: _date, onTap: () async {
            final p = await showDatePicker(context: context, initialDate: DateTime.now(), firstDate: DateTime(2020), lastDate: DateTime.now());
            if (p != null && mounted) setState(() => _date = '${p.year}-${p.month.toString().padLeft(2,'0')}-${p.day.toString().padLeft(2,'0')}');
          })),
          const SizedBox(height: 12),
          AppCard(child: MultiSelectChips(label: '幻觉类型', options: _hallucinationTypes, selected: _types, onToggle: (t) => setState(() => _types.contains(t) ? _types.remove(t) : _types.add(t)))),
          const SizedBox(height: 12),
          AppCard(child: ScoreSlider(label: '严重程度', value: _severity, onChanged: (v) => setState(() => _severity = v), lowLabel: '1 轻微', highLabel: '10 严重')),
          const SizedBox(height: 12),
          AppCard(child: TextField(controller: _contentCtrl, maxLines: 5, decoration: const InputDecoration(hintText: '描述今天的幻觉内容、频率、影响程度……', border: InputBorder.none))),
          const SizedBox(height: 20),
          SaveButton(onPressed: _save),
        ])),
        Consumer<HallucinationProvider>(builder: (ctx, prov, _) {
          if (prov.records.isEmpty) return const EmptyState(message: '还没有幻觉记录', icon: Icons.visibility_outlined);
          return ListView.builder(padding: const EdgeInsets.all(16), itemCount: prov.records.length, itemBuilder: (c, i) {
            final r = prov.records[i];
            return Dismissible(
              key: Key('hal_${r.id}'),
              direction: DismissDirection.endToStart,
              background: Container(color: AppColors.error, alignment: Alignment.centerRight, padding: const EdgeInsets.only(right: 16), child: const Icon(Icons.delete, color: Colors.white)),
              onDismissed: (_) => context.read<HallucinationProvider>().delete(r.id!),
              child: Card(margin: const EdgeInsets.only(bottom: 10), child: ListTile(
                leading: CircleAvatar(backgroundColor: const Color(0xFF6D4C41).withAlpha(25), child: Text('${r.severity}', style: const TextStyle(color: Color(0xFF6D4C41), fontWeight: FontWeight.bold))),
                title: Text(r.types.isEmpty ? '未分类' : r.types.join(' · ')),
                subtitle: Text(r.date),
              )),
            );
          });
        }),
      ]),
    );
  }
}
