import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../theme/app_theme.dart';
import '../../providers/user_provider.dart';
import '../../providers/medication_provider.dart';
import '../../providers/record_providers.dart';
import '../../utils/date_utils.dart';
import '../../widgets/common_widgets.dart';
import 'follow_up_screen.dart';
import 'medication_voice.dart';

class ReminderScreen extends StatelessWidget {
  const ReminderScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final user = context.watch<UserProvider>();
    return Scaffold(
      backgroundColor: AppColors.background,
      body: SafeArea(
        child: RefreshIndicator(
          onRefresh: () async {
            final med = context.read<MedicationProvider>();
            final apt = context.read<AppointmentProvider>();
            await med.load();
            await apt.load();
          },
          child: CustomScrollView(
            slivers: [
              SliverToBoxAdapter(child: _buildHeader(context, user.nickname)),
              SliverPadding(
                padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
                sliver: SliverList(
                  delegate: SliverChildListDelegate([
                    const SizedBox(height: 8),
                    const _MedicationCard(),
                    const SizedBox(height: 12),
                    const _AppointmentCard(),
                    const SizedBox(height: 20),
                  ]),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildHeader(BuildContext context, String nickname) {
    return Container(
      padding: const EdgeInsets.fromLTRB(20, 20, 20, 16),
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          colors: [AppColors.primary, AppColors.primaryLight],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  AppDateUtils.greeting(nickname),
                  style: const TextStyle(fontSize: 22, fontWeight: FontWeight.bold, color: Colors.white),
                ),
                const SizedBox(height: 4),
                Text(
                  AppDateUtils.formatDate(DateTime.now()),
                  style: const TextStyle(fontSize: 14, color: Colors.white70),
                ),
              ],
            ),
          ),
          IconButton(
            icon: const Icon(Icons.auto_awesome, color: Colors.white),
            tooltip: '智能输入',
            onPressed: () => showMedicationVoiceInput(context),
          ),
        ],
      ),
    );
  }
}

// ── Medication reminder card ───────────────────────────────────────────────────

// All four selectable statuses. Selecting any of them records the choice and
// removes the item from today's reminder list. '未服用' (not_taken) is an
// explicit choice that creates a record — distinct from 'pending' (no record).
const _medStatusOptions = [
  ('not_taken', '未服用'),
  ('taken', '已服用'),
  ('delayed', '延迟服用'),
  ('early', '提早服用'),
];

// Statuses that count as "took the medication" (shown in 服药记录, completion).
const _medTakenStatuses = {'taken', 'delayed', 'early'};

Color _medStatusColor(String s) {
  switch (s) {
    case 'taken':
      return AppColors.success;
    case 'delayed':
      return AppColors.warning;
    case 'early':
      return AppColors.prescriptionTag;
    case 'missed':
    case 'not_taken':
      return AppColors.error;
    default: // pending
      return AppColors.textSecondary;
  }
}

String _medStatusLabel(String s) {
  switch (s) {
    case 'taken':
      return '已服用';
    case 'delayed':
      return '延迟服用';
    case 'early':
      return '提早服用';
    case 'missed':
      return '漏服';
    case 'not_taken':
      return '未服用';
    default:
      return '未服用';
  }
}

class _MedicationCard extends StatelessWidget {
  const _MedicationCard();

  @override
  Widget build(BuildContext context) {
    final medProvider = context.watch<MedicationProvider>();
    final items = medProvider.todayMedItems();
    // Only un-acted (pending) items appear here; once a status is chosen the
    // record is created and the item moves to 服药记录.
    final pending = items.where((m) => m.status == 'pending').toList();
    final completed = items.where((m) => _medTakenStatuses.contains(m.status)).length;

    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(Icons.medication_outlined, color: AppColors.primary),
              const SizedBox(width: 8),
              const Text('今日用药提醒', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700)),
              const Spacer(),
              if (items.isNotEmpty)
                Text(
                  '$completed/${items.length} 已服用',
                  style: const TextStyle(fontSize: 13, color: AppColors.primary, fontWeight: FontWeight.w600),
                ),
            ],
          ),
          const SizedBox(height: 12),
          if (items.isEmpty)
            const Text('暂无用药计划，可在「记录」中添加药品', style: TextStyle(color: AppColors.textSecondary, fontSize: 14))
          else if (pending.isEmpty)
            const Text('今日用药已全部记录 👍', style: TextStyle(color: AppColors.textSecondary, fontSize: 14))
          else
            ...pending.map((item) => _MedicationItem(item: item)),
        ],
      ),
    );
  }
}

class _MedicationItem extends StatelessWidget {
  final TodayMedItem item;

