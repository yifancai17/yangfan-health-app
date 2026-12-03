import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import 'package:image_picker/image_picker.dart';
import 'package:path_provider/path_provider.dart';
import 'package:permission_handler/permission_handler.dart';
import '../../services/notification_service.dart';
import '../../services/streak_service.dart';
import '../../theme/app_theme.dart';
import '../../constants/legal_texts.dart';
import '../../providers/user_provider.dart';
import '../../providers/mood_provider.dart';
import '../../providers/medication_provider.dart';
import '../../providers/sleep_provider.dart';
import '../../providers/record_providers.dart';
import '../../models/user_profile.dart';
import '../backup/backup_screen.dart';
import '../../widgets/common_widgets.dart';

class ProfileScreen extends StatelessWidget {
  const ProfileScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final user = context.watch<UserProvider>();
    final profile = user.profile;

    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        title: const Text('我的'),
      ),
      body: ListView(
        children: [
          _ProfileHeader(profile: profile),
          const SizedBox(height: 12),
          _StatsCard(),
          const SizedBox(height: 12),
          _SettingsList(),
          const SizedBox(height: 32),
        ],
      ),
    );
  }
}

// ── Profile header ────────────────────────────────────────────────────────────

class _ProfileHeader extends StatelessWidget {
  final UserProfile? profile;
  const _ProfileHeader({required this.profile});

  @override
  Widget build(BuildContext context) {
    final isPro = profile?.userType == 'professional';
    final isVerified = profile?.profVerifyStatus == 'verified';
    final avatarPath = profile?.avatarPath;
    final hasAvatar = avatarPath != null && avatarPath.isNotEmpty && File(avatarPath).existsSync();
    return Container(
      padding: const EdgeInsets.all(20),
      color: Colors.white,
      child: Row(children: [
        GestureDetector(
          onTap: profile == null ? null : () => _pickAndSaveAvatar(context, profile!),
          child: Stack(children: [
            CircleAvatar(
              radius: 36,
              backgroundColor: AppColors.primary.withAlpha(30),
              backgroundImage: hasAvatar ? FileImage(File(avatarPath)) : null,
              child: !hasAvatar ? const Icon(Icons.sailing, size: 36, color: AppColors.primary) : null,
            ),
            if (isPro && isVerified)
              Positioned(bottom: 0, right: 0, child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 2),
                decoration: BoxDecoration(color: AppColors.prescriptionTag, borderRadius: BorderRadius.circular(8)),
                child: const Text('认证', style: TextStyle(fontSize: 9, color: Colors.white, fontWeight: FontWeight.bold)),
              ))
            else if (!isPro)
              Positioned(bottom: 0, right: 0, child: Container(
                padding: const EdgeInsets.all(4),
                decoration: const BoxDecoration(color: AppColors.primary, shape: BoxShape.circle),
                child: const Icon(Icons.camera_alt, size: 11, color: Colors.white),
              )),
          ]),
        ),
        const SizedBox(width: 16),
        Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            Flexible(child: Text(profile?.nickname ?? '帆儿', style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold))),
            if (isPro && isVerified) ...[
              const SizedBox(width: 6),
              // Blue verified checkmark, e.g. "北京安定医院 · 王明华医生 ✓".
              const Icon(Icons.verified, size: 18, color: AppColors.accent),
            ],
          ]),
          if (profile?.occupation != null && !isPro) ...[
            const SizedBox(height: 4),
            Text(profile!.occupation!, style: const TextStyle(fontSize: 13, color: AppColors.textSecondary)),
          ],
          if (profile?.diseases.isNotEmpty == true && !isPro) ...[
            const SizedBox(height: 6),
            Wrap(spacing: 6, children: profile!.diseases.map((d) => Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
              decoration: BoxDecoration(color: AppColors.primary.withAlpha(20), borderRadius: BorderRadius.circular(12)),
              child: Text(d, style: const TextStyle(fontSize: 11, color: AppColors.primary)),
            )).toList()),
          ],
        ])),
        IconButton(
          icon: const Icon(Icons.edit_outlined, color: AppColors.textSecondary),
          onPressed: () => _showEditNickname(context, profile),
        ),
      ]),
    );
  }

  Future<void> _pickAndSaveAvatar(BuildContext context, UserProfile profile) async {
    final picker = ImagePicker();
    final picked = await picker.pickImage(source: ImageSource.gallery, imageQuality: 85);
    if (picked == null) return;
    // Persist into the app documents directory so it survives the picker cache.
    final dir = await getApplicationDocumentsDirectory();
    final ext = picked.path.contains('.') ? picked.path.split('.').last : 'jpg';
    final fileName = 'avatar_${DateTime.now().millisecondsSinceEpoch}.$ext';
    final saved = await File(picked.path).copy('${dir.path}/$fileName');
    if (context.mounted) {
      await context.read<UserProvider>().saveProfile(profile.copyWith(avatarPath: saved.path));
    }
  }

  void _showEditNickname(BuildContext context, UserProfile? profile) {
    if (profile == null) return;
    final ctrl = TextEditingController(text: profile.nickname);
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('编辑昵称'),
        content: TextField(controller: ctrl, decoration: const InputDecoration(labelText: '昵称')),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('取消')),
          ElevatedButton(onPressed: () {
            if (ctrl.text.isNotEmpty) {
              context.read<UserProvider>().saveProfile(profile.copyWith(nickname: ctrl.text));
            }
            Navigator.pop(ctx);
          }, child: const Text('保存')),
        ],
      ),
    );
  }
}

