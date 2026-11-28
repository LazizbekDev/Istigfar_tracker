import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/theme/app_theme.dart';
import '../../core/utils/date_key.dart';
import '../../core/utils/formatters.dart';
import '../../domain/entities/calibration_measurement.dart';
import '../../domain/logic/pace_calculator.dart';
import '../providers/data_providers.dart';
import '../widgets/common.dart';
import 'calibration_session_screen.dart';

/// Calibration overview: the pace used for estimates, how it is derived,
/// the attention correction, and all measurements.
class CalibrationScreen extends ConsumerWidget {
  const CalibrationScreen({super.key});

  Future<void> _newMeasurement(BuildContext context, WidgetRef ref) async {
    final result = await Navigator.of(context).push<CalibrationResult>(
      MaterialPageRoute(builder: (_) => const CalibrationSessionScreen()),
    );
    if (result == null || !context.mounted) return;
    final eff = ref.read(effectivePaceProvider);
    showMessage(
      context,
      'O\'lchov saqlandi: ${Fmt.pace(result.measurement.pace)} / daq. '
      'Hisobdagi tezlik: ${eff == null ? '—' : Fmt.pace(eff.pace)} / daq.',
    );
  }

  Future<void> _delete(
      BuildContext context, WidgetRef ref, CalibrationMeasurement m) async {
    final ok = await confirmAction(
      context,
      title: 'O\'lchovni o\'chirasizmi?',
      message:
          '${Fmt.dateShort(DateKey.fromDateTime(m.measuredAt))}, ${Fmt.time(m.measuredAt)} — '
          '${m.count} ta, ${Fmt.pace(m.pace)} / daq.\n\n'
          'Hisobdagi tezlik qayta hisoblanadi. Avvalgi seanslar o\'zgarmaydi.',
      confirmLabel: 'O\'chirish',
      destructive: true,
    );
    if (!ok) return;
    await ref.read(calibrationProvider.notifier).delete(m.id);
    if (context.mounted) showMessage(context, 'O\'lchov o\'chirildi');
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final state = ref.watch(calibrationProvider).value;
    final summary = state?.summary;
    final measurements = state?.measurements ?? const [];
    final eff = ref.watch(effectivePaceProvider);

    return SafeArea(
      bottom: false,
      child: Column(
        children: [
          const ScreenHeader(title: 'Kalibrlash'),
          Expanded(
            child: ListView(
              padding: const EdgeInsets.fromLTRB(
                  AppSpace.margin, AppSpace.xs, AppSpace.margin, AppSpace.lg),
              children: [
                Text(
                  'Kalibrlash sizning qulay va barqaror istig\'for maromingizni '
                  'aniqlaydi. Maqsad tezlik emas, tabiiy ritm.',
                  style: AppText.bodySm,
                ),
                const SizedBox(height: AppSpace.lg),
                _EffectivePaceCard(eff: eff),
                const SizedBox(height: AppSpace.md),
                PrimaryButton(
                  label: 'Yangi o\'lchov',
                  icon: Icons.touch_app_outlined,
                  onPressed: () => _newMeasurement(context, ref),
                ),
                const SizedBox(height: AppSpace.lg),
                _CorrectionCard(summary: summary, eff: eff),
                const SizedBox(height: AppSpace.md),
                _VerifiedCard(eff: eff),
                if (summary != null) ...[
                  const SizedBox(height: AppSpace.lg),
                  const Text('KALIBRLASH NATIJALARI', style: AppText.eyebrow),
                  const SizedBox(height: AppSpace.sm),
                  StatGrid(tiles: [
                    StatTile(
                        label: 'O\'rtacha',
                        value: '${Fmt.pace(summary.average)} / daq'),
                    StatTile(
                        label: 'Mediana',
                        value: '${Fmt.pace(summary.median)} / daq'),
                    StatTile(
                        label: 'Eng yuqori',
                        value: '${Fmt.pace(summary.highest)} / daq'),
                    StatTile(
                        label: 'Eng past',
                        value: '${Fmt.pace(summary.lowest)} / daq'),
                    StatTile(
                        label: 'O\'lchovlar soni',
                        value: '${summary.measurementCount}'),
                  ]),
                ],
                const SizedBox(height: AppSpace.lg),
                const Text('O\'LCHOVLAR', style: AppText.eyebrow),
                const SizedBox(height: AppSpace.sm),
                if (measurements.isEmpty)
                  Text('Hali o\'lchov yo\'q.', style: AppText.bodySm)
                else
                  for (final m in measurements) ...[
                    _MeasurementTile(
                        m: m, onDelete: () => _delete(context, ref, m)),
                    const SizedBox(height: AppSpace.sm),
                  ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _EffectivePaceCard extends StatelessWidget {
  final EffectivePace? eff;
  const _EffectivePaceCard({required this.eff});

  String _source(EffectivePace e) {
    final pct = (e.correction * 100).round();
    switch (e.source) {
      case PaceSource.calibration:
        return 'Kalibrlash medianasi ${Fmt.pace(e.calibration!.median)} × '
            '$pct% diqqat tuzatmasi';
      case PaceSource.blended:
        return 'Kalibrlash (${Fmt.pace(e.correctedCalibration!)}) va '
            '${e.verifiedCount} ta haqiqiy seans (${Fmt.pace(e.verifiedMedian!)}) '
            'aralashmasi';
      case PaceSource.verified:
        return '${e.verifiedCount} ta haqiqiy seans medianasi';
    }
  }

  @override
  Widget build(BuildContext context) {
    final e = eff;
    return AppCard(
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text('HISOBDAGI TEZLIK', style: AppText.eyebrow),
                const SizedBox(height: 4),
                if (e == null) ...[
                  const Text('Hali o\'lchanmagan', style: AppText.headlineMd),
                  const SizedBox(height: 4),
                  Text(
                    'O\'lchovsiz seanslar faqat vaqt bilan saqlanadi — '
                    'taxminiy son o\'ylab topilmaydi.',
                    style: AppText.bodySm,
                  ),
                ] else ...[
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.baseline,
                    textBaseline: TextBaseline.alphabetic,
                    children: [
                      Text(Fmt.pace(e.pace), style: AppText.displayCounter),
                      const SizedBox(width: 6),
                      Text('/ daq', style: AppText.bodyMd),
                    ],
                  ),
                  Text(_source(e), style: AppText.bodySm),
                  const SizedBox(height: AppSpace.sm),
                  e.isPreliminary
                      ? const Pill(
                          text: 'Dastlabki · ma\'lumot hali kam',
                          icon: Icons.info_outline,
                          padding:
                              EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                        )
                      : const Pill(
                          text: 'Barqaror',
                          icon: Icons.check,
                          background: AppColors.secondaryContainer,
                          foreground: AppColors.onSecondaryContainer,
                          padding:
                              EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                        ),
                ],
              ],
            ),
          ),
          const IconBadge(
            icon: Icons.tune,
            size: 48,
            background: AppColors.secondaryContainer,
            foreground: AppColors.onSecondaryContainer,
          ),
        ],
      ),
    );
  }
}

class _CorrectionCard extends ConsumerWidget {
  final PaceSummary? summary;
  final EffectivePace? eff;
  const _CorrectionCard({required this.summary, required this.eff});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final correction = ref.watch(paceCorrectionProvider);
    final pct = (correction * 100).round();
    final median = summary?.median;
    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Expanded(
                  child: Text('Diqqat tuzatmasi', style: AppText.headlineSm)),
              Pill(
                text: '$pct%',
                background: AppColors.secondaryContainer,
                foreground: AppColors.onSecondaryContainer,
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
                style: AppText.labelLg,
              ),
            ],
          ),
          const SizedBox(height: 4),
          Text(
            'O\'lchov paytida diqqat bilan o\'qilgani uchun natija odatdagi '
            'maromdan odatda 10–15% yuqori chiqadi. Hisobda shu zaxira '
            'qo\'llanadi.',
            style: AppText.bodySm,
          ),
          Slider(
            value: correction,
            min: PaceCalculator.minCorrection,
            max: PaceCalculator.maxCorrection,
            divisions: ((PaceCalculator.maxCorrection -
                        PaceCalculator.minCorrection) *
                    100)
                .round(),
            activeColor: AppColors.secondary,
            inactiveColor: AppColors.surfaceContainerHighest,
            label: '$pct%',
            onChanged: (v) => ref.read(paceCorrectionProvider.notifier).set(v),
          ),
          if (median != null)
            Text(
              'O\'lchangan ${Fmt.pace(median)} → hisobda '
              '${Fmt.pace(median * correction)} / daq',
              style: AppText.labelMd.copyWith(color: AppColors.primary),
            ),
          if (correction != PaceCalculator.defaultCorrection)
            Align(
              alignment: Alignment.centerLeft,
              child: QuietButton(
                label:
                    'Standartga qaytarish (${(PaceCalculator.defaultCorrection * 100).round()}%)',
                onPressed: () => ref
                    .read(paceCorrectionProvider.notifier)
                    .set(PaceCalculator.defaultCorrection),
              ),
            ),
          if (eff?.source == PaceSource.verified)
            Padding(
              padding: const EdgeInsets.only(top: 4),
              child: Text(
                'Hozir hisob haqiqiy seanslarga tayanmoqda, shuning uchun '
                'tuzatma ta\'sir qilmaydi.',
                style: AppText.labelSm.copyWith(fontWeight: FontWeight.w500),
              ),
            ),
        ],
      ),
    );
  }
}

