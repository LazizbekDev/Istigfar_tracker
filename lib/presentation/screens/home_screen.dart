import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/theme/app_theme.dart';
import '../../core/utils/formatters.dart';
import '../providers/core_providers.dart';
import '../providers/data_providers.dart';
import '../widgets/common.dart';
import '../widgets/session_widgets.dart';
import 'active_session_screen.dart';
import 'app_shell.dart';
import 'history_screen.dart';
import 'manual_entry_screen.dart';
import 'settings_screen.dart';

class HomeScreen extends ConsumerWidget {
  const HomeScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final today = ref.watch(todayProvider);
    final progress = ref.watch(progressProvider);
    final firstDay = ref.watch(firstActivityDateProvider);
    final active = ref.watch(activeSessionProvider).value;

    return SafeArea(
      bottom: false,
      child: Column(
        children: [
          ScreenHeader(
            title: 'Sakina',
            subtitle: 'Bosh sahifa',
            actions: [
              IconButton(
                tooltip: 'Sozlamalar',
                icon: const Icon(Icons.settings_outlined,
                    size: 22, color: AppColors.onSurfaceVariant),
                onPressed: () => Navigator.of(context).push(
                    MaterialPageRoute(builder: (_) => const SettingsScreen())),
              ),
              const SizedBox(width: 4),
              Tooltip(
                message: 'Seans tarixi',
                child: Material(
                  color: AppColors.primary,
                  shape: const CircleBorder(),
                  child: InkWell(
                    customBorder: const CircleBorder(),
                    onTap: () => Navigator.of(context).push(MaterialPageRoute(
                        builder: (_) => const HistoryScreen())),
                    child: const SizedBox(
                      width: 32,
                      height: 32,
                      child: Icon(Icons.history,
                          size: 18, color: AppColors.onPrimary),
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 8),
            ],
          ),
          Expanded(
            child: ListView(
              padding: const EdgeInsets.fromLTRB(
                  AppSpace.margin, AppSpace.xs, AppSpace.margin, AppSpace.lg),
              children: [
                // Greeting row
                Row(
                  children: [
                    const Text('BISMILLAH', style: AppText.eyebrow),
                    const Spacer(),
                    GestureDetector(
                      onTap: () => editTargetDialog(context, ref),
                      child: Pill(
                        text: 'Maqsad: ${Fmt.number(progress.target)}',
                        padding: const EdgeInsets.symmetric(
                            horizontal: 8, vertical: 3),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: AppSpace.xs),
                Row(
                  crossAxisAlignment: CrossAxisAlignment.baseline,
                  textBaseline: TextBaseline.alphabetic,
                  children: [
                    Expanded(
                      child: Text(Fmt.hijriWithWeekday(today),
                          style: AppText.headlineMd),
                    ),
                    if (firstDay != null)
                      Text(
                        'Niyatning ${firstDay.daysUntil(today) + 1}-kuni',
                        style: AppText.labelSm.copyWith(
                            color: AppColors.secondary,
                            fontWeight: FontWeight.w500),
                      ),
                  ],
                ),
                const SizedBox(height: AppSpace.lg),
                const _TotalCard(),
                const SizedBox(height: AppSpace.lg),
                const _RemainingCard(),
                const SizedBox(height: AppSpace.sm),
                const _TodayCard(),
                const SizedBox(height: AppSpace.lg),
                PrimaryButton(
                  label: active != null ? 'Seansga qaytish' : 'Boshlash',
                  icon: active != null ? Icons.timer_outlined : Icons.air,
                  onPressed: () => _startOrResume(context, ref),
                ),
                const SizedBox(height: AppSpace.sm),
                Center(
                  child: QuietButton(
                    label: '+ Avvalgi seansni qo\'shish',
                    icon: Icons.edit_note,
                    onPressed: () => Navigator.of(context).push(
                        MaterialPageRoute(
                            builder: (_) => const ManualEntryScreen())),
                  ),
                ),
                const SizedBox(height: AppSpace.lg),
                const _QuoteCard(),
                const SizedBox(height: AppSpace.lg),
                const _ReminderCard(),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Future<void> _startOrResume(BuildContext context, WidgetRef ref) async {
    HapticFeedback.lightImpact();
    await ref.read(activeSessionProvider.notifier).start();
    if (!context.mounted) return;
    await Navigator.of(context).push(ActiveSessionScreen.route());
  }
}

class _TotalCard extends ConsumerWidget {
  const _TotalCard();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final p = ref.watch(progressProvider);
    final totals = p.totals;
    final combined = totals.combined;
    final estFrac = combined == 0 ? 0.0 : totals.estimated / combined;

    return AppCard(
      child: Column(
        children: [
          SizedBox(
            width: 224,
            height: 224,
            child: ProgressRing(
              fraction: p.fraction,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Text('UMUMIY NATIJA', style: AppText.eyebrow),
                  const SizedBox(height: 4),
                  FittedBox(
                    child: Text(
                      totalText(p.completed, estimated: p.includesEstimates),
                      style: AppText.displayCounter,
                    ),
                  ),
                  Text('${Fmt.number(p.target)} dan',
                      style: AppText.labelMd),
                  const SizedBox(height: 8),
                  Pill(
                    text: '${Fmt.percent(p.fraction)} bajarildi',
                    icon: Icons.spa_outlined,
                    background: AppColors.secondaryContainer,
                    foreground: AppColors.onSecondaryContainer,
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: AppSpace.md),
          Container(
            padding: const EdgeInsets.all(AppSpace.md),
            decoration: BoxDecoration(
              color: AppColors.surfaceContainer,
              borderRadius: BorderRadius.circular(AppRadius.lg),
            ),
            child: Column(
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text('Zikr tarkibi',
                          style: AppText.labelSm,
                          overflow: TextOverflow.ellipsis),
                    ),
                    const SizedBox(width: 8),
                    Flexible(
                      child: Text(
                        totals.includesEstimates
                            ? 'Sur\'at asosida'
                            : 'Qayd etilgan',
                        textAlign: TextAlign.end,
                        overflow: TextOverflow.ellipsis,
                        style: AppText.labelSm.copyWith(
                            color: AppColors.secondary,
                            fontWeight: FontWeight.w500),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 6),
                ClipRRect(
                  borderRadius: BorderRadius.circular(999),
                  child: SizedBox(
                    height: 6,
                    child: combined == 0
                        ? const ColoredBox(color: AppColors.surfaceDim)
                        : Row(children: [
                            Expanded(
                              flex: (estFrac * 1000).round(),
                              child:
                                  const ColoredBox(color: AppColors.primary),
                            ),
                            Expanded(
                              flex: ((1 - estFrac) * 1000).round(),
                              child: const ColoredBox(
                                  color: AppColors.secondaryFixedDim),
                            ),
                          ]),
                  ),
                ),
                const SizedBox(height: 6),
                Row(
                  children: [
                    Flexible(
                      child: _Legend(
                        color: AppColors.primary,
                        text: '${Fmt.number(totals.estimated)} taxminiy',
                      ),
                    ),
                    const SizedBox(width: 8),
                    _Legend(
                      color: AppColors.secondaryFixedDim,
                      text: '${Fmt.number(totals.exact)} aniq',
                    ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _Legend extends StatelessWidget {
  final Color color;
  final String text;
  const _Legend({required this.color, required this.text});

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 8,
          height: 8,
          decoration: BoxDecoration(color: color, shape: BoxShape.circle),
        ),
        const SizedBox(width: 4),
        Flexible(
          child: Text(text,
              style: AppText.labelSm, overflow: TextOverflow.ellipsis),
        ),
      ],
    );
  }
}

/// Card with icon badge, label row, headline and body (design info cards).
class InfoCard extends StatelessWidget {
  final IconData icon;
  final Color iconBackground;
  final Color iconForeground;
  final String label;
  final Widget? trailing;
  final String headline;
  final String body;
  final VoidCallback? onTap;

  const InfoCard({
    super.key,
    required this.icon,
    this.iconBackground = AppColors.primaryFixed,
    this.iconForeground = AppColors.onPrimaryFixed,
    required this.label,
    this.trailing,
    required this.headline,
    required this.body,
    this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return AppCard(
      color: AppColors.surfaceContainer,
      padding: const EdgeInsets.all(AppSpace.md),
      onTap: onTap,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          IconBadge(
              icon: icon,
              background: iconBackground,
              foreground: iconForeground),
          const SizedBox(width: AppSpace.md),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(child: Text(label, style: AppText.labelMd)),
                    ?trailing,
                  ],
                ),
                const SizedBox(height: 2),
                Text(headline, style: AppText.headlineSm),
                const SizedBox(height: 2),
                Text(body, style: AppText.bodySm),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _RemainingCard extends ConsumerWidget {
  const _RemainingCard();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final p = ref.watch(progressProvider);
    final pace = ref.watch(effectivePaceProvider);

    if (p.isReached) {
      return InfoCard(
        icon: Icons.spa_outlined,
        label: 'Qolgan yo\'l',
        headline: 'Maqsadga yetildi',
        body:
            'Alhamdulillah. ${Fmt.number(p.completed)} istig\'for qayd etildi. '
            'Xohlasangiz, yangi maqsad belgilashingiz mumkin.',
        onTap: () => editTargetDialog(context, ref),
      );
    }

    if (pace == null) {
      return InfoCard(
        icon: Icons.timelapse,
        label: 'Qolgan yo\'l',
        trailing: const Pill(
            text: 'Kalibrlanmagan', background: AppColors.surfaceContainerHigh),
        headline: '${Fmt.number(p.remaining)} istig\'for qoldi',
        body: 'Qolgan vaqtni hisoblash uchun Kalibrlash bo\'limida '
            'sur\'atingizni o\'lchang.',
        onTap: () => ref.read(homeTabProvider.notifier).select(AppTab.calibration),
      );
    }

    final minutes = p.remainingMinutes ?? 0;
    return InfoCard(
      icon: Icons.timelapse,
      label: 'Qolgan yo\'l',
      trailing: Pill(
        text: '${Fmt.pace(pace.pace)} / daq',
        background: AppColors.surfaceContainerHigh,
        foreground: AppColors.secondary,
      ),
      headline: 'Taxminan ${Fmt.hours(minutes)}',
      body: '${p.includesEstimates ? '~' : ''}${Fmt.number(p.remaining)} '
          'istig\'for qoldi. Tabiiy sur\'atingiz asosida taxminiy hisob'
          '${pace.isPreliminary ? ' (sur\'at hali dastlabki)' : ''}.',
    );
  }
}

class _TodayCard extends ConsumerWidget {
  const _TodayCard();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final day = ref.watch(todayActivityProvider);
    final t = day.totals;
    final hasCounts = day.sessions.any((s) => s.count > 0 || s.isExact);

    return InfoCard(
      icon: Icons.wb_twilight,
      iconBackground: AppColors.secondaryContainer,
      iconForeground: AppColors.onSecondaryContainer,
      label: 'Bugungi faoliyat',
      trailing: day.isActive
          ? Text('${day.sessions.length} seans',
              style: AppText.labelSm.copyWith(color: AppColors.secondary))
          : null,
      headline: !day.isActive
          ? 'Bugun hali seans yo\'q'
          : hasCounts
              ? '${totalText(t.combined, estimated: t.includesEstimates)} istig\'for'
              : Fmt.minutesLong(t.totalSeconds),
      body: day.isActive
          ? 'Bugun ${Fmt.minutesLong(t.totalSeconds)} sokin zikr bilan o\'tdi.'
          : 'Bir necha daqiqa ham qalbga osoyishtalik beradi.',
    );
  }
}

class _QuoteCard extends StatelessWidget {
  const _QuoteCard();

  @override
  Widget build(BuildContext context) {
    return AppCard(
      padding: const EdgeInsets.all(AppSpace.md),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Row(
            children: [
              Icon(Icons.menu_book_outlined,
                  size: 18, color: AppColors.secondary),
              SizedBox(width: 6),
              Text('NUH SURASI 71:10', style: AppText.eyebrow),
            ],
          ),
          const SizedBox(height: AppSpace.xs),
          Text(
            '“Robbingizdan mag\'firat so\'rangiz, albatta, U o\'ta '
            'mag\'firatli zotdir.”',
            style: AppText.bodyMd.copyWith(
              color: AppColors.primaryContainer,
              fontStyle: FontStyle.italic,
              height: 1.6,
            ),
          ),
          const SizedBox(height: 4),
          Row(
            children: [
              Expanded(
                child: Text(
                  'فَقُلْتُ اسْتَغْفِرُوا رَبَّكُمْ إِنَّهُ كَانَ غَفَّارًا',
                  textDirection: TextDirection.rtl,
                  textAlign: TextAlign.left,
                  style: AppText.labelMd,
                ),
              ),
              Container(
                width: 6,
                height: 6,
                decoration: const BoxDecoration(
                    color: AppColors.secondaryContainer,
                    shape: BoxShape.circle),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _ReminderCard extends StatelessWidget {
  const _ReminderCard();

  @override
  Widget build(BuildContext context) {
    return AppCard(
      color: AppColors.surfaceContainer,
      padding: const EdgeInsets.all(AppSpace.md),
      child: Row(
        children: [
          Container(
            width: 56,
            height: 56,
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(AppRadius.lg),
              gradient: const LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [AppColors.surfaceContainerHigh, AppColors.secondaryFixedDim],
              ),
            ),
            child: const Icon(Icons.self_improvement,
                color: AppColors.primaryContainer, size: 28),
          ),
          const SizedBox(width: AppSpace.md),
          const Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('SOKIN ESLATMA', style: AppText.eyebrow),
                SizedBox(height: 2),
                Text(
                  'Niyatning ixlosi sondan muhimroq. Hatto bir necha hozir '
                  'nafas ham qalbni yuksaltiradi.',
                  style: AppText.bodySm,
                  maxLines: 3,
                  overflow: TextOverflow.ellipsis,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