// ── Stats card ────────────────────────────────────────────────────────────────

class _StatsCard extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    final now = DateTime.now();
    final monthStart = DateTime(now.year, now.month, 1);

    final moodRecs = context.watch<MoodProvider>().records.where((r) => r.createdAt.isAfter(monthStart)).toList();
    final avgMood = moodRecs.isEmpty ? null : (moodRecs.map((r) => r.score).reduce((a, b) => a + b) / moodRecs.length);

    // 总体依从率 = (已服用+延迟服用+提早服用) / 全部服药记录条数 × 100%, all-time.
    // Rounded to a whole number for display ("89%"); null → "暂无数据".
    final medRate = context.watch<MedicationProvider>().overallAdherenceRate();

    final exRecs = context.watch<ExerciseProvider>().getLastNDays(30);
    final exMins = exRecs.fold(0, (sum, r) => sum + r.durationMinutes);

    // 连续打卡: consecutive days with at least one record in ANY health table.
    // listen:true so the card rebuilds when any of those records change.
    final streak = StreakService.computeStreak(StreakService.collectCheckInDays(context, listen: true));

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16),
      child: AppCard(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        const SectionHeader(title: '本月数据'),
        Row(children: [
          _StatItem(label: '总体依从率', value: medRate != null ? '${(medRate * 100).round()}%' : '暂无数据'),
          _StatItem(label: '情绪平均分', value: avgMood != null ? avgMood.toStringAsFixed(1) : '--'),
          _StatItem(label: '运动时长', value: exMins > 0 ? '${exMins}分钟' : '--'),
          _StatItem(label: '连续打卡', value: streak > 0 ? '${streak}天' : '--'),
        ]),
      ])),
    );
  }
}

class _StatItem extends StatelessWidget {
  final String label;
  final String value;
  const _StatItem({required this.label, required this.value});

  @override
  Widget build(BuildContext context) => Expanded(child: Column(children: [
    Text(value, style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold, color: AppColors.primary)),
    const SizedBox(height: 4),
    Text(label, style: const TextStyle(fontSize: 11, color: AppColors.textSecondary), textAlign: TextAlign.center),
  ]));
}

// ── Settings list ─────────────────────────────────────────────────────────────

