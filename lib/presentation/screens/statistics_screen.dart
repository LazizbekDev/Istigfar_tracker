import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/theme/app_theme.dart';
import '../../core/utils/date_key.dart';
import '../../core/utils/formatters.dart';
import '../../domain/logic/activity_calculator.dart';
import '../../domain/logic/progress_calculator.dart';
import '../providers/core_providers.dart';
import '../providers/data_providers.dart';
import '../widgets/common.dart';
import '../widgets/session_widgets.dart';

enum _Period { week, month }

enum _Metric { count, minutes }

class StatisticsScreen extends ConsumerStatefulWidget {
  const StatisticsScreen({super.key});

  @override
  ConsumerState<StatisticsScreen> createState() => _StatisticsScreenState();
}

class _StatisticsScreenState extends ConsumerState<StatisticsScreen> {
  _Period _period = _Period.week;
  _Metric _metric = _Metric.count;
  int _offset = 0; // 0 = current week/month, -1 = previous, ...

  (DateKey, DateKey, String) _range(DateKey today) {
    if (_period == _Period.week) {
      final start = today.startOfWeek.addDays(7 * _offset);
      final end = start.addDays(6);
      final label = start.month == end.month
          ? '${start.day}–${Fmt.dateShort(end)}'
          : '${Fmt.dateShort(start)} – ${Fmt.dateShort(end)}';
      return (start, end, label);
    }
    final first = DateKey(today.year, today.month + _offset, 1);
    final end =
        DateKey(first.year, first.month, DateKey.daysInMonth(first.year, first.month));
    return (first, end, Fmt.monthYear(first.year, first.month));
  }

