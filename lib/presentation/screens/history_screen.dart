import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/theme/app_theme.dart';
import '../../core/utils/date_key.dart';
import '../../core/utils/formatters.dart';
import '../../domain/entities/session.dart';
import '../providers/core_providers.dart';
import '../providers/data_providers.dart';
import '../widgets/common.dart';
import '../widgets/session_widgets.dart';
import 'session_detail_screen.dart';

enum _SourceFilter { all, timed, manual }

/// "Seans tarixi" — all sessions, filterable by date range and source.
class HistoryScreen extends ConsumerStatefulWidget {
  const HistoryScreen({super.key});

  @override
  ConsumerState<HistoryScreen> createState() => _HistoryScreenState();
}

class _HistoryScreenState extends ConsumerState<HistoryScreen> {
  DateKey? _from;
  DateKey? _to;
  _SourceFilter _source = _SourceFilter.all;

  Future<void> _pickRange() async {
    final today = ref.read(todayProvider);
    final range = await showDateRangePicker(
      context: context,
      firstDate: DateTime(2000),
      lastDate: today.startOfDay,
      initialDateRange: _from == null
          ? null
          : DateTimeRange(start: _from!.startOfDay, end: _to!.startOfDay),
      helpText: 'Sana oralig\'ini tanlang',
      cancelText: 'Bekor qilish',
      confirmText: 'Tanlash',
      saveText: 'Tanlash',
    );
    if (range != null) {
      setState(() {
        _from = DateKey.fromDateTime(range.start);
        _to = DateKey.fromDateTime(range.end);
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final all = ref.watch(sessionsProvider).value ?? const <Session>[];
    final filtered = all.where((s) {
      if (_from != null && s.date.isBefore(_from!)) return false;
      if (_to != null && s.date.isAfter(_to!)) return false;
      return switch (_source) {
        _SourceFilter.all => true,
        _SourceFilter.timed => s.source == SessionSource.timed,
        _SourceFilter.manual => s.source == SessionSource.manual,
      };
    }).toList();

    // Group by day, newest first (repository returns sorted rows).
    final groups = <DateKey, List<Session>>{};
    for (final s in filtered) {
      groups.putIfAbsent(s.date, () => []).add(s);
    }

    return Scaffold(
      body: SafeArea(
        child: Column(
          children: [
            const ScreenHeader(title: 'Seans tarixi', showBack: true),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: AppSpace.margin),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  ChoiceChips<_SourceFilter>(
                    options: const [
                      (_SourceFilter.all, 'Barchasi'),
                      (_SourceFilter.timed, 'Vaqtli'),
                      (_SourceFilter.manual, 'Qo\'lda kiritilgan'),
                    ],
                    selected: _source,
                    onChanged: (v) => setState(() => _source = v),
                  ),
                  const SizedBox(height: AppSpace.sm),
                  Row(
                    children: [
                      Expanded(
                        child: QuietButton(
                          label: _from == null
                              ? 'Sana bo\'yicha filtrlash'
                              : '${Fmt.date(_from!)} – ${Fmt.date(_to!)}',
                          icon: Icons.date_range,
                          onPressed: _pickRange,
                        ),
                      ),
                      if (_from != null)
                        IconButton(
                          tooltip: 'Filtrni tozalash',
                          icon: const Icon(Icons.close, size: 20),
                          onPressed: () => setState(() {
                            _from = null;
                            _to = null;
                          }),
                        ),
                    ],
                  ),
                ],
              ),
            ),
            Expanded(
              child: groups.isEmpty
                  ? Center(
                      child: Padding(
                        padding: const EdgeInsets.all(AppSpace.xl),
                        child: Text(
                          all.isEmpty
                              ? 'Hali seanslar yo\'q.'
                              : 'Tanlangan filtr bo\'yicha seans topilmadi.',
                          textAlign: TextAlign.center,
                          style: AppText.bodyMd
                              .copyWith(color: AppColors.onSurfaceVariant),
                        ),
                      ),
                    )
                  : ListView(
                      padding: const EdgeInsets.fromLTRB(
                          AppSpace.margin, AppSpace.sm, AppSpace.margin, 40),
                      children: [
                        for (final entry in groups.entries) ...[
                          Padding(
                            padding: const EdgeInsets.only(
                                top: AppSpace.md, bottom: AppSpace.sm),
                            child: Text(
                              Fmt.dateWithWeekday(entry.key).toUpperCase(),
                              style: AppText.eyebrow,
                            ),
                          ),
                          for (final s in entry.value) ...[
                            SessionTile(
                              session: s,
                              onTap: () => Navigator.of(context).push(
                                MaterialPageRoute(
                                  builder: (_) =>
                                      SessionDetailScreen(sessionId: s.id),
                                ),
                              ),
                            ),
                            const SizedBox(height: AppSpace.sm),
                          ],
                        ],
                      ],
                    ),
            ),
          ],
        ),
      ),
    );
  }
}
