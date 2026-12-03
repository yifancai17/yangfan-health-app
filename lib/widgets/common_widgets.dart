import 'package:flutter/material.dart';
import '../theme/app_theme.dart';

// ── Section header ────────────────────────────────────────────────────────────
class SectionHeader extends StatelessWidget {
  final String title;
  final Widget? trailing;
  const SectionHeader({super.key, required this.title, this.trailing});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(0, 4, 0, 8),
      child: Row(
        children: [
          Text(title, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700, color: AppColors.textPrimary)),
          const Spacer(),
          ?trailing,
        ],
      ),
    );
  }
}

// ── Score slider ──────────────────────────────────────────────────────────────
class ScoreSlider extends StatelessWidget {
  final String label;
  final int value;
  final ValueChanged<int> onChanged;
  final String? lowLabel;
  final String? highLabel;

  const ScoreSlider({
    super.key,
    required this.label,
    required this.value,
    required this.onChanged,
    this.lowLabel,
    this.highLabel,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Text(label, style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w600)),
            const Spacer(),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
              decoration: BoxDecoration(color: AppColors.primary, borderRadius: BorderRadius.circular(20)),
              child: Text('$value', style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold)),
            ),
          ],
        ),
        Slider(
          value: value.toDouble(),
          min: 1,
          max: 10,
          divisions: 9,
          onChanged: (v) => onChanged(v.round()),
        ),
        if (lowLabel != null || highLabel != null)
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(lowLabel ?? '', style: const TextStyle(fontSize: 12, color: AppColors.textSecondary)),
                Text(highLabel ?? '', style: const TextStyle(fontSize: 12, color: AppColors.textSecondary)),
              ],
            ),
          ),
      ],
    );
  }
}

// ── Multi-select chips ────────────────────────────────────────────────────────
class MultiSelectChips extends StatelessWidget {
  final String label;
  final List<String> options;
  final Set<String> selected;
  final ValueChanged<String> onToggle;

  const MultiSelectChips({
    super.key,
    required this.label,
    required this.options,
    required this.selected,
    required this.onToggle,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (label.isNotEmpty)
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: Text(label, style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w600)),
          ),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: options.map((o) {
            final sel = selected.contains(o);
            return FilterChip(
              label: Text(o),
              selected: sel,
              onSelected: (_) => onToggle(o),
              backgroundColor: AppColors.chipUnselectedBg,
              selectedColor: AppColors.chipSelectedBg,
              checkmarkColor: Colors.white,
              labelStyle: TextStyle(
                fontSize: 13,
                color: sel ? Colors.white : AppColors.chipUnselectedText,
                fontWeight: sel ? FontWeight.w600 : FontWeight.normal,
              ),
              side: BorderSide(color: sel ? AppColors.chipSelectedBg : AppColors.chipUnselectedBorder),
            );
          }).toList(),
        ),
      ],
    );
  }
}

// ── Single-select option chip ─────────────────────────────────────────────────
// Unselected: grey (#E8E8E8) background, dark (#333333) text, light (#CCCCCC)
// border. Selected: teal background with white text.
class OptionChip extends StatelessWidget {
  final String label;
  final bool selected;
  final VoidCallback onSelected;

  const OptionChip({super.key, required this.label, required this.selected, required this.onSelected});

  @override
  Widget build(BuildContext context) {
    return ChoiceChip(
      label: Text(label),
      selected: selected,
      onSelected: (_) => onSelected(),
      backgroundColor: const Color(0xFFE8E8E8),
      selectedColor: AppColors.primary,
      labelStyle: TextStyle(
        fontSize: 13,
        color: selected ? Colors.white : const Color(0xFF333333),
        fontWeight: selected ? FontWeight.w600 : FontWeight.normal,
      ),
      side: BorderSide(color: selected ? AppColors.primary : const Color(0xFFCCCCCC)),
    );
  }
}

// ── Empty state ───────────────────────────────────────────────────────────────
class EmptyState extends StatelessWidget {
  final String message;
  final IconData icon;
  const EmptyState({super.key, required this.message, this.icon = Icons.inbox_outlined});

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(40),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 56, color: AppColors.textHint),
            const SizedBox(height: 16),
            Text(message, textAlign: TextAlign.center, style: const TextStyle(color: AppColors.textSecondary, fontSize: 14, height: 1.6)),
          ],
        ),
      ),
    );
  }
}

// ── Recommended tag ───────────────────────────────────────────────────────────
class RecommendedTag extends StatelessWidget {
  const RecommendedTag({super.key});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
      decoration: BoxDecoration(color: AppColors.recommended, borderRadius: BorderRadius.circular(4)),
      child: const Text('推荐', style: TextStyle(color: Colors.white, fontSize: 10, fontWeight: FontWeight.bold)),
    );
  }
}

// ── App card ──────────────────────────────────────────────────────────────────
class AppCard extends StatelessWidget {
  final Widget child;
  final EdgeInsets? padding;
  final VoidCallback? onTap;

  const AppCard({super.key, required this.child, this.padding, this.onTap});

  @override
  Widget build(BuildContext context) {
    return Card(
      // Zero margin so the card stretches to its container's edges; the parent
      // (record forms use a 16px-padded scroll view) supplies the 16px gap,
      // giving a consistent 16px on all sides instead of the default extra 4px.
      margin: EdgeInsets.zero,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(12),
        child: Padding(
          padding: padding ?? const EdgeInsets.all(16),
          child: child,
        ),
      ),
    );
  }
}

// ── Notes field ───────────────────────────────────────────────────────────────
class NotesField extends StatelessWidget {
  final TextEditingController controller;
  final String hint;

  const NotesField({super.key, required this.controller, this.hint = '添加备注（可选）'});

  @override
  Widget build(BuildContext context) {
    return TextField(
      controller: controller,
      maxLines: 4,
      decoration: InputDecoration(hintText: hint, alignLabelWithHint: true),
    );
  }
}

// ── Save button ───────────────────────────────────────────────────────────────
class SaveButton extends StatelessWidget {
  final VoidCallback onPressed;
  final String label;

  const SaveButton({super.key, required this.onPressed, this.label = '保存'});

  @override
  Widget build(BuildContext context) {
    // SafeArea keeps the button clear of the system / gesture nav bar so it's
    // never cut off by the screen edge; `minimum` guarantees at least 16px of
    // bottom padding even on devices with no bottom inset.
    return SafeArea(
      top: false,
      left: false,
      right: false,
      minimum: const EdgeInsets.only(bottom: 16),
      child: SizedBox(
        width: double.infinity,
        child: ElevatedButton(onPressed: onPressed, child: Text(label)),
      ),
    );
  }
}

// ── Date picker row ───────────────────────────────────────────────────────────
class DatePickerRow extends StatelessWidget {
  final String label;
  final String value;
  final VoidCallback onTap;

  const DatePickerRow({super.key, required this.label, required this.value, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
        decoration: BoxDecoration(
          border: Border.all(color: AppColors.divider),
          borderRadius: BorderRadius.circular(10),
          color: Colors.white,
        ),
        child: Row(
          children: [
            Text(label, style: const TextStyle(color: AppColors.textSecondary, fontSize: 14)),
            const Spacer(),
            Text(value, style: const TextStyle(fontWeight: FontWeight.w500)),
            const SizedBox(width: 8),
            const Icon(Icons.calendar_today_outlined, size: 18, color: AppColors.textSecondary),
          ],
        ),
      ),
    );
  }
}