class _SettingsList extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    final user = context.watch<UserProvider>();
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16),
      child: AppCard(
        child: Column(children: [
          _SettingItem(icon: Icons.local_hospital_outlined, title: '疾病信息修改', onTap: () => _showDiseaseDialog(context, user)),
          const Divider(height: 1),
          _SettingItem(icon: Icons.backup_outlined, title: '数据备份与迁移', onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const BackupScreen()))),
          const Divider(height: 1),
          _SettingItem(icon: Icons.notifications_outlined, title: '通知设置', onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const _NotificationSettingsScreen()))),
          const Divider(height: 1),
          _SettingItem(icon: Icons.privacy_tip_outlined, title: '隐私政策', onTap: () => _showPrivacyPolicy(context)),
          const Divider(height: 1),
          _SettingItem(icon: Icons.info_outline, title: '关于扬帆健康', onTap: () => _showAbout(context)),
          const Divider(height: 1),
          _SettingItem(icon: Icons.delete_forever_outlined, title: '清除所有数据', titleColor: AppColors.error, onTap: () => _confirmClear(context, user)),
        ]),
      ),
    );
  }

  /// Shows the full privacy policy (the same text used during onboarding) in a
  /// scrollable dialog.
  void _showPrivacyPolicy(BuildContext context) {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: const Text('隐私政策'),
        content: SizedBox(
          width: double.maxFinite,
          child: SingleChildScrollView(
            child: Text(LegalTexts.privacyPolicy, style: const TextStyle(fontSize: 13, height: 1.7, color: AppColors.textPrimary)),
          ),
        ),
        actions: [TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('关闭'))],
      ),
    );
  }

  void _showDiseaseDialog(BuildContext context, UserProvider user) {
    if (user.profile == null) return;
    final selected = Set<String>.from(user.profile!.diseases);
    const options = ['焦虑症', '社交焦虑症', '强迫症', '抑郁症', '精神病性障碍', '双相情感障碍', '躁狂症', '失眠', 'ADHD', 'PTSD', '其他'];
    showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(builder: (ctx, set) => AlertDialog(
        title: const Text('修改疾病信息'),
        content: SizedBox(
          width: double.maxFinite,
          child: SingleChildScrollView(
            child: Column(mainAxisSize: MainAxisSize.min, children: options.map((d) => CheckboxListTile(
              value: selected.contains(d),
              onChanged: (v) => set(() => v! ? selected.add(d) : selected.remove(d)),
              title: Text(d),
              activeColor: AppColors.primary,
              controlAffinity: ListTileControlAffinity.leading,
            )).toList()),
          ),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('取消')),
          ElevatedButton(onPressed: () {
            user.saveProfile(user.profile!.copyWith(diseases: selected.toList()));
            Navigator.pop(ctx);
          }, child: const Text('保存')),
        ],
      )),
    );
  }

  void _showAbout(BuildContext context) {
    Navigator.push(context, MaterialPageRoute(builder: (_) => const _AboutScreen()));
  }

  void _confirmClear(BuildContext context, UserProvider user) {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('清除所有数据', style: TextStyle(color: AppColors.error)),
        content: const Text('确定清除所有健康记录吗？此操作不可撤销。用户信息将保留。'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('取消')),
          ElevatedButton(
            onPressed: () { Navigator.pop(ctx); _clearRecords(context, user); },
            style: ElevatedButton.styleFrom(backgroundColor: AppColors.error),
            child: const Text('确认清除'),
          ),
        ],
      ),
    );
  }

  Future<void> _clearRecords(BuildContext context, UserProvider user) async {
    await user.clearRecordData();
    if (!context.mounted) return;
    // Refresh all in-memory record caches so the UI reflects the cleared data.
    await Future.wait([
      context.read<MoodProvider>().load(),
      context.read<MedicationProvider>().load(),
      context.read<SleepProvider>().load(),
      context.read<DiaryProvider>().load(),
      context.read<AppointmentProvider>().load(),
      context.read<UpcomingAppointmentProvider>().load(),
      context.read<ExerciseProvider>().load(),
      context.read<DreamProvider>().load(),
      context.read<CognitionProvider>().load(),
      context.read<HallucinationProvider>().load(),
      context.read<CompulsiveBehaviorProvider>().load(),
      context.read<ObsessiveThoughtProvider>().load(),
      context.read<EmotionEventProvider>().load(),
      context.read<SocialActivityProvider>().load(),
      context.read<OutdoorActivityProvider>().load(),
      context.read<FocusProvider>().load(),
      context.read<ManiaProvider>().load(),
    ]);
    if (context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('健康记录已清除'), backgroundColor: AppColors.success, behavior: SnackBarBehavior.floating),
      );
    }
  }
}

class _SettingItem extends StatelessWidget {
  final IconData icon;
  final String title;
  final Color? titleColor;
  final VoidCallback? onTap;

