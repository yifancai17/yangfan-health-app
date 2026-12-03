import 'dart:io';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:file_selector/file_selector.dart';
import 'package:permission_handler/permission_handler.dart';
import '../../theme/app_theme.dart';
import '../../providers/mood_provider.dart';
import '../../providers/medication_provider.dart';
import '../../providers/sleep_provider.dart';
import '../../providers/record_providers.dart';
import '../../services/backup_service.dart';
import '../../services/notification_service.dart';
import '../../services/streak_service.dart';

class BackupScreen extends StatefulWidget {
  const BackupScreen({super.key});

  @override
  State<BackupScreen> createState() => _BackupScreenState();
}

class _BackupScreenState extends State<BackupScreen> {
  bool _exporting = false;
  bool _restoring = false;
  // Inline status text shown below the export / restore actions (grey, small).
  // Set fresh on every action so the UI always reflects the latest result.
  String? _exportStatus;
  String? _restoreStatus;
  String _exportDirLabel = '';
  List<File> _backupFiles = [];
  bool _loadingFiles = false;

  @override
  void initState() {
    super.initState();
    _loadExportDir();
    _loadBackupFiles();
  }

  Future<void> _loadExportDir() async {
    final dir = await BackupService().currentExportDir();
    if (mounted) setState(() => _exportDirLabel = _prettyPath(dir));
  }

  Future<void> _loadBackupFiles() async {
    setState(() => _loadingFiles = true);
    _backupFiles = await BackupService().listBackups();
    if (mounted) setState(() => _loadingFiles = false);
  }

  // Friendly label for the common public Downloads location.
  String _prettyPath(String path) {
    const dl = '/storage/emulated/0/Download';
    if (path.startsWith(dl)) return '下载${path.substring(dl.length)}';
    return path;
  }

  String _nowLabel() {
    final n = DateTime.now();
    return '${n.month}月${n.day}日 ${n.hour.toString().padLeft(2, '0')}:${n.minute.toString().padLeft(2, '0')}';
  }

  // Best-effort: full-storage access lets us write into /Download/扬帆/. If denied,
  // export falls back to the app's private documents directory.
  Future<void> _ensureStoragePermission() async {
    if (!Platform.isAndroid) return;
    try {
      if (await Permission.manageExternalStorage.isGranted) return;
      await Permission.manageExternalStorage.request();
    } catch (_) {/* permission API unavailable */}
  }

  Future<void> _pickFolder() async {
    await _ensureStoragePermission();
    try {
      final path = await getDirectoryPath(confirmButtonText: '选择此文件夹');
      if (path == null) return; // cancelled
      // dart:io can only write to a real filesystem path, not a SAF content URI.
      if (!path.startsWith('/')) {
        setState(() => _exportStatus = '无法使用所选文件夹，已保留默认下载目录');
        return;
      }
      await BackupService().setExportDir(path);
      if (mounted) {
        setState(() => _exportDirLabel = _prettyPath(path));
        await _loadBackupFiles();
      }
    } catch (e) {
      if (mounted) setState(() => _exportStatus = '选择文件夹失败：$e');
    }
  }

  Future<void> _export(bool asJson) async {
    if (_exporting) return;
    // Clear the previous message and show loading every time.
    setState(() {
      _exporting = true;
      _exportStatus = '正在导出...';
    });
    await _ensureStoragePermission();
    try {
      final path = asJson ? await BackupService().exportJson() : await BackupService().exportCsv();
      final dir = path.contains('/') ? path.substring(0, path.lastIndexOf('/')) : path;
      await _loadBackupFiles();
      if (mounted) {
        setState(() {
          _exportDirLabel = _prettyPath(dir);
          _exportStatus = '已导出全部数据，保存至 ${_prettyPath(dir)}/ (${_nowLabel()})';
        });
      }
    } catch (e) {
      if (mounted) setState(() => _exportStatus = '导出失败：$e');
    } finally {
      if (mounted) setState(() => _exporting = false);
    }
  }