  @override
  Widget build(BuildContext context) {
    final today = ref.watch(todayProvider);
    final stats = ref.watch(overallStatsProvider);
    final progress = ref.watch(progressProvider);
    final byDay = ref.watch(dayActivityProvider);
    final totals = stats.totals;

    final (start, end, label) = _range(today);
    final days = ActivityCalculator.range(byDay, start, end);
    final periodTotals = CountTotals.from(days.expand((d) => d.sessions));
    final periodActive =
        days.where((d) => d.isActive && !d.date.isAfter(today)).length;

    return SafeArea(
      bottom: false,
      child: Column(
        children: [
          const ScreenHeader(title: 'Statistika'),
          Expanded(
            child: ListView(
              padding: const EdgeInsets.fromLTRB(
                  AppSpace.margin, AppSpace.xs, AppSpace.margin, AppSpace.lg),
              children: [
                _ProgressCard(progress: progress),
                const SizedBox(height: AppSpace.md),
                AppCard(
                  padding: const EdgeInsets.all(AppSpace.md),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      ChoiceChips<_Period>(
                        options: const [
                          (_Period.week, 'Haftalik'),
                          (_Period.month, 'Oylik'),
                        ],
                        selected: _period,
                        onChanged: (v) => setState(() {
                          _period = v;
                          _offset = 0;
                        }),
                      ),
                      const SizedBox(height: AppSpace.sm),
                      Row(
                        children: [
                          IconButton(
                            tooltip: 'Oldingi',
                            icon: const Icon(Icons.chevron_left),
                            onPressed: () => setState(() => _offset--),
                          ),
                          Expanded(
                            child: Text(label,
                                textAlign: TextAlign.center,
                                style: AppText.headlineSm),
                          ),
                          IconButton(
                            tooltip: 'Keyingi',
                            icon: const Icon(Icons.chevron_right),
                            onPressed: _offset >= 0
                                ? null
                                : () => setState(() => _offset++),
                          ),
                        ],
                      ),
                      const SizedBox(height: AppSpace.sm),
                      _BarChart(
                        days: days,
                        metric: _metric,
                        today: today,
                        weekly: _period == _Period.week,
                      ),
                      const SizedBox(height: AppSpace.sm),
                      Align(
                        alignment: Alignment.centerRight,
                        child: ChoiceChips<_Metric>(
                          options: const [
                            (_Metric.count, 'Son'),
                            (_Metric.minutes, 'Daqiqa'),
                          ],
                          selected: _metric,
                          onChanged: (v) => setState(() => _metric = v),
                        ),
                      ),
                      const SizedBox(height: AppSpace.md),
                      StatGrid(tiles: [
                        StatTile(
                          label: 'Davr natijasi',
                          value: totalText(periodTotals.combined,
                              estimated: periodTotals.includesEstimates),
                        ),
                        StatTile(
                          label: 'Davr vaqti',
                          value: Fmt.minutesLong(periodTotals.totalSeconds),
                        ),
                        StatTile(
                            label: 'Faol kunlar', value: '$periodActive'),
                        StatTile(
                            label: 'Seanslar',
                            value: '${periodTotals.sessionCount}'),
                      ]),
                    ],
                  ),
                ),
                const SizedBox(height: AppSpace.lg),
                Text('UMUMIY', style: AppText.eyebrow),
                const SizedBox(height: AppSpace.sm),
                StatGrid(tiles: [
                  StatTile(
                      label: 'Aniq son jami', value: Fmt.number(totals.exact)),
                  StatTile(
                      label: 'Taxminiy son jami',
                      value: '~${Fmt.number(totals.estimated)}'),
                  StatTile(
                    label: 'Umumiy son',
                    value: totalText(totals.combined,
                        estimated: totals.includesEstimates),
                    caption: totals.includesEstimates
                        ? 'Taxminiy sonlar ham kiritilgan'
                        : null,
                  ),
                  StatTile(
                      label: 'Umumiy vaqt',
                      value: Fmt.minutesLong(totals.totalSeconds)),
                  StatTile(
                    label: 'Kunlik o\'rtacha',
                    value: totalText(stats.dailyAverageCount.round(),
                        estimated: totals.includesEstimates),
                    caption:
                        '${Fmt.decimal(stats.dailyAverageMinutes)} daqiqa / faol kun',
                  ),
                  StatTile(
                      label: 'Faol kunlar',
                      value: '${stats.streaks.activeDays}'),
                  StatTile(
                      label: 'Joriy ketma-ketlik',
                      value: '${stats.streaks.current} kun'),
                  StatTile(
                      label: 'Eng uzun ketma-ketlik',
                      value: '${stats.streaks.longest} kun'),
                  StatTile(
                      label: 'Seanslar soni',
                      value: '${totals.sessionCount}'),
                ]),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _ProgressCard extends StatelessWidget {
  final TargetProgress progress;
  const _ProgressCard({required this.progress});

  @override
  Widget build(BuildContext context) {
    final p = progress;
    final approx = p.includesEstimates ? '~' : '';
    final minutes = p.remainingMinutes;
    return AppCard(
      child: Row(
        children: [
          SizedBox(
            width: 96,
            height: 96,
            child: ProgressRing(
              fraction: p.fraction,
              strokeWidth: 5,
              child: Text(Fmt.percent(p.fraction),
                  style: AppText.labelLg.copyWith(color: AppColors.primary)),
            ),
          ),
          const SizedBox(width: AppSpace.md),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text('MAQSAD SARI', style: AppText.eyebrow),
                const SizedBox(height: 2),
                Text('$approx${Fmt.number(p.completed)} / ${Fmt.number(p.target)}',
                    style: AppText.headlineSm
                        .copyWith(fontFeatures: AppText.tabular)),
                const SizedBox(height: 2),
                Text(
                  p.isReached
                      ? 'Maqsadga yetildi. Alhamdulillah.'
                      : 'Qolgan: $approx${Fmt.number(p.remaining)}',
                  style: AppText.bodySm,
                ),
                if (!p.isReached)
                  Text(
                    minutes == null
                        ? 'Qolgan vaqt: kalibrlashdan so\'ng'
                        : 'Qolgan vaqt: ~${Fmt.hours(minutes)}',
                    style: AppText.bodySm,
                  ),
                if (p.includesEstimates)
                  Padding(
                    padding: const EdgeInsets.only(top: 4),
                    child: Text('~ taxminiy sonlar asosida',
                        style: AppText.labelSm
                            .copyWith(fontWeight: FontWeight.w500)),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _BarChart extends StatelessWidget {
  final List<DayActivity> days;
  final _Metric metric;
  final DateKey today;
  final bool weekly;

  const _BarChart({
    required this.days,
    required this.metric,
    required this.today,
    required this.weekly,
  });

  double _value(DayActivity d) => metric == _Metric.count
      ? d.totals.combined.toDouble()
      : d.totals.totalSeconds / 60;

  @override
  Widget build(BuildContext context) {
    final values = days.map(_value).toList();
    final maxV = values.fold<double>(0, math.max);
    final empty = maxV <= 0;

    return Column(
      children: [
        SizedBox(
          height: 140,
          child: empty
              ? Center(
                  child: Text('Bu davrda faoliyat yo\'q',
                      style: AppText.bodySm),
                )
              : Row(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    for (var i = 0; i < days.length; i++)
                      Expanded(
                        child: Tooltip(
                          message:
                              '${Fmt.dateShort(days[i].date)}: ${metric == _Metric.count ? totalText(days[i].totals.combined, estimated: days[i].totals.includesEstimates) : '${values[i].round()} daq'}',
                          child: Padding(
                            padding: EdgeInsets.symmetric(
                                horizontal: weekly ? 6 : 1.5),
                            child: Column(
                              mainAxisAlignment: MainAxisAlignment.end,
                              children: [
                                if (weekly && values[i] > 0)
                                  FittedBox(
                                    child: Text(
                                      metric == _Metric.count
                                          ? Fmt.number(values[i].round())
                                          : '${values[i].round()}',
                                      style: AppText.labelSm,
                                    ),
                                  ),
                                const SizedBox(height: 2),
                                AnimatedContainer(
                                  duration: const Duration(milliseconds: 400),
                                  height: values[i] <= 0
                                      ? 3
                                      : math.max(4, 110 * values[i] / maxV),
                                  decoration: BoxDecoration(
                                    color: values[i] <= 0
                                        ? AppColors.surfaceContainerHighest
                                        : days[i].date == today
                                            ? AppColors.primaryContainer
                                            : AppColors.secondary,
                                    borderRadius: BorderRadius.circular(999),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                  ],
                ),
        ),
        const SizedBox(height: 6),
        Row(
          children: [
            for (var i = 0; i < days.length; i++)
              Expanded(
                child: Center(
                  child: Text(
                    weekly
                        ? Fmt.weekdaysShort[days[i].date.weekday - 1]
                        : (days[i].date.day == 1 ||
                                days[i].date.day % 5 == 0)
                            ? '${days[i].date.day}'
                            : '',
                    style: AppText.labelSm.copyWith(fontSize: weekly ? 11 : 9),
                    maxLines: 1,
                    overflow: TextOverflow.visible,
                    softWrap: false,
                  ),
                ),
              ),
          ],
        ),
      ],
    );
  }
}
