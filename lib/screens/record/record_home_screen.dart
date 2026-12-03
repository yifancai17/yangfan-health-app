import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../../theme/app_theme.dart';
import '../../providers/user_provider.dart';
import '../../providers/mood_provider.dart';
import '../../providers/medication_provider.dart';
import '../../utils/disease_utils.dart';
import '../../widgets/common_widgets.dart';
import 'mood/mood_screen.dart';
import 'medication/medication_screen.dart';
import 'sleep/sleep_screen.dart';
import 'diary/diary_screen.dart';
import 'appointment/appointment_screen.dart';
import 'exercise/exercise_screen.dart';
import 'dream/dream_screen.dart';
import 'cognition/cognition_screen.dart';
import 'hallucination/hallucination_screen.dart';
import 'compulsive_behavior/compulsive_behavior_screen.dart';
import 'obsessive_thought/obsessive_thought_screen.dart';
import 'emotion_event/emotion_event_screen.dart';
import 'social_activity/social_activity_screen.dart';
import 'outdoor_activity/outdoor_activity_screen.dart';
import 'focus/focus_screen.dart';
import 'mania/mania_screen.dart';
import 'voice_input.dart';

class _RecordModule {
  final String name;
  final IconData icon;
  final Color color;
  final WidgetBuilder builder;

  const _RecordModule({required this.name, required this.icon, required this.color, required this.builder});
}

final _allModules = <_RecordModule>[
  _RecordModule(name: '情绪记录', icon: Icons.mood, color: const Color(0xFFE91E63), builder: (_) => const MoodScreen()),
  _RecordModule(name: '用药 & 补剂记录', icon: Icons.medication, color: AppColors.prescriptionTag, builder: (_) => const MedicationScreen()),
  _RecordModule(name: '睡眠记录', icon: Icons.bedtime, color: const Color(0xFF7C4DFF), builder: (_) => const SleepScreen()),
  _RecordModule(name: '日记', icon: Icons.book_outlined, color: const Color(0xFF00897B), builder: (_) => const DiaryScreen()),
  _RecordModule(name: '就诊记录', icon: Icons.local_hospital_outlined, color: AppColors.primary, builder: (_) => const AppointmentScreen()),
  _RecordModule(name: '运动记录', icon: Icons.directions_run, color: const Color(0xFFFF6D00), builder: (_) => const ExerciseScreen()),
  _RecordModule(name: '梦境记录', icon: Icons.nights_stay_outlined, color: const Color(0xFF1565C0), builder: (_) => const DreamScreen()),
  _RecordModule(name: '认知功能记录', icon: Icons.psychology_outlined, color: const Color(0xFF2E7D32), builder: (_) => const CognitionScreen()),
  _RecordModule(name: '幻觉记录', icon: Icons.visibility_outlined, color: const Color(0xFF6D4C41), builder: (_) => const HallucinationScreen()),
  _RecordModule(name: '强迫行为记录', icon: Icons.loop, color: const Color(0xFFC62828), builder: (_) => const CompulsiveBehaviorScreen()),
  _RecordModule(name: '强迫思维记录', icon: Icons.psychology_alt_outlined, color: const Color(0xFFAD1457), builder: (_) => const ObsessiveThoughtScreen()),
  _RecordModule(name: '情绪事件记录', icon: Icons.bolt_outlined, color: const Color(0xFFF57C00), builder: (_) => const EmotionEventScreen()),
  _RecordModule(name: '社交活动记录', icon: Icons.people_outline, color: const Color(0xFF00838F), builder: (_) => const SocialActivityScreen()),
  _RecordModule(name: '出游活动记录', icon: Icons.map_outlined, color: const Color(0xFF558B2F), builder: (_) => const OutdoorActivityScreen()),
  _RecordModule(name: '专注力记录', icon: Icons.center_focus_strong_outlined, color: const Color(0xFF0277BD), builder: (_) => const FocusScreen()),
  _RecordModule(name: '躁狂状态记录', icon: Icons.electric_bolt_outlined, color: const Color(0xFFE65100), builder: (_) => const ManiaScreen()),
];

// Required modules are always shown (cannot be hidden) and appear in the first row,
// in this exact order.
const _requiredModuleNames = ['就诊记录', '用药 & 补剂记录', '情绪记录'];

// SharedPreferences key storing the list of hidden (optional) module names.
const _hiddenModulesPrefsKey = 'hidden_record_modules';

List<_RecordModule> get _requiredModules =>
    _requiredModuleNames.map((n) => _allModules.firstWhere((m) => m.name == n)).toList();

