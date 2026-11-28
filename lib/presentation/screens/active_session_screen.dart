import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:wakelock_plus/wakelock_plus.dart';

import '../../core/theme/app_theme.dart';
import '../../core/utils/formatters.dart';
import '../../domain/logic/count_estimator.dart';
import '../providers/core_providers.dart';
import '../providers/data_providers.dart';
import '../providers/settings_providers.dart';
import '../widgets/common.dart';
import 'session_detail_screen.dart';

class ActiveSessionScreen extends ConsumerStatefulWidget {
  const ActiveSessionScreen({super.key});

  static const routeName = '/active-session';

  static Route<void> route() => MaterialPageRoute(
        settings: const RouteSettings(name: routeName),
        builder: (_) => const ActiveSessionScreen(),
      );

  @override
  ConsumerState<ActiveSessionScreen> createState() =>
      _ActiveSessionScreenState();
}

class _ActiveSessionScreenState extends ConsumerState<ActiveSessionScreen>
    with SingleTickerProviderStateMixin {
  late final AnimationController _breath = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 3800),
  );
  bool _stopping = false;

  @override
  void initState() {
    super.initState();
    WakelockPlus.enable().catchError((_) {});
  }

  @override
  void dispose() {
    WakelockPlus.disable().catchError((_) {});
    _breath.dispose();
    super.dispose();
  }

  Future<void> _stop() async {
    if (_stopping) return;
    setState(() => _stopping = true);
    HapticFeedback.mediumImpact();
    try {
      final saved = await ref.read(activeSessionProvider.notifier).stop();
      if (!mounted) return;
      if (saved == null) {
        showMessage(context, 'Seans juda qisqa bo\'ldi, saqlanmadi.');
        Navigator.of(context).pop();
      } else {
        Navigator.of(context).pushReplacement(MaterialPageRoute(
          builder: (_) =>
              SessionDetailScreen(sessionId: saved.id, justCompleted: true),
        ));
      }
    } catch (e) {
      if (mounted) {
        setState(() => _stopping = false);
        showMessage(context, 'Saqlashda xatolik yuz berdi. Qayta urinib ko\'ring.');
      }
    }
  }

  Future<void> _togglePause() async {
    final active = ref.read(activeSessionProvider).value;
    if (active == null || _stopping) return;
    HapticFeedback.selectionClick();
    final notifier = ref.read(activeSessionProvider.notifier);
    active.isPaused ? await notifier.resume() : await notifier.pause();
  }

  @override
  Widget build(BuildContext context) {
    final active = ref.watch(activeSessionProvider).value;
    // Rebuild every second; values come from timestamps, not the ticker.
    ref.watch(tickerProvider);
    final now = ref.read(clockProvider)();
    final pace = ref.watch(effectivePaceProvider);
    final aura = ref.watch(breathAuraProvider);

    if (active == null) {
      // Finished elsewhere – nothing to show.
      if (!_stopping) {
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (mounted && Navigator.of(context).canPop()) {
            Navigator.of(context).pop();
          }
        });
      }
      return const Scaffold(body: SizedBox.shrink());
    }

    final paused = active.isPaused;
    final seconds = active.activeSecondsAt(now);
    final estimate =
        estimateCount(activeSeconds: seconds, pace: pace?.pace);

    final animate = aura && !paused;
    if (animate && !_breath.isAnimating) {
      _breath.repeat(reverse: true);
    } else if (!animate && _breath.isAnimating) {
      _breath.stop();
    }

    return Scaffold(
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: AppSpace.margin),
          child: Column(
            children: [
              const SizedBox(height: AppSpace.xs),
              // Header
              SizedBox(
                height: 64,
                child: Row(
                  children: [
                    Material(
                      color: AppColors.surfaceContainer,
                      shape: const CircleBorder(),
                      child: IconButton(
                        tooltip: 'Bosh sahifaga (seans davom etadi)',
                        icon: const Icon(Icons.arrow_back_ios_new,
                            size: 18, color: AppColors.onSurfaceVariant),
                        onPressed: () => Navigator.of(context).pop(),
                      ),
                    ),
                    const Spacer(),
                    Pill(
                      text: paused ? 'PAUZADA' : 'ZIKRDA',
                      dot: !paused,
                      icon: paused ? Icons.pause : null,
                      padding: const EdgeInsets.symmetric(
                          horizontal: 16, vertical: 6),
                      style: AppText.labelMd.copyWith(letterSpacing: 1.2),
                    ),
                    const Spacer(),
                    IconButton(
                      tooltip: aura
                          ? 'Nafas halqasini o\'chirish'
                          : 'Nafas halqasini yoqish',
                      icon: Icon(aura ? Icons.air : Icons.motion_photos_off_outlined,
                          size: 22, color: AppColors.secondary),
                      onPressed: () =>
                          ref.read(breathAuraProvider.notifier).toggle(),
                    ),
                  ],
                ),
              ),
              Expanded(
                child: SingleChildScrollView(
                  child: Column(
                    children: [
                      const SizedBox(height: AppSpace.lg),
                      _TimerPebble(
                        breath: _breath,
                        seconds: seconds,
                        paused: paused,
                        onTap: _togglePause,
                      ),
                      const SizedBox(height: AppSpace.xl),
                      Pill(
                        text: 'TAXMINIY SON',
                        dot: true,
                        padding: const EdgeInsets.symmetric(
                            horizontal: 16, vertical: 4),
                        style: AppText.labelSm.copyWith(letterSpacing: 1),
                      ),
                      const SizedBox(height: AppSpace.sm),
                      if (estimate != null) ...[
                        Text.rich(
                          TextSpan(children: [
                            TextSpan(
                              text: '~${Fmt.number(estimate)} ',
                              style: AppText.headlineSm
                                  .copyWith(fontFeatures: AppText.tabular),
                            ),
                            TextSpan(
                              text: 'istig\'for',
                              style: AppText.bodyMd
                                  .copyWith(color: AppColors.onSurfaceVariant),
                            ),
                          ]),
                        ),
                        const SizedBox(height: 4),
                        Text.rich(
                          textAlign: TextAlign.center,
                          TextSpan(
                            style: AppText.bodySm,
                            children: [
                              const TextSpan(text: 'Barqaror tezlik: '),
                              TextSpan(
                                text: '${Fmt.pace(pace!.pace)} / daq',
                                style: AppText.bodySm.copyWith(
                                    color: AppColors.secondary,
                                    fontWeight: FontWeight.w500),
                              ),
                              if (pace.isPreliminary)
                                const TextSpan(text: ' (dastlabki)'),
                            ],
                          ),
                        ),
                      ] else ...[
                        Text('Sur\'at hali o\'lchanmagan',
                            style: AppText.headlineSm),
                        const SizedBox(height: 4),
                        Text(
                          'Faqat vaqt saqlanadi. Yakunda aniq sonni '
                          'kiritishingiz mumkin.',
                          textAlign: TextAlign.center,
                          style: AppText.bodySm,
                        ),
                      ],
                      const SizedBox(height: AppSpace.lg),
                    ],
                  ),
                ),
              ),
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(Icons.lock_clock_outlined,
                      size: 16,
                      color: AppColors.onSurfaceVariant.withValues(alpha: 0.75)),
                  const SizedBox(width: 6),
                  Flexible(
                    child: Text(
                      'Ekran yoqiq turadi · Avtomatik saqlanadi',
                      style: AppText.labelSm.copyWith(
                          color: AppColors.onSurfaceVariant
                              .withValues(alpha: 0.75)),
                    ),
                  ),
                ],
              ),
              QuietButton(
                label: paused ? 'Davom ettirish' : 'Pauza',
                icon: paused ? Icons.play_arrow_rounded : Icons.pause_rounded,
                onPressed: _stopping ? null : _togglePause,
                style: AppText.labelLg,
              ),
              PrimaryButton(
                label: 'To\'xtatish va saqlash',
                icon: Icons.check_circle_outline,
                busy: _stopping,
                onPressed: _stop,
              ),
              const SizedBox(height: AppSpace.md),
              Text(
                '“O\'z tabiiy sur\'atingizda o\'qing. Ixlos tezlikdan muhimroq.”',
                textAlign: TextAlign.center,
                style: AppText.bodySm.copyWith(fontStyle: FontStyle.italic),
              ),
              const SizedBox(height: AppSpace.lg),
            ],
          ),
        ),
      ),
    );
  }
}