  const _SettingItem({required this.icon, required this.title, this.titleColor, this.onTap});

  @override
  Widget build(BuildContext context) {
    return ListTile(
      leading: Icon(icon, color: titleColor ?? AppColors.primary, size: 22),
      title: Text(title, style: TextStyle(color: titleColor, fontSize: 14)),
      trailing: onTap != null ? const Icon(Icons.chevron_right, color: AppColors.textHint) : null,
      onTap: onTap,
      contentPadding: const EdgeInsets.symmetric(horizontal: 4, vertical: 2),
    );
  }
}

// ── Notification settings screen ──────────────────────────────────────────────

class _NotificationSettingsScreen extends StatefulWidget {
  const _NotificationSettingsScreen();

  @override
  State<_NotificationSettingsScreen> createState() => _NotificationSettingsScreenState();
}

class _NotificationSettingsScreenState extends State<_NotificationSettingsScreen> {
  bool _busy = false;

  /// Fires an immediate test notification (no delay) so the user can confirm
  /// reminders pop up. Requests permission first; warns if silent / DND is on.
  Future<void> _test() async {
    setState(() => _busy = true);
    final messenger = ScaffoldMessenger.of(context);
    await NotificationService.instance.requestPermission();
    await NotificationService.instance.showTestNow();
    final warn = await NotificationService.instance.soundModeWarning();
    if (mounted) {
      messenger.showSnackBar(SnackBar(
        content: Text(warn ?? '测试提醒将在 5 秒后弹出'),
        backgroundColor: warn != null ? AppColors.warning : AppColors.primary,
        behavior: SnackBarBehavior.floating,
        duration: Duration(seconds: warn != null ? 4 : 3),
      ));
    }
    if (mounted) setState(() => _busy = false);
  }

  /// Opens the app's system notification settings page directly (falls back to
  /// the app details page if unavailable).
  Future<void> _openNotificationSettings() async {
    final ok = await NotificationService.instance.openNotificationSettings();
    if (!ok) await openAppSettings();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(title: const Text('通知设置')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          // 发送测试通知 — fires immediately so the user can confirm it works.
          SizedBox(
            width: double.infinity,
            child: ElevatedButton.icon(
              icon: const Icon(Icons.notifications_active_outlined, size: 18),
              label: const Text('发送测试通知'),
              onPressed: _busy ? null : _test,
            ),
          ),
          const SizedBox(height: 12),
          // 打开通知设置 — jumps straight to this app's notification settings page.
          SizedBox(
            width: double.infinity,
            child: OutlinedButton.icon(
              icon: const Icon(Icons.settings_outlined, size: 18),
              label: const Text('打开通知设置'),
              onPressed: _openNotificationSettings,
              style: OutlinedButton.styleFrom(foregroundColor: AppColors.primary, side: const BorderSide(color: AppColors.primary)),
            ),
          ),
          const SizedBox(height: 16),
          _buildGuideCard(),
          const SizedBox(height: 24),
        ],
      ),
    );
  }

  Widget _buildGuideCard() {
    return AppCard(
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: const [
          Icon(Icons.lightbulb_outline, color: AppColors.warning, size: 20),
          SizedBox(width: 8),
          Text('如何设置提醒铃声', style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700)),
        ]),
        const SizedBox(height: 14),
        _guideStep('步骤一：开启自启动（最重要）', const [
          '设置 → 应用管理 → 扬帆健康 → 自启动 → 开启',
        ]),
        _guideStep('步骤二：设置提醒铃声', const [
          '打开通知设置 → 通知类别 → 提醒闹钟 → 声音 → 选择你喜欢的音乐或铃声',
        ]),
        _guideStep('步骤三：省电策略', const [
          '设置 → 应用管理 → 扬帆健康 → 省电策略 → 无限制',
        ]),
        _guideStep('步骤四：锁屏显示', const [
          '设置 → 通知管理 → 扬帆健康 → 锁定屏幕 → 显示通知及其内容',
        ], last: true),
        const SizedBox(height: 16),
        Container(
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: AppColors.warning.withAlpha(20),
            borderRadius: BorderRadius.circular(8),
          ),
          child: const Text(
            '备注：建议将扬帆健康锁定在后台，防止系统清理时关闭提醒功能。在多任务界面长按扬帆健康卡片，选择「锁定」即可。',
            style: TextStyle(fontSize: 12, color: AppColors.textSecondary, height: 1.6),
          ),
        ),
      ]),
    );
  }

  Widget _guideStep(String title, List<String> lines, {bool last = false}) {
    return Padding(
      padding: EdgeInsets.only(bottom: last ? 0 : 16),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(title, style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600, color: AppColors.primary)),
        const SizedBox(height: 4),
        ...lines.map((l) => Padding(
              padding: const EdgeInsets.only(top: 3),
              child: Text(l, style: const TextStyle(fontSize: 13, color: AppColors.textSecondary, height: 1.6)),
            )),
      ]),
    );
  }
}

