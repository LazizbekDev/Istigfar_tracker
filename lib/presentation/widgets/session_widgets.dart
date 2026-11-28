import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/theme/app_theme.dart';
import '../../core/utils/formatters.dart';
import '../../data/repositories/settings_repository.dart';
import '../../domain/entities/session.dart';
import '../providers/data_providers.dart';
import 'common.dart';

/// Formats a session's count, marking estimates with "~".
String sessionCountText(Session s) => switch (s.countType) {
      CountType.exact => Fmt.number(s.exactCount ?? 0),
      CountType.estimated => '~${Fmt.number(s.estimatedCount ?? 0)}',
      CountType.none => '—',
    };

/// Prefix "~" when a total contains estimated counts.
String totalText(int value, {required bool estimated}) =>
    '${estimated ? '~' : ''}${Fmt.number(value)}';

/// Small badge clearly stating whether a count is exact or estimated.
class CountTypeBadge extends StatelessWidget {
  final Session session;
  const CountTypeBadge(this.session, {super.key});

  @override
  Widget build(BuildContext context) {
    return switch (session.countType) {
      CountType.exact => const Pill(
          text: 'Aniq',
          background: AppColors.secondaryContainer,
          foreground: AppColors.onSecondaryContainer,
        ),
      CountType.estimated => const Pill(text: 'Taxminiy'),
      CountType.none => const Pill(text: 'Faqat vaqt'),
    };
  }
}

/// One row in history / day-detail lists.
class SessionTile extends StatelessWidget {
  final Session session;
  final VoidCallback? onTap;
  final bool showDate;

  const SessionTile({
    super.key,
    required this.session,
    this.onTap,
    this.showDate = false,
  });

  @override
  Widget build(BuildContext context) {
    final s = session;
    final when = s.isManual
        ? 'Qo\'lda kiritilgan'
        : '${Fmt.time(s.startedAt)} – ${Fmt.time(s.endedAt)}';
    return Material(
      color: AppColors.surfaceContainer,
      borderRadius: BorderRadius.circular(AppRadius.lg),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(AppSpace.md),
          child: Row(
            children: [
              IconBadge(
                icon: s.isManual ? Icons.edit_note : Icons.timer_outlined,
                background: s.isManual
                    ? AppColors.secondaryContainer
                    : AppColors.primaryFixed,
                foreground: s.isManual
                    ? AppColors.onSecondaryContainer
                    : AppColors.onPrimaryFixed,
              ),
              const SizedBox(width: AppSpace.md),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      showDate ? Fmt.dateWithWeekday(s.date) : when,
                      style: AppText.labelMd,
                    ),
                    const SizedBox(height: 2),
                    Text(
                      '${sessionCountText(s)} istig\'for',
                      style: AppText.headlineSm
                          .copyWith(fontFeatures: AppText.tabular),
                    ),
                    Text(
                      showDate
                          ? '$when · ${Fmt.duration(s.activeSeconds)}'
                          : Fmt.duration(s.activeSeconds),
                      style: AppText.bodySm,
                    ),
                  ],
                ),
              ),
              CountTypeBadge(s),
              const SizedBox(width: 4),
              const Icon(Icons.chevron_right,
                  size: 20, color: AppColors.outline),
            ],
          ),
        ),
      ),
    );
  }
}

/// Dialog to change the target. Saves via [targetProvider].
Future<void> editTargetDialog(BuildContext context, WidgetRef ref) async {
  final controller =
      TextEditingController(text: ref.read(targetProvider).toString());
  final formKey = GlobalKey<FormState>();
  final value = await showDialog<int>(
    context: context,
    builder: (ctx) => AlertDialog(
      title: const Text('Maqsadni o\'zgartirish'),
      content: Form(
        key: formKey,
        child: TextFormField(
          controller: controller,
          autofocus: true,
          keyboardType: TextInputType.number,
          inputFormatters: [FilteringTextInputFormatter.digitsOnly],
          decoration: const InputDecoration(
            labelText: 'Istig\'for soni',
            hintText: 'masalan, 40000',
          ),
          validator: (v) {
            final n = int.tryParse(v ?? '');
            if (n == null || n <= 0) return 'Musbat son kiriting';
            if (n > SettingsRepository.maxTarget) return 'Juda katta qiymat';
            return null;
          },
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(ctx),
          child: const Text('Bekor qilish'),
        ),
        TextButton(
          onPressed: () {
            if (formKey.currentState!.validate()) {
              Navigator.pop(ctx, int.parse(controller.text));
            }
          },
          child: const Text('Saqlash'),
        ),
      ],
    ),
  );
  if (value != null) {
    await ref.read(targetProvider.notifier).set(value);
    if (context.mounted) showMessage(context, 'Maqsad yangilandi');
  }
}
