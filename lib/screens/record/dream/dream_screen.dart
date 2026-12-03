import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../../theme/app_theme.dart';
import '../../../providers/record_providers.dart';
import '../../../models/dream_record.dart';
import '../../../utils/date_utils.dart';
import '../../../widgets/common_widgets.dart';

const _dreamTags = ['噩梦', '普通', '美好', '模糊', '不记得'];

class DreamScreen extends StatefulWidget {
  const DreamScreen({super.key});
  @override
  State<DreamScreen> createState() => _DreamScreenState();
}

class _DreamScreenState extends State<DreamScreen> with SingleTickerProviderStateMixin {
  late TabController _tab;
  String _date = AppDateUtils.todayStr();
  final _contentCtrl = TextEditingController();
  String _tag = '普通';

  @override
  void initState() { super.initState(); _tab = TabController(length: 2, vsync: this); }
  @override
  void dispose() { _tab.dispose(); _contentCtrl.dispose(); super.dispose(); }

  Future<void> _save() async {
    if (_contentCtrl.text.isEmpty) { ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('请填写梦境内容'))); return; }
    await context.read<DreamProvider>().add(DreamRecord(date: _date, content: _contentCtrl.text, emotionTag: _tag, createdAt: DateTime.now()));
    if (mounted) { _contentCtrl.clear(); _tab.animateTo(1); }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('梦境记录'),
        bottom: TabBar(controller: _tab, indicatorColor: Colors.white, labelColor: Colors.white, unselectedLabelColor: Colors.white70, tabs: const [Tab(text: '记录'), Tab(text: '历史')]),
      ),
      body: TabBarView(controller: _tab, children: [
        SingleChildScrollView(padding: const EdgeInsets.all(16), child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          AppCard(child: DatePickerRow(label: '日期', value: _date, onTap: () async {
            final p = await showDatePicker(context: context, initialDate: DateTime.now(), firstDate: DateTime(2020), lastDate: DateTime.now());
            if (p != null && mounted) setState(() => _date = '${p.year}-${p.month.toString().padLeft(2,'0')}-${p.day.toString().padLeft(2,'0')}');
          })),
          const SizedBox(height: 12),
          AppCard(child: TextField(controller: _contentCtrl, maxLines: 6, decoration: const InputDecoration(hintText: '记录你的梦境内容、感受……', border: InputBorder.none))),
          const SizedBox(height: 12),
          AppCard(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            const Text('梦境情绪', style: TextStyle(fontSize: 15, fontWeight: FontWeight.w600)),
            const SizedBox(height: 10),
            Wrap(spacing: 8, runSpacing: 8, children: _dreamTags.map((t) => OptionChip(label: t, selected: _tag == t, onSelected: () => setState(() => _tag = t))).toList()),
          ])),
          const SizedBox(height: 20),
          SaveButton(onPressed: _save),
        ])),
        Consumer<DreamProvider>(builder: (ctx, prov, _) {
          if (prov.records.isEmpty) return const EmptyState(message: '还没有梦境记录', icon: Icons.nights_stay_outlined);
          return ListView.builder(padding: const EdgeInsets.all(16), itemCount: prov.records.length, itemBuilder: (c, i) {
            final r = prov.records[i];
            return Dismissible(
              key: Key('dream_${r.id}'),
              direction: DismissDirection.endToStart,
              background: Container(color: AppColors.error, alignment: Alignment.centerRight, padding: const EdgeInsets.only(right: 16), child: const Icon(Icons.delete, color: Colors.white)),
              onDismissed: (_) => context.read<DreamProvider>().delete(r.id!),
              child: Card(margin: const EdgeInsets.only(bottom: 10), child: ListTile(
                leading: const Icon(Icons.nights_stay, color: Color(0xFF1565C0)),
                title: Text(r.content.length > 50 ? '${r.content.substring(0, 50)}...' : r.content),
                subtitle: Text('${r.date}  ${r.emotionTag}'),
              )),
            );
          });
        }),
      ]),
    );
  }
}