  Future<void> _importFrom(File file) async {
    if (_restoring) return;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('从备份恢复', style: TextStyle(color: AppColors.warning)),
        content: Text(
          '将从以下备份恢复数据，当前所有数据将被覆盖：\n\n${file.path.split('/').last}\n\n是否继续？',
          style: const TextStyle(height: 1.6),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('取消')),
          ElevatedButton(
            onPressed: () => Navigator.pop(ctx, true),
            style: ElevatedButton.styleFrom(backgroundColor: AppColors.warning),
            child: const Text('确认恢复'),
          ),
        ],
      ),
    );
    if (confirmed != true) return;

    // Clear the previous message and show loading every time.
    setState(() {
      _restoring = true;
      _restoreStatus = '正在恢复...';
    });
    try {
      final count = await BackupService().importJson(file.path);
      if (!mounted) return;
      await _reloadAll();
      // Re-arm all alarms from the freshly restored data.
      if (mounted) await _rescheduleAlarms();
      // Recalculate 连续打卡 from the restored records across all tables.
      if (mounted) {
        final days = StreakService.collectCheckInDays(context, listen: false);
        await StreakService.recalculateAndStore(days);
      }
      if (mounted) {
        setState(() => _restoreStatus = '恢复完成，共恢复 $count 条记录 (${_nowLabel()})');
      }
    } catch (e) {
      final msg = e.toString().replaceFirst('Exception: ', '');
      if (mounted) setState(() => _restoreStatus = '恢复失败：$msg');
    } finally {
      if (mounted) setState(() => _restoring = false);
    }
  }

  Future<void> _reloadAll() async {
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
  }

  /// Cancels every existing alarm and re-arms medication + appointment reminders
  /// from the restored data (the backup's alarms were lost; the device's old
  /// alarms may reference deleted rows).
  Future<void> _rescheduleAlarms() async {
    try {
      final med = context.read<MedicationProvider>();
      final upcoming = context.read<UpcomingAppointmentProvider>().items;
      final appointments = context.read<AppointmentProvider>().appointments;
      await NotificationService.instance.cancelAll();
      await med.syncAlarms();
      for (final u in upcoming) {
        final dt = DateTime.tryParse(u.date);
        if (u.id == null || dt == null || u.missed) continue;
        if (u.reminderOptions.isEmpty && (u.customReminderTime == null || u.customReminderTime!.isEmpty)) continue;
        await NotificationService.instance.scheduleUpcomingReminders(
          upcomingId: u.id!,
          hospital: u.hospital,
          date: dt,
          options: u.reminderOptions,
          time: u.time,
          customReminderTime: u.customReminderTime,
          doctor: u.doctor,
          department: u.department,
        );
      }
      for (final a in appointments) {
        if (a.id == null || a.nextAppointmentDate == null) continue;
        if (a.reminderOptions.isEmpty && (a.customReminderTime == null || a.customReminderTime!.isEmpty)) continue;
        final dt = DateTime.tryParse(a.nextAppointmentDate!);
        if (dt == null) continue;
        await NotificationService.instance.scheduleFollowUpReminders(
          appointmentId: a.id!,
          hospital: a.hospital,
          date: dt,
          options: a.reminderOptions,
          time: a.nextAppointmentTime,
          customReminderTime: a.customReminderTime,
          doctor: a.doctor,
          department: a.department,
        );
      }
    } catch (_) {/* notifications unavailable */}
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(title: const Text('数据备份与迁移')),
      body: ListView(
        padding: const EdgeInsets.all(20),
        children: [
          // Notice banner
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: AppColors.primary.withAlpha(15),
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: AppColors.primary.withAlpha(60)),
            ),
            child: const Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Icon(Icons.info_outline, color: AppColors.primary, size: 20),
                SizedBox(width: 10),
                Expanded(
                  child: Text(
                    '您的数据目前存储在本机，建议定期备份。联网版上线后，您的数据将自动同步到云端，无需手动备份。',
                    style: TextStyle(fontSize: 13, color: AppColors.primary, height: 1.6),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 28),

          // Export section
          const _SectionTitle(icon: Icons.upload_outlined, title: '导出备份'),
          const SizedBox(height: 10),
          // Save-location selector (remembers the last folder).
          Row(children: [
            const Icon(Icons.folder_outlined, size: 18, color: AppColors.textSecondary),
            const SizedBox(width: 8),
            Expanded(
              child: Text('保存位置：$_exportDirLabel/', style: const TextStyle(fontSize: 12, color: AppColors.textSecondary)),
            ),
            TextButton(
              onPressed: _exporting ? null : _pickFolder,
              style: TextButton.styleFrom(padding: const EdgeInsets.symmetric(horizontal: 8), minimumSize: Size.zero, tapTargetSize: MaterialTapTargetSize.shrinkWrap),
              child: const Text('选择文件夹', style: TextStyle(fontSize: 13)),
            ),
          ]),
          const SizedBox(height: 12),
          _ActionCard(
            icon: Icons.data_object,
            title: '导出为 JSON（完整备份）',
            subtitle: '包含全部数据与设置，可用于恢复',
            color: AppColors.primary,
            loading: _exporting,
            onTap: () => _export(true),
          ),
          const SizedBox(height: 10),
          _ActionCard(
            icon: Icons.table_chart_outlined,
            title: '导出为 CSV（可查看）',
            subtitle: '适合用电子表格打开查阅',
            color: const Color(0xFF2E7D32),
            loading: _exporting,
            onTap: () => _export(false),
          ),

          // Inline export status (grey, small) — stays until the next export.
          if (_exportStatus != null) ...[
            const SizedBox(height: 12),
            Text(_exportStatus!, style: const TextStyle(fontSize: 12, color: AppColors.textSecondary, height: 1.5)),
          ],

          const SizedBox(height: 28),

          // Restore from backup section
          Row(children: [
            const _SectionTitle(icon: Icons.restore_outlined, title: '从备份恢复'),
            const Spacer(),
            IconButton(icon: const Icon(Icons.refresh, size: 18, color: AppColors.textSecondary), onPressed: _loadBackupFiles, tooltip: '刷新列表'),
          ]),

          // Inline restore status (grey, small) — stays until the next restore.
          if (_restoreStatus != null) ...[
            const SizedBox(height: 4),
            Text(_restoreStatus!, style: const TextStyle(fontSize: 12, color: AppColors.textSecondary, height: 1.5)),
          ],
          const SizedBox(height: 8),

          if (_loadingFiles)
            const Center(child: Padding(padding: EdgeInsets.all(20), child: CircularProgressIndicator(color: AppColors.primary)))
          else if (_backupFiles.isEmpty)
            Container(
              padding: const EdgeInsets.all(20),
              decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(12)),
              child: const Center(
                child: Text('暂无备份文件\n先点击上方按钮导出备份', textAlign: TextAlign.center, style: TextStyle(color: AppColors.textSecondary, fontSize: 14, height: 1.6)),
              ),
            )
          else
            ..._backupFiles.map((f) => _BackupFileCard(file: f, onRestore: () => _importFrom(f))),
        ],
      ),
    );
  }
}