  const _MedicationItem({required this.item});

  @override
  Widget build(BuildContext context) {
    final med = item.medication;
    final isPrescription = med.medicationType == 'prescription';
    final tagColor = isPrescription ? AppColors.prescriptionTag : AppColors.supplementTag;
    final current = item.status;

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                width: 4,
                height: 38,
                decoration: BoxDecoration(color: tagColor, borderRadius: BorderRadius.circular(2)),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(children: [
                      Flexible(
                        child: Text('${med.name}  ${med.dosage}${med.unit}', style: const TextStyle(fontWeight: FontWeight.w600), overflow: TextOverflow.ellipsis),
                      ),
                      const SizedBox(width: 6),
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 1),
                        decoration: BoxDecoration(color: tagColor.withAlpha(25), borderRadius: BorderRadius.circular(4)),
                        child: Text(isPrescription ? '处方药' : '补剂', style: TextStyle(fontSize: 10, color: tagColor, fontWeight: FontWeight.w600)),
                      ),
                    ]),
                    const SizedBox(height: 3),
                    Row(children: [
                      const Icon(Icons.schedule, size: 13, color: AppColors.textSecondary),
                      const SizedBox(width: 4),
                      Text(item.scheduledTime, style: const TextStyle(fontSize: 13, color: AppColors.textSecondary)),
                      if (current != 'pending') ...[
                        const SizedBox(width: 8),
                        Text(
                          '· ${_medStatusLabel(current)}',
                          style: TextStyle(fontSize: 12, color: _medStatusColor(current), fontWeight: FontWeight.w600),
                        ),
                      ],
                    ]),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: _medStatusOptions.map((o) {
              final selected = current == o.$1;
              return _MedStatusButton(
                label: o.$2,
                color: _medStatusColor(o.$1),
                selected: selected,
                onTap: () => context.read<MedicationProvider>().setMedicationStatus(
                      medicationId: med.id!,
                      scheduledTime: item.scheduledTime,
                      status: o.$1,
                    ),
              );
            }).toList(),
          ),
        ],
      ),
    );
  }
}

class _MedStatusButton extends StatelessWidget {
  final String label;
  final Color color;
  final bool selected;
  final VoidCallback onTap;

  const _MedStatusButton({required this.label, required this.color, required this.selected, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(16),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
        decoration: BoxDecoration(
          color: selected ? color : Colors.transparent,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: selected ? color : const Color(0xFFCCCCCC)),
        ),
        child: Text(
          label,
          style: TextStyle(
            fontSize: 12,
            color: selected ? Colors.white : const Color(0xFF333333),
            fontWeight: selected ? FontWeight.w600 : FontWeight.normal,
          ),
        ),
      ),
    );
  }
}

// ── Appointment card ──────────────────────────────────────────────────────────

class _AppointmentCard extends StatelessWidget {
  const _AppointmentCard();

  @override
  Widget build(BuildContext context) {
    final upcoming = context.watch<UpcomingAppointmentProvider>().items;

    return AppCard(
      onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const FollowUpScreen())),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(Icons.local_hospital_outlined, color: AppColors.primary),
              const SizedBox(width: 8),
              const Text('复诊提醒', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700)),
              const Spacer(),
              const Text('管理', style: TextStyle(fontSize: 13, color: AppColors.textSecondary)),
              const Icon(Icons.chevron_right, size: 18, color: AppColors.textHint),
            ],
          ),
          const SizedBox(height: 12),
          if (upcoming.isEmpty)
            const Text('暂无待就诊的复诊计划', style: TextStyle(color: AppColors.textSecondary, fontSize: 14))
          else
            ...upcoming.map((u) => Padding(
                  padding: const EdgeInsets.symmetric(vertical: 6),
                  child: Row(
                    children: [
                      const Icon(Icons.event_outlined, size: 18, color: AppColors.primary),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                          // 医院名 only — no doctor / "·" separator.
                          Text(
                            u.hospital.isEmpty ? '复诊' : u.hospital,
                            style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 14),
                          ),
                          Text(u.time != null ? '${u.date} ${u.time}' : u.date, style: const TextStyle(fontSize: 12, color: AppColors.textSecondary)),
                        ]),
                      ),
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                        decoration: BoxDecoration(color: AppColors.accent.withAlpha(30), borderRadius: BorderRadius.circular(12)),
                        child: Text(AppDateUtils.relativeDate(u.date), style: const TextStyle(fontSize: 12, color: AppColors.accent, fontWeight: FontWeight.w600)),
                      ),
                    ],
                  ),
                )),
        ],
      ),
    );
  }
}

