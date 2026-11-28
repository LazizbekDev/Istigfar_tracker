import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/theme/app_theme.dart';
import '../../core/utils/date_key.dart';
import '../../core/utils/formatters.dart';
import '../../domain/logic/activity_calculator.dart';
import '../providers/core_providers.dart';
import '../providers/data_providers.dart';
import '../widgets/common.dart';
import '../widgets/session_widgets.dart';
import 'history_screen.dart';
import 'manual_entry_screen.dart';
import 'session_detail_screen.dart';

class CalendarScreen extends ConsumerStatefulWidget {
  const CalendarScreen({super.key});

  @override
  ConsumerState<CalendarScreen> createState() => _CalendarScreenState();
}

class _CalendarScreenState extends ConsumerState<CalendarScreen> {
  late int _year;
  late int _month;
  DateKey? _selected;

  @override
  void initState() {
    super.initState();
    final today = ref.read(todayProvider);
    _year = today.year;
    _month = today.month;
  }

  void _shiftMonth(int delta) {
    final d = DateTime(_year, _month + delta);
    setState(() {
      _year = d.year;
      _month = d.month;
    });
  }

  @override
  Widget build(BuildContext context) {
    final today = ref.watch(todayProvider);
    final byDay = ref.watch(dayActivityProvider);
    final stats = ref.watch(overallStatsProvider).streaks;
    final selected = _selected ?? today;
    final selectedActivity = byDay[selected] ?? DayActivity(selected, const []);
    final isCurrentMonth = _year == today.year && _month == today.month;

    return SafeArea(
      bottom: false,
      child: Column(
        children: [
          ScreenHeader(
            title: 'Taqvim',
            actions: [
              IconButton(
                tooltip: 'Seans tarixi',
                icon: const Icon(Icons.history,
                    size: 22, color: AppColors.onSurfaceVariant),
                onPressed: () => Navigator.of(context).push(
                    MaterialPageRoute(builder: (_) => const HistoryScreen())),
              ),
            ],
          ),
          Expanded(
            child: ListView(
              padding: const EdgeInsets.fromLTRB(
                  AppSpace.margin, AppSpace.xs, AppSpace.margin, AppSpace.lg),
              children: [
                Row(
                  children: [
                    Expanded(
                      child: StatTile(
                          label: 'Joriy ketma-ketlik',
                          value: '${stats.current} kun'),
                    ),
                    const SizedBox(width: AppSpace.sm),
                    Expanded(
                      child: StatTile(
                          label: 'Eng uzun', value: '${stats.longest} kun'),
                    ),
                    const SizedBox(width: AppSpace.sm),
                    Expanded(
                      child: StatTile(
                          label: 'Faol kunlar', value: '${stats.activeDays}'),
                    ),
                  ],
                ),
                const SizedBox(height: AppSpace.sm),
                Text(
                  'Ketma-ketlik faqat ma\'lumot uchun. Har bir kun — yangi imkoniyat.',
                  style: AppText.labelSm.copyWith(fontWeight: FontWeight.w500),
                ),
                const SizedBox(height: AppSpace.md),
                AppCard(
                  padding: const EdgeInsets.all(AppSpace.md),
                  child: Column(
                    children: [
                      Row(
                        children: [
                          IconButton(
                            tooltip: 'Oldingi oy',
                            icon: const Icon(Icons.chevron_left),
                            onPressed: () => _shiftMonth(-1),
                          ),
                          Expanded(
                            child: Text(
                              Fmt.monthYear(_year, _month),
                              textAlign: TextAlign.center,
                              style: AppText.headlineSm,
                            ),
                          ),
                          IconButton(
                            tooltip: 'Keyingi oy',
                            icon: const Icon(Icons.chevron_right),
                            onPressed:
                                isCurrentMonth ? null : () => _shiftMonth(1),
                          ),
                        ],
                      ),
                      const SizedBox(height: AppSpace.sm),
                      _MonthGrid(
                        year: _year,
                        month: _month,
                        today: today,
                        selected: selected,
                        byDay: byDay,
                        onSelect: (d) => setState(() => _selected = d),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: AppSpace.md),
                _DayDetails(activity: selectedActivity, today: today),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _MonthGrid extends StatelessWidget {
  final int year;
  final int month;
  final DateKey today;
  final DateKey selected;
  final Map<DateKey, DayActivity> byDay;
  final ValueChanged<DateKey> onSelect;

  const _MonthGrid({
    required this.year,
    required this.month,
    required this.today,
    required this.selected,
    required this.byDay,
    required this.onSelect,
  });

  @override
  Widget build(BuildContext context) {
    final first = DateKey(year, month, 1);
    final leading = first.weekday - 1; // Monday-first
    final days = DateKey.daysInMonth(year, month);
    final cells = leading + days;
    final rows = (cells / 7).ceil();

    return Column(
      children: [
        Row(
          children: [
            for (final w in Fmt.weekdaysShort)
              Expanded(
                child: Center(child: Text(w, style: AppText.labelSm)),
              ),
          ],
        ),
        const SizedBox(height: AppSpace.sm),
        for (var r = 0; r < rows; r++)
          Row(
            children: [
              for (var c = 0; c < 7; c++)
                Expanded(child: _cell(r * 7 + c - leading + 1, days)),
            ],
          ),
      ],
    );
  }

  Widget _cell(int day, int daysInMonth) {
    if (day < 1 || day > daysInMonth) return const SizedBox(height: 44);
    final key = DateKey(year, month, day);
    final future = key.isAfter(today);
    final active = !future && (byDay[key]?.isActive ?? false);
    final isSelected = key == selected;
    final isToday = key == today;

    final Color bg = isSelected
        ? AppColors.primaryContainer
        : active
            ? AppColors.secondaryContainer
            : Colors.transparent;
    final Color fg = isSelected
        ? AppColors.surface
        : future
            ? AppColors.outlineVariant
            : active
                ? AppColors.onSecondaryContainer
                : AppColors.onSurface;

    return SizedBox(
      height: 44,
      child: Center(
        child: InkWell(
          customBorder: const CircleBorder(),
          onTap: future ? null : () => onSelect(key),
          child: Container(
            width: 38,
            height: 38,
            decoration: BoxDecoration(
              color: bg,
              shape: BoxShape.circle,
              border: isToday && !isSelected
                  ? Border.all(color: AppColors.secondary, width: 1.2)
                  : null,
            ),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Text('$day',
                    style: AppText.labelLg.copyWith(
                        color: fg, fontFeatures: AppText.tabular)),
                if (active)
                  Container(
                    width: 4,
                    height: 4,
                    margin: const EdgeInsets.only(top: 1),
                    decoration: BoxDecoration(
                      color: isSelected ? AppColors.surface : AppColors.secondary,
                      shape: BoxShape.circle,
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _DayDetails extends StatelessWidget {
  final DayActivity activity;
  final DateKey today;

  const _DayDetails({required this.activity, required this.today});

  @override
  Widget build(BuildContext context) {
    final t = activity.totals;
    final date = activity.date;
    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(date == today ? 'BUGUN' : 'TANLANGAN KUN', style: AppText.eyebrow),
          const SizedBox(height: 2),
          Text(Fmt.dateWithWeekday(date), style: AppText.headlineSm),
          const SizedBox(height: AppSpace.sm),
          if (!activity.isActive) ...[
            Text('Bu kunda faoliyat qayd etilmagan.', style: AppText.bodySm),
            const SizedBox(height: AppSpace.xs),
            QuietButton(
              label: '+ Shu kunga seans qo\'shish',
              icon: Icons.edit_note,
              onPressed: () => Navigator.of(context).push(MaterialPageRoute(
                  builder: (_) => ManualEntryScreen(initialDate: date))),
            ),
          ] else ...[
            Text(
              '${totalText(t.combined, estimated: t.includesEstimates)} istig\'for · '
              '${Fmt.minutesLong(t.totalSeconds)} · ${t.sessionCount} seans',
              style: AppText.bodyMd.copyWith(color: AppColors.primary),
            ),
            const SizedBox(height: AppSpace.md),
            for (final s in activity.sessions) ...[
              SessionTile(
                session: s,
                onTap: () => Navigator.of(context).push(MaterialPageRoute(
                    builder: (_) => SessionDetailScreen(sessionId: s.id))),
              ),
              const SizedBox(height: AppSpace.sm),
            ],
            QuietButton(
              label: '+ Shu kunga seans qo\'shish',
              icon: Icons.edit_note,
              onPressed: () => Navigator.of(context).push(MaterialPageRoute(
                  builder: (_) => ManualEntryScreen(initialDate: date))),
            ),
          ],
        ],
      ),
    );
  }
}