class _BackupFileCard extends StatelessWidget {
  final File file;
  final VoidCallback onRestore;
  const _BackupFileCard({required this.file, required this.onRestore});

  @override
  Widget build(BuildContext context) {
    final name = file.path.split('/').last;
    final stat = file.statSync();
    final modified = stat.modified;
    final dateStr = '${modified.year}-${modified.month.toString().padLeft(2,'0')}-${modified.day.toString().padLeft(2,'0')} '
        '${modified.hour.toString().padLeft(2,'0')}:${modified.minute.toString().padLeft(2,'0')}';
    final sizeKb = (stat.size / 1024).toStringAsFixed(1);

    return Card(
      margin: const EdgeInsets.only(bottom: 8),
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Row(children: [
          const Icon(Icons.insert_drive_file_outlined, color: AppColors.primary, size: 28),
          const SizedBox(width: 12),
          Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(name, style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 13), overflow: TextOverflow.ellipsis),
            const SizedBox(height: 3),
            Text('$dateStr  ·  ${sizeKb}KB', style: const TextStyle(fontSize: 11, color: AppColors.textSecondary)),
          ])),
          TextButton(
            onPressed: onRestore,
            style: TextButton.styleFrom(
              backgroundColor: AppColors.accent.withAlpha(20),
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
              minimumSize: Size.zero,
              tapTargetSize: MaterialTapTargetSize.shrinkWrap,
            ),
            child: const Text('恢复', style: TextStyle(color: AppColors.accent, fontWeight: FontWeight.w600, fontSize: 13)),
          ),
        ]),
      ),
    );
  }
}

class _SectionTitle extends StatelessWidget {
  final IconData icon;
  final String title;
  const _SectionTitle({required this.icon, required this.title});

  @override
  Widget build(BuildContext context) => Row(children: [
        Icon(icon, color: AppColors.textSecondary, size: 18),
        const SizedBox(width: 6),
        Text(title, style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700, color: AppColors.textSecondary, letterSpacing: 0.5)),
      ]);
}

class _ActionCard extends StatelessWidget {
  final IconData icon;
  final String title;
  final String subtitle;
  final Color color;
  final bool loading;
  final VoidCallback onTap;

  const _ActionCard({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.color,
    required this.loading,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Card(
      child: InkWell(
        onTap: loading ? null : onTap,
        borderRadius: BorderRadius.circular(12),
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Row(children: [
            Container(
              width: 44,
              height: 44,
              decoration: BoxDecoration(color: color.withAlpha(25), shape: BoxShape.circle),
              child: loading
                  ? Padding(
                      padding: const EdgeInsets.all(10),
                      child: CircularProgressIndicator(strokeWidth: 2, color: color),
                    )
                  : Icon(icon, color: color, size: 22),
            ),
            const SizedBox(width: 14),
            Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(title, style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 14)),
              const SizedBox(height: 2),
              Text(subtitle, style: const TextStyle(fontSize: 12, color: AppColors.textSecondary)),
            ])),
            Icon(Icons.chevron_right, color: loading ? AppColors.textHint : AppColors.textSecondary),
          ]),
        ),
      ),
    );
  }
}