// ── About screen ──────────────────────────────────────────────────────────────

class _AboutScreen extends StatelessWidget {
  const _AboutScreen();

  static const _wechatId = 'anry17';

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(title: const Text('关于扬帆健康')),
      body: ListView(
        padding: const EdgeInsets.all(24),
        children: [
          // App identity block
          Center(
            child: Column(children: [
              Container(
                width: 80,
                height: 80,
                decoration: BoxDecoration(
                  color: AppColors.primary.withAlpha(25),
                  shape: BoxShape.circle,
                ),
                child: const Icon(Icons.sailing, size: 44, color: AppColors.primary),
              ),
              const SizedBox(height: 16),
              const Text('扬帆健康', style: TextStyle(fontSize: 28, fontWeight: FontWeight.bold, letterSpacing: 4)),
              const SizedBox(height: 6),
              const Text('版本 1.9.0', style: TextStyle(fontSize: 13, color: AppColors.textSecondary)),
              const SizedBox(height: 8),
              const Text(
                '精神疾病康复伴侣 App\n陪伴你康复的每一天',
                textAlign: TextAlign.center,
                style: TextStyle(fontSize: 14, color: AppColors.textSecondary, height: 1.6),
              ),
            ]),
          ),
          const SizedBox(height: 36),
          const Divider(),
          const SizedBox(height: 28),

          // Feedback / contact section
          const Text('联系开发者', style: TextStyle(fontSize: 17, fontWeight: FontWeight.bold)),
          const SizedBox(height: 8),
          const Text(
            '有任何建议或问题，欢迎添加开发者微信',
            style: TextStyle(fontSize: 14, color: AppColors.textSecondary, height: 1.5),
          ),
          const SizedBox(height: 16),

          // WeChat QR code
          Center(
            child: ClipRRect(
              borderRadius: BorderRadius.circular(12),
              child: Image.asset(
                'assets/images/wechat_qr.png',
                width: 180,
                height: 180,
                fit: BoxFit.cover,
              ),
            ),
          ),
          const SizedBox(height: 16),

          // WeChat ID display
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: AppColors.divider),
            ),
            child: Row(children: [
              const Icon(Icons.chat_outlined, color: Color(0xFF07C160), size: 22),
              const SizedBox(width: 12),
              const Text('微信号', style: TextStyle(fontSize: 13, color: AppColors.textSecondary)),
              const SizedBox(width: 10),
              const Text(
                _wechatId,
                style: TextStyle(fontSize: 17, fontWeight: FontWeight.bold, letterSpacing: 1),
              ),
            ]),
          ),
          const SizedBox(height: 12),

          // Copy button
          SizedBox(
            width: double.infinity,
            child: ElevatedButton.icon(
              icon: const Icon(Icons.copy, size: 18),
              label: const Text('复制微信号'),
              onPressed: () async {
                await Clipboard.setData(const ClipboardData(text: _wechatId));
                if (context.mounted) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(
                      content: Text('微信号已复制到剪贴板'),
                      backgroundColor: AppColors.success,
                      behavior: SnackBarBehavior.floating,
                    ),
                  );
                }
              },
            ),
          ),
          const SizedBox(height: 12),

          // Note
          const Center(
            child: Text(
              '我会认真阅读每一条反馈 🌱',
              style: TextStyle(fontSize: 13, color: AppColors.textSecondary),
            ),
          ),
          const SizedBox(height: 40),
        ],
      ),
    );
  }
}
