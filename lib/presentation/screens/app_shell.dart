import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/theme/app_theme.dart';
import '../providers/core_providers.dart';
import '../providers/data_providers.dart';
import 'active_session_screen.dart';
import 'calendar_screen.dart';
import 'calibration_screen.dart';
import 'home_screen.dart';
import 'statistics_screen.dart';

enum AppTab { home, calendar, calibration, statistics }

final homeTabProvider = NotifierProvider<HomeTabNotifier, AppTab>(HomeTabNotifier.new);

class HomeTabNotifier extends Notifier<AppTab> {
  @override
  AppTab build() => AppTab.home;
  void select(AppTab tab) => state = tab;
}

class AppShell extends ConsumerStatefulWidget {
  const AppShell({super.key});

  @override
  ConsumerState<AppShell> createState() => _AppShellState();
}

class _AppShellState extends ConsumerState<AppShell>
    with WidgetsBindingObserver {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    WidgetsBinding.instance.addPostFrameCallback((_) => _restoreActiveSession());
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      ref.read(todayProvider.notifier).refresh();
    }
  }

  /// Re-opens an unfinished session after the app was closed or killed.
  Future<void> _restoreActiveSession() async {
    final active = await ref.read(activeSessionProvider.future);
    if (active != null && mounted) {
      Navigator.of(context).push(ActiveSessionScreen.route());
    }
  }

  @override
  Widget build(BuildContext context) {
    final tab = ref.watch(homeTabProvider);
    return Scaffold(
      body: IndexedStack(
        index: tab.index,
        children: const [
          HomeScreen(),
          CalendarScreen(),
          CalibrationScreen(),
          StatisticsScreen(),
        ],
      ),
      bottomNavigationBar: _BottomNav(
        current: tab,
        onSelect: (t) => ref.read(homeTabProvider.notifier).select(t),
      ),
    );
  }
}

class _BottomNav extends StatelessWidget {
  final AppTab current;
  final ValueChanged<AppTab> onSelect;
  const _BottomNav({required this.current, required this.onSelect});

  static const _items = [
    (AppTab.home, Icons.park_outlined, 'Bosh sahifa'),
    (AppTab.calendar, Icons.calendar_today_outlined, 'Taqvim'),
    (AppTab.calibration, Icons.tune, 'Kalibrlash'),
    (AppTab.statistics, Icons.insights, 'Statistika'),
  ];

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: const BoxDecoration(
        color: AppColors.surface,
        boxShadow: [
          BoxShadow(
              color: Color(0x0A1B382B), blurRadius: 12, offset: Offset(0, -1)),
        ],
      ),
      child: SafeArea(
        top: false,
        child: SizedBox(
          height: 64,
          child: Row(
            children: [
              for (final (tab, icon, label) in _items)
                Expanded(
                  child: InkWell(
                    onTap: () => onSelect(tab),
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(icon,
                            size: 22,
                            color: tab == current
                                ? AppColors.primaryContainer
                                : AppColors.onSurfaceVariant),
                        const SizedBox(height: AppSpace.xs),
                        Text(
                          label,
                          style: AppText.labelSm.copyWith(
                            color: tab == current
                                ? AppColors.primaryContainer
                                : AppColors.onSurfaceVariant,
                            fontWeight: tab == current
                                ? FontWeight.w600
                                : FontWeight.w500,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}