List<_RecordModule> get _optionalModules =>
    _allModules.where((m) => !_requiredModuleNames.contains(m.name)).toList();

class RecordHomeScreen extends StatefulWidget {
  const RecordHomeScreen({super.key});

  @override
  State<RecordHomeScreen> createState() => _RecordHomeScreenState();
}

class _RecordHomeScreenState extends State<RecordHomeScreen> {
  Set<String> _hidden = {};

  @override
  void initState() {
    super.initState();
    _loadHidden();
  }

  Future<void> _loadHidden() async {
    final prefs = await SharedPreferences.getInstance();
    final list = prefs.getStringList(_hiddenModulesPrefsKey) ?? [];
    if (mounted) setState(() => _hidden = list.toSet());
  }

  Future<void> _openManagement() async {
    await Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => const ModuleManagementScreen()),
    );
    // Reload visibility prefs after returning from the management page.
    await _loadHidden();
  }

  @override
  Widget build(BuildContext context) {
    final userProfile = context.watch<UserProvider>().profile;
    final diseases = userProfile?.diseases ?? [];
    final recommended = recommendedModules(diseases);

    bool isRec(_RecordModule m) =>
        recommended.contains(m.name) ||
        recommended.any((r) => m.name.contains(r.replaceAll('记录', '').trim()));

    // Required modules always first (in fixed order), then visible optional
    // modules with recommended ones sorted ahead.
    final visibleOptional = _optionalModules.where((m) => !_hidden.contains(m.name)).toList()
      ..sort((a, b) {
        if (isRec(a) && !isRec(b)) return -1;
        if (!isRec(a) && isRec(b)) return 1;
        return 0;
      });
    final display = [..._requiredModules, ...visibleOptional];

    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        title: const Text('记录'),
        actions: [
          IconButton(
            icon: const Icon(Icons.edit_outlined),
            tooltip: '管理记录模块',
            onPressed: _openManagement,
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton(
        backgroundColor: AppColors.primary,
        foregroundColor: Colors.white,
        tooltip: '智能输入',
        onPressed: () => showVoiceInput(context),
        child: const Icon(Icons.auto_awesome),
      ),
      body: CustomScrollView(
        slivers: [
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: _TodayOverview(),
            ),
          ),
          SliverPadding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 24),
            sliver: SliverGrid(
              gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                crossAxisCount: 3,
                childAspectRatio: 0.85,
                crossAxisSpacing: 10,
                mainAxisSpacing: 10,
              ),
              delegate: SliverChildBuilderDelegate(
                (context, i) {
                  final m = display[i];
                  return _ModuleCard(module: m, isRecommended: isRec(m));
                },
                childCount: display.length,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _TodayOverview extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    final moodProvider = context.watch<MoodProvider>();
    final medProvider = context.watch<MedicationProvider>();
    final avgScore = moodProvider.todayAverageScore;
    final todayMeds = medProvider.todayMedItems();
    // "Took it" = 已服用 / 延迟服用 / 提早服用 (records in medication_records for
    // today). Counts all three, not just 已服用.
    const takenStatuses = {'taken', 'delayed', 'early'};
    final takenCount = todayMeds.where((m) => takenStatuses.contains(m.status)).length;

    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const SectionHeader(title: '今日概览'),
          Row(
            children: [
              Expanded(
                child: _OverviewStat(
                  label: '今日情绪',
                  value: avgScore != null ? avgScore.toStringAsFixed(1) : '--',
                  icon: Icons.mood,
                  color: const Color(0xFFE91E63),
                ),
              ),
              Expanded(
                child: _OverviewStat(
                  label: '用药完成',
                  value: todayMeds.isEmpty ? '--' : '$takenCount/${todayMeds.length}',
                  icon: Icons.medication,
                  color: AppColors.prescriptionTag,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _OverviewStat extends StatelessWidget {
  final String label;
  final String value;
  final IconData icon;
  final Color color;

  const _OverviewStat({required this.label, required this.value, required this.icon, required this.color});

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Container(
          width: 36,
          height: 36,
          decoration: BoxDecoration(color: color.withAlpha(25), shape: BoxShape.circle),
          child: Icon(icon, color: color, size: 20),
        ),
        const SizedBox(width: 10),
        Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(value, style: const TextStyle(fontSize: 20, fontWeight: FontWeight.bold)),
            Text(label, style: const TextStyle(fontSize: 12, color: AppColors.textSecondary)),
          ],
        ),
      ],
    );
  }
}

class _ModuleCard extends StatelessWidget {
  final _RecordModule module;
  final bool isRecommended;

  const _ModuleCard({required this.module, required this.isRecommended});

  @override
  Widget build(BuildContext context) {
    return Card(
      child: InkWell(
        onTap: () => Navigator.push(context, MaterialPageRoute(builder: module.builder)),
        borderRadius: BorderRadius.circular(12),
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Stack(
                clipBehavior: Clip.none,
                children: [
                  Container(
                    width: 48,
                    height: 48,
                    decoration: BoxDecoration(
                      color: module.color.withAlpha(25),
                      shape: BoxShape.circle,
                    ),
                    child: Icon(module.icon, color: module.color, size: 26),
                  ),
                  if (isRecommended)
                    const Positioned(
                      top: -4,
                      right: -4,
                      child: RecommendedTag(),
                    ),
                ],
              ),
              const SizedBox(height: 8),
              Text(
                module.name.replaceAll(' & 补剂', '').replaceAll('记录', '').trim(),
                textAlign: TextAlign.center,
                maxLines: 2,
                style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w500),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

// ── Module management ─────────────────────────────────────────────────────────

class ModuleManagementScreen extends StatefulWidget {
  const ModuleManagementScreen({super.key});

  @override
  State<ModuleManagementScreen> createState() => _ModuleManagementScreenState();
}

class _ModuleManagementScreenState extends State<ModuleManagementScreen> {
  Set<String> _hidden = {};
  bool _loaded = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final prefs = await SharedPreferences.getInstance();
    final list = prefs.getStringList(_hiddenModulesPrefsKey) ?? [];
    if (mounted) setState(() { _hidden = list.toSet(); _loaded = true; });
  }

  Future<void> _setVisible(String name, bool visible) async {
    setState(() {
      if (visible) {
        _hidden.remove(name);
      } else {
        _hidden.add(name);
      }
    });
    final prefs = await SharedPreferences.getInstance();
    await prefs.setStringList(_hiddenModulesPrefsKey, _hidden.toList());
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(title: const Text('管理记录模块')),
      body: !_loaded
          ? const Center(child: CircularProgressIndicator(color: AppColors.primary))
          : ListView(
              padding: const EdgeInsets.all(16),
              children: [
                const Padding(
                  padding: EdgeInsets.fromLTRB(4, 0, 4, 8),
                  child: Text('必选模块', style: TextStyle(fontSize: 13, color: AppColors.textSecondary, fontWeight: FontWeight.w600)),
                ),
                AppCard(
                  padding: EdgeInsets.zero,
                  child: Column(
                    children: [
                      for (int i = 0; i < _requiredModules.length; i++) ...[
                        if (i > 0) const Divider(height: 1),
                        _ModuleToggleTile(module: _requiredModules[i], visible: true, required_: true, onChanged: null),
                      ],
                    ],
                  ),
                ),
                const Padding(
                  padding: EdgeInsets.fromLTRB(4, 20, 4, 8),
                  child: Text('可选模块', style: TextStyle(fontSize: 13, color: AppColors.textSecondary, fontWeight: FontWeight.w600)),
                ),
                AppCard(
                  padding: EdgeInsets.zero,
                  child: Column(
                    children: [
                      for (int i = 0; i < _optionalModules.length; i++) ...[
                        if (i > 0) const Divider(height: 1),
                        _ModuleToggleTile(
                          module: _optionalModules[i],
                          visible: !_hidden.contains(_optionalModules[i].name),
                          required_: false,
                          onChanged: (v) => _setVisible(_optionalModules[i].name, v),
                        ),
                      ],
                    ],
                  ),
                ),
                const SizedBox(height: 24),
              ],
            ),
    );
  }
}

class _ModuleToggleTile extends StatelessWidget {
  final _RecordModule module;
  final bool visible;
  final bool required_;
  final ValueChanged<bool>? onChanged;

  const _ModuleToggleTile({
    required this.module,
    required this.visible,
    required this.required_,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    return ListTile(
      leading: Container(
        width: 36,
        height: 36,
        decoration: BoxDecoration(color: module.color.withAlpha(25), shape: BoxShape.circle),
        child: Icon(module.icon, color: module.color, size: 20),
      ),
      title: Text(module.name, style: const TextStyle(fontSize: 14)),
      trailing: required_
          ? const Text('必选', style: TextStyle(fontSize: 12, color: AppColors.textSecondary, fontWeight: FontWeight.w600))
          : Switch(
              value: visible,
              onChanged: onChanged,
              activeThumbColor: AppColors.primary,
            ),
    );
  }
}