class _TimerPebble extends StatelessWidget {
  final Animation<double> breath;
  final int seconds;
  final bool paused;
  final VoidCallback onTap;

  const _TimerPebble({
    required this.breath,
    required this.seconds,
    required this.paused,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: 288,
      height: 288,
      child: Stack(
        alignment: Alignment.center,
        children: [
          AnimatedBuilder(
            animation: breath,
            builder: (_, _) {
              final t = Curves.easeInOut.transform(breath.value);
              return Stack(
                alignment: Alignment.center,
                children: [
                  Transform.scale(
                    scale: 0.95 + 0.1 * t,
                    child: Container(
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: AppColors.secondaryContainer
                            .withValues(alpha: 0.12 + 0.08 * t),
                      ),
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.all(16),
                    child: Transform.scale(
                      scale: 1 + 0.04 * t,
                      child: Container(
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: AppColors.surfaceContainerHigh
                              .withValues(alpha: 0.6),
                        ),
                      ),
                    ),
                  ),
                ],
              );
            },
          ),
          Material(
            color: AppColors.surfaceContainer,
            shape: const CircleBorder(),
            elevation: 0,
            clipBehavior: Clip.antiAlias,
            child: InkWell(
              onTap: onTap,
              splashColor: AppColors.mutedSage.withValues(alpha: 0.15),
              child: SizedBox(
                width: 240,
                height: 240,
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Text(
                      'O\'TGAN VAQT',
                      style: AppText.labelSm.copyWith(
                        letterSpacing: 1.6,
                        color: AppColors.onSurfaceVariant.withValues(alpha: 0.7),
                      ),
                    ),
                    const SizedBox(height: 4),
                    FittedBox(
                      child: Text(
                        Fmt.clock(seconds),
                        style: AppText.displayCounter.copyWith(
                          color: paused
                              ? AppColors.primary.withValues(alpha: 0.45)
                              : AppColors.primary,
                        ),
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      paused
                          ? 'Davom ettirish uchun bosing'
                          : 'Pauza uchun bosing',
                      style: AppText.labelMd.copyWith(
                          color: AppColors.secondary.withValues(alpha: 0.8)),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
