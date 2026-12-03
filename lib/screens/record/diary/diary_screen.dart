import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../../theme/app_theme.dart';
import '../../../providers/record_providers.dart';
import '../../../models/diary_entry.dart';
import '../../../utils/date_utils.dart';
import '../../../widgets/common_widgets.dart';

class DiaryScreen extends StatefulWidget {
  const DiaryScreen({super.key});
  @override
  State<DiaryScreen> createState() => _DiaryScreenState();
}

class _DiaryScreenState extends State<DiaryScreen> {
  String _search = '';

  @override
  Widget build(BuildContext context) {
    final entries = context.watch<DiaryProvider>().entries;
    final filtered = _search.isEmpty
        ? entries
        : entries.where((e) => e.content.toLowerCase().contains(_search.toLowerCase())).toList();

    return Scaffold(
      appBar: AppBar(
        title: const Text('日记'),
        actions: [IconButton(icon: const Icon(Icons.add), onPressed: () => _openEditor(context, null))],
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.all(12),
            child: TextField(
              decoration: InputDecoration(
                hintText: '搜索日记...',
                prefixIcon: const Icon(Icons.search),
                contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
              ),
              onChanged: (v) => setState(() => _search = v),
            ),
          ),
          Expanded(
            child: filtered.isEmpty
                ? const EmptyState(message: '还没有日记\n点击右上角 + 新建', icon: Icons.book_outlined)
                : ListView.builder(
                    padding: const EdgeInsets.symmetric(horizontal: 16),
                    itemCount: filtered.length,
                    itemBuilder: (ctx, i) => _DiaryTile(
                      entry: filtered[i],
                      onTap: () => _openEditor(context, filtered[i]),
                      onDelete: () => context.read<DiaryProvider>().delete(filtered[i].id!),
                    ),
                  ),
          ),
        ],
      ),
    );
  }

  void _openEditor(BuildContext context, DiaryEntry? existing) {
    Navigator.push(context, MaterialPageRoute(builder: (_) => _DiaryEditorScreen(existing: existing)));
  }
}

class _DiaryTile extends StatelessWidget {
  final DiaryEntry entry;
  final VoidCallback onTap;
  final VoidCallback onDelete;
  const _DiaryTile({required this.entry, required this.onTap, required this.onDelete});

  @override
  Widget build(BuildContext context) {
    final preview = entry.content.trim().replaceAll('\n', ' ');
    return Card(
      margin: const EdgeInsets.only(bottom: 10),
      child: ListTile(
        onTap: onTap,
        title: Text(preview.length > 60 ? '${preview.substring(0, 60)}...' : preview, maxLines: 2),
        subtitle: Text(AppDateUtils.formatDateTime(entry.createdAt), style: const TextStyle(fontSize: 12)),
        trailing: IconButton(icon: const Icon(Icons.delete_outline, color: AppColors.error), onPressed: onDelete),
      ),
    );
  }
}

class _DiaryEditorScreen extends StatefulWidget {
  final DiaryEntry? existing;
  const _DiaryEditorScreen({this.existing});

  @override
  State<_DiaryEditorScreen> createState() => _DiaryEditorScreenState();
}

class _DiaryEditorScreenState extends State<_DiaryEditorScreen> {
  late final TextEditingController _ctrl;

  @override
  void initState() {
    super.initState();
    _ctrl = TextEditingController(text: widget.existing?.content ?? '');
  }

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    final text = _ctrl.text.trim();
    if (text.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('日记内容不能为空')),
      );
      return;
    }
    final now = DateTime.now();
    if (widget.existing != null) {
      await context.read<DiaryProvider>().update(DiaryEntry(
        id: widget.existing!.id,
        content: text,
        moodScore: widget.existing!.moodScore,
        moodTags: widget.existing!.moodTags,
        imagePaths: widget.existing!.imagePaths,
        createdAt: widget.existing!.createdAt,
        updatedAt: now,
      ));
    } else {
      await context.read<DiaryProvider>().add(DiaryEntry(content: text, createdAt: now, updatedAt: now));
    }
    if (mounted) Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(widget.existing != null ? '编辑日记' : '新建日记'),
        actions: [IconButton(icon: const Icon(Icons.check), onPressed: _save)],
      ),
      body: Padding(
        padding: const EdgeInsets.all(16),
        child: TextField(
          controller: _ctrl,
          maxLines: null,
          expands: true,
          textAlignVertical: TextAlignVertical.top,
          decoration: const InputDecoration(
            hintText: '今天发生了什么……',
            border: InputBorder.none,
            contentPadding: EdgeInsets.zero,
          ),
          style: const TextStyle(fontSize: 16, height: 1.8),
        ),
      ),
    );
  }
}