class _VerifiedCard extends StatelessWidget {
  final EffectivePace? eff;
  const _VerifiedCard({required this.eff});

  @override
  Widget build(BuildContext context) {
    final n = eff?.verifiedCount ?? 0;
    final left = PaceCalculator.minimumForStable - n;
    return AppCard(
      color: AppColors.surfaceContainer,
      padding: const EdgeInsets.all(AppSpace.md),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const IconBadge(
            icon: Icons.verified_outlined,
            background: AppColors.primaryFixed,
            foreground: AppColors.onPrimaryFixed,
          ),
          const SizedBox(width: AppSpace.md),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text('Haqiqiy seanslar', style: AppText.headlineSm),
                const SizedBox(height: 2),
                Text(
                  n == 0
                      ? 'Eng aniq usul: odatdagi vaqtli seansdan keyin '
                          'tasbehdagi aniq sonni kiriting. U sizning haqiqiy, '
                          'sokin maromingizni o\'lchaydi.'
                      : 'Tekshirilgan seanslar: $n ta, mediana '
                          '${Fmt.pace(eff!.verifiedMedian!)} / daq.'
                          '${left > 0 ? ' Yana $left ta seansdan keyin hisob faqat ularga tayanadi.' : ''}',
                  style: AppText.bodySm,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _MeasurementTile extends StatelessWidget {
  final CalibrationMeasurement m;
  final VoidCallback onDelete;
  const _MeasurementTile({required this.m, required this.onDelete});

  @override
  Widget build(BuildContext context) {
    final date = DateKey.fromDateTime(m.measuredAt);
    final secs = m.durationSeconds;
    final duration = secs % 60 == 0 ? '${secs ~/ 60} daqiqa' : Fmt.duration(secs);
    return Container(
      padding: const EdgeInsets.fromLTRB(AppSpace.md, 12, 4, 12),
      decoration: BoxDecoration(
        color: AppColors.surfaceContainer,
        borderRadius: BorderRadius.circular(AppRadius.lg),
      ),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('${Fmt.date(date)}, ${Fmt.time(m.measuredAt)}',
                    style: AppText.labelMd),
                const SizedBox(height: 2),
                Text('${Fmt.pace(m.pace)} / daq',
                    style: AppText.headlineSm
                        .copyWith(fontFeatures: AppText.tabular)),
                Text('${m.count} ta · $duration', style: AppText.bodySm),
              ],
            ),
          ),
          IconButton(
            tooltip: 'O\'chirish',
            icon: const Icon(Icons.delete_outline,
                size: 20, color: AppColors.onSurfaceVariant),
            onPressed: onDelete,
          ),
        ],
      ),
    );
  }
}
