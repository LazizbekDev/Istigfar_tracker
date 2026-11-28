import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:wakelock_plus/wakelock_plus.dart';

import '../../core/theme/app_theme.dart';
import '../../core/utils/formatters.dart';
import '../../domain/entities/calibration_measurement.dart';
import '../../domain/logic/pace_calculator.dart';
import '../providers/core_providers.dart';
import '../providers/data_providers.dart';
import '../widgets/common.dart';

enum _Phase { ready, running, done }

/// Result returned to the calibration overview after saving.
class CalibrationResult {
  final CalibrationMeasurement measurement;
  const CalibrationResult(this.measurement);
}

/// Full-screen measurement: tap the tasbeh pad once per istig'for, or switch
/// to entering the total at the end.
class CalibrationSessionScreen extends ConsumerStatefulWidget {
  const CalibrationSessionScreen({super.key});

  @override
  ConsumerState<CalibrationSessionScreen> createState() =>
      _CalibrationSessionScreenState();
}

class _CalibrationSessionScreenState
    extends ConsumerState<CalibrationSessionScreen> {
  /// Shortest early-stopped measurement that still gives a usable pace.
  static const _minSeconds = 20;

  int _minutes = 1;
  bool _tapMode = true;
  bool _editingCount = false;
  _Phase _phase = _Phase.ready;
  DateTime? _startedAt;
  DateTime? _endAt;
  int? _measuredSeconds;
  int _count = 0;
  bool _saving = false;
  Timer? _timer;
  final _countController = TextEditingController();
  final _padKey = GlobalKey();

  /// Brings the tasbeh pad to the middle of the screen.
  void _revealPad() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final ctx = _padKey.currentContext;
      if (ctx != null && ctx.mounted) {
        Scrollable.ensureVisible(
          ctx,
          alignment: 0.5,
          duration: const Duration(milliseconds: 300),
        );
      }
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    _countController.dispose();
    WakelockPlus.disable().catchError((_) {});
    super.dispose();
  }

  DateTime _now() => ref.read(clockProvider)();
  int get _totalMs => _minutes * 60 * 1000;

  int get _elapsedMs {
    final start = _startedAt;
    if (start == null) return 0;
    if (_phase == _Phase.done) return (_measuredSeconds ?? 0) * 1000;
    return _now().difference(start).inMilliseconds.clamp(0, _totalMs);
  }

  int get _leftMs => _totalMs - _elapsedMs;

  double? get _livePace {
    final ms = _elapsedMs;
    if (ms < 5000 || _count == 0) return null;
    return _count / (ms / 60000);
  }

  void _start({required bool firstTap}) {
    final now = _now();
    setState(() {
      _phase = _Phase.running;
      _startedAt = now;
      _endAt = now.add(Duration(minutes: _minutes));
      _count = firstTap ? 1 : 0;
      _editingCount = false;
    });
    WakelockPlus.enable().catchError((_) {});
    HapticFeedback.lightImpact();
    _revealPad();
    _timer?.cancel();
    // The countdown is derived from the fixed end timestamp; the timer only
    // repaints, so skipped frames never affect accuracy.
    _timer = Timer.periodic(const Duration(milliseconds: 200), (_) {
      if (!mounted) return;
      if (!_now().isBefore(_endAt!)) {
        _finish(_minutes * 60);
      } else {
        setState(() {});
      }
    });
  }

  void _finish(int seconds) {
    _timer?.cancel();
    WakelockPlus.disable().catchError((_) {});
    HapticFeedback.heavyImpact();
    SystemSound.play(SystemSoundType.alert);
    setState(() {
      _phase = _Phase.done;
      _measuredSeconds = seconds;
      if (!_tapMode) {
        _editingCount = true;
        _countController.clear();
      }
    });
  }

  void _onPadTap() {
    switch (_phase) {
      case _Phase.ready:
        _start(firstTap: _tapMode);
      case _Phase.running:
        if (!_tapMode) return;
        if (!_now().isBefore(_endAt!)) return; // taps after time are ignored
        HapticFeedback.selectionClick();
        setState(() => _count++);
      case _Phase.done:
        break;
    }
  }

  void _reset() {
    _timer?.cancel();
    WakelockPlus.disable().catchError((_) {});
    FocusScope.of(context).unfocus();
    setState(() {
      _phase = _Phase.ready;
      _startedAt = null;
      _endAt = null;
      _measuredSeconds = null;
      _count = 0;
      _editingCount = false;
      _countController.clear();
    });
  }

  void _toggleManual() {
    if (_phase == _Phase.done) {
      // Correct the tapped total (e.g. a missed or double tap).
      setState(() {
        _editingCount = !_editingCount;
        _countController.text = _count > 0 ? '$_count' : '';
      });
      return;
    }
    if (_phase == _Phase.running) return;
    setState(() => _tapMode = !_tapMode);
  }

  Future<void> _primary() async {
    switch (_phase) {
      case _Phase.ready:
        _start(firstTap: false);
      case _Phase.running:
        // Stop early and save what was measured.
        final seconds = (_elapsedMs / 1000).round();
        if (seconds < _minSeconds) {
          showMessage(
            context,
            'O\'lchov juda qisqa ($seconds s). Kamida $_minSeconds soniya kerak.',
          );
          return;
        }
        _finish(seconds);
        if (_tapMode) await _save();
      case _Phase.done:
        await _save();
    }
  }

  Future<void> _save() async {
    final seconds = _measuredSeconds;
    if (seconds == null || _saving) return;
    var count = _count;
    if (_editingCount || !_tapMode) {
      final parsed = int.tryParse(_countController.text.trim());
      if (parsed == null || parsed <= 0) {
        showMessage(context, 'Iltimos, 0 dan katta son kiriting');
        return;
      }
      count = parsed;
    }
    if (count <= 0) {
      showMessage(context, 'Hech bir istig\'for sanalmadi');
      return;
    }
    if (count > 100000) {
      showMessage(context, 'Son juda katta ko\'rinadi, tekshirib ko\'ring');
      return;
    }
    setState(() => _saving = true);
    try {
      final m = await ref
          .read(calibrationProvider.notifier)
          .add(
            durationSeconds: seconds,
            count: count,
            measuredAt: _startedAt ?? _now(),
          );
      if (!mounted) return;
      Navigator.of(context).pop(CalibrationResult(m));
    } catch (_) {
      if (mounted) {
        setState(() => _saving = false);
        showMessage(context, 'Saqlashda xatolik yuz berdi');
      }
    }
  }

  Future<bool> _confirmLeave() async {
    if (_phase == _Phase.ready) return true;
    return confirmAction(
      context,
      title: 'O\'lchovni tark etasizmi?',
      message: 'Joriy o\'lchov natijasi saqlanmaydi.',
      confirmLabel: 'Chiqish',
      destructive: true,
    );
  }

  @override
  Widget build(BuildContext context) {
    final summary = ref.watch(paceSummaryProvider);
    final measurements =
        ref.watch(calibrationProvider).value?.measurements ??
        const <CalibrationMeasurement>[];
    final live = _phase == _Phase.done
        ? (_measuredSeconds! > 0 ? _count / (_measuredSeconds! / 60) : null)
        : _livePace;

    return PopScope(
      canPop: _phase == _Phase.ready,
      onPopInvokedWithResult: (didPop, _) async {
        if (didPop) return;
        if (await _confirmLeave() && context.mounted) {
          _reset();
          Navigator.of(context).pop();
        }
      },
      child: Scaffold(
        body: SafeArea(
          child: Column(
            children: [
              const ScreenHeader(title: 'Kalibrlash o\'lchovi', showBack: true),
              Expanded(
                // While counting, a tap anywhere in the content counts too.
                child: GestureDetector(
                  behavior: HitTestBehavior.translucent,
                  onTap: _phase == _Phase.running && _tapMode
                      ? _onPadTap
                      : null,
                  child: ListView(
                    padding: const EdgeInsets.fromLTRB(
                      AppSpace.margin,
                      AppSpace.xs,
                      AppSpace.margin,
                      AppSpace.md,
                    ),
                    children: [
                      _IntroCard(tapMode: _tapMode),
                      const SizedBox(height: AppSpace.lg),
                      _DurationSelector(
                        minutes: _minutes,
                        enabled: _phase == _Phase.ready,
                        onChanged: (m) => setState(() => _minutes = m),
                      ),
                      const SizedBox(height: AppSpace.md),
                      GestureDetector(
                        behavior: HitTestBehavior.opaque,
                        onTapDown: (_) => _onPadTap(),
                        child: Column(
                          key: _padKey,
                          children: [
                            Row(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                Pill(
                                  text:
                                      '${Fmt.clock((_leftMs / 1000).ceil()).substring(3)} qoldi',
                                  icon: Icons.timelapse,
                                  background: AppColors.secondaryContainer,
                                  foreground: AppColors.onSecondaryContainer,
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 14,
                                    vertical: 6,
                                  ),
                                  style: AppText.labelLg.copyWith(
                                    fontFeatures: AppText.tabular,
                                  ),
                                ),
                                const SizedBox(width: AppSpace.sm),
                                Flexible(
                                  child: Pill(
                                    text: switch (_phase) {
                                      _Phase.ready => 'Tayyor',
                                      _Phase.running => 'O\'lchov jarayonida',
                                      _Phase.done => 'Yakunlandi',
                                    },
                                    background: AppColors.surfaceContainerHigh,
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 12,
                                      vertical: 7,
                                    ),
                                    style: AppText.labelMd,
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: AppSpace.md),
                            _TasbehPad(
                              fraction: _elapsedMs / _totalMs,
                              count: _tapMode ? _count : null,
                              timeLeft: Fmt.clock(
                                (_leftMs / 1000).ceil(),
                              ).substring(3),
                              phase: _phase,
                            ),
                            const SizedBox(height: AppSpace.md),
                            Text(
                              _hint(),
                              textAlign: TextAlign.center,
                              style: AppText.bodyMd.copyWith(
                                color: AppColors.onSurfaceVariant,
                              ),
                            ),
                            const SizedBox(height: AppSpace.sm),
                          ],
                        ),
                      ),
                      if (_editingCount) ...[
                        const SizedBox(height: AppSpace.sm),
                        _CountInput(
                          controller: _countController,
                          minutes: (_measuredSeconds ?? _minutes * 60) / 60,
                          label: _tapMode
                              ? 'Sanalgan sonni tuzatish'
                              : '${Fmt.decimal((_measuredSeconds ?? _minutes * 60) / 60)} daqiqa ichida nechta istig\'for aytdingiz?',
                          onSubmitted: _save,
                        ),
                      ],
                      const SizedBox(height: AppSpace.md),
                      _LivePaceCard(pace: live, reference: summary?.median),
                      const SizedBox(height: AppSpace.sm),
                      _HistoryCard(
                        summary: summary,
                        last: measurements.isEmpty ? null : measurements.first,
                        current: live,
                      ),
                      const SizedBox(height: AppSpace.md),
                      const _QuoteCard(),
                    ],
                  ),
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(
                  AppSpace.margin,
                  AppSpace.sm,
                  AppSpace.margin,
                  AppSpace.sm,
                ),
                child: Column(
                  children: [
                    PrimaryButton(
                      label: switch (_phase) {
                        _Phase.ready => 'Boshlash',
                        _Phase.running => 'To\'xtatish va saqlash',
                        _Phase.done => 'Saqlash',
                      },
                      icon: _phase == _Phase.ready
                          ? Icons.play_arrow_rounded
                          : Icons.check_circle_outline,
                      busy: _saving,
                      onPressed: _primary,
                    ),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        QuietButton(
                          label: 'Qayta boshlash',
                          icon: Icons.restart_alt,
                          color: AppColors.onSurfaceVariant,
                          style: AppText.labelLg,
                          onPressed: _phase == _Phase.ready || _saving
                              ? null
                              : _reset,
                        ),
                        Flexible(
                          child: QuietButton(
                            label: _phase == _Phase.done
                                ? (_editingCount && _tapMode
                                      ? 'Sanalganini qoldirish'
                                      : 'Qo\'lda tuzatish')
                                : _tapMode
                                ? 'Qo\'lda kiritishga o\'tish'
                                : 'Bosib sanashga qaytish',
                            icon: Icons.edit_note,
                            color: AppColors.onSurfaceVariant,
                            style: AppText.labelLg,
                            onPressed:
                                _phase == _Phase.running ||
                                    (_phase == _Phase.done && !_tapMode)
                                ? null
                                : _toggleManual,
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  String _hint() {
    switch (_phase) {
      case _Phase.ready:
        return _tapMode
            ? 'Birinchi istig\'for bilan tasbeh tugmasini bosing — vaqt shu '
                  'zahoti boshlanadi'
            : 'Boshlash uchun bosing, so\'ng odatdagidek zikr qiling';
      case _Phase.running:
        return _tapMode
            ? 'Ekranning istalgan joyiga yoki markaziy tasbeh tugmasiga sokin bosing'
            : 'Tabiiy maromingizda zikr qiling. Vaqt tugaganda xabar beriladi';
      case _Phase.done:
        return _tapMode
            ? 'Vaqt tugadi. Natijani saqlang yoki kerak bo\'lsa tuzating'
            : 'Vaqt tugadi. Nechta istig\'for aytganingizni kiriting';
    }
  }
}

class _IntroCard extends StatelessWidget {
  final bool tapMode;
  const _IntroCard({required this.tapMode});

  @override
  Widget build(BuildContext context) {
    return AppCard(
      padding: const EdgeInsets.all(AppSpace.md),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Row(
            children: [
              Icon(Icons.spa, size: 22, color: AppColors.secondary),
              SizedBox(width: AppSpace.sm),
              Expanded(
                child: Text(
                  'Tabiiy maromingizni aniqlang',
                  style: AppText.headlineSm,
                ),
              ),
            ],
          ),
          const SizedBox(height: AppSpace.sm),
          Padding(
            padding: const EdgeInsets.only(left: 30),
            child: Text(
              'Shoshilmasdan, qalbingiz huzur topgan maromda zikr qiling. Har '
              'bir istig\'for aytganda tasbeh tugmasini bosing yoki yakunida '
              'kiriting.',
              style: AppText.bodyMd.copyWith(color: AppColors.onSurfaceVariant),
            ),
          ),
          const SizedBox(height: AppSpace.sm),
          Wrap(
            spacing: AppSpace.sm,
            runSpacing: AppSpace.xs,
            children: [
              const Pill(
                text: 'Sokinlik holati faol',
                dot: true,
                padding: EdgeInsets.symmetric(horizontal: 10, vertical: 5),
              ),
              Pill(
                text: tapMode ? 'Tebranish yoqilgan' : 'Qo\'lda kiritish',
                icon: tapMode ? Icons.vibration : Icons.edit_note,
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 5,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _DurationSelector extends StatelessWidget {
  final int minutes;
  final bool enabled;
  final ValueChanged<int> onChanged;

  const _DurationSelector({
    required this.minutes,
    required this.enabled,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        color: AppColors.surfaceContainer,
        borderRadius: BorderRadius.circular(999),
      ),
      child: Row(
        children: [
          for (final m in const [1, 2, 3])
            Expanded(
              child: GestureDetector(
                onTap: enabled ? () => onChanged(m) : null,
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 200),
                  height: 44,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: m == minutes
                        ? AppColors.primaryContainer
                        : Colors.transparent,
                    borderRadius: BorderRadius.circular(999),
                  ),
                  child: Text(
                    '$m daqiqa',
                    style: AppText.labelLg.copyWith(
                      color: m == minutes
                          ? AppColors.surface
                          : enabled
                          ? AppColors.onSurfaceVariant
                          : AppColors.outlineVariant,
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class _TasbehPad extends StatelessWidget {
  final double fraction;
  final int? count;
  final String timeLeft;
  final _Phase phase;

  const _TasbehPad({
    required this.fraction,
    required this.count,
    required this.timeLeft,
    required this.phase,
  });

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: 300,
      height: 300,
      child: Stack(
        alignment: Alignment.center,
        children: [
          Positioned.fill(
            child: CustomPaint(painter: _PadRingPainter(fraction)),
          ),
          Container(
            width: 236,
            height: 236,
            decoration: const BoxDecoration(
              shape: BoxShape.circle,
              color: AppColors.surfaceContainerLow,
              boxShadow: [
                BoxShadow(
                  color: Color(0x0D1B382B),
                  blurRadius: 20,
                  offset: Offset(0, 4),
                  spreadRadius: -2,
                ),
              ],
            ),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Text(
                  'ASTAG\'FIRULLOH',
                  style: AppText.labelMd.copyWith(letterSpacing: 1.6),
                ),
                const SizedBox(height: 4),
                Text(
                  count != null ? '$count' : timeLeft,
                  style: AppText.displayCounter.copyWith(fontSize: 56),
                ),
                Text(
                  count != null
                      ? (phase == _Phase.done ? 'sanaldi' : 'bosing')
                      : (phase == _Phase.ready ? 'bosing' : 'zikr qiling'),
                  style: AppText.labelMd,
                ),
                const SizedBox(height: 8),
                Container(
                  width: 6,
                  height: 6,
                  decoration: const BoxDecoration(
                    color: AppColors.outline,
                    shape: BoxShape.circle,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _PadRingPainter extends CustomPainter {
  final double fraction;
  _PadRingPainter(this.fraction);

  @override
  void paint(Canvas canvas, Size size) {
    final c = size.center(Offset.zero);
    final outer = size.width / 2;
    // Soft halo.
    canvas.drawCircle(
      c,
      outer,
      Paint()..color = AppColors.secondaryContainer.withValues(alpha: 0.35),
    );
    canvas.drawCircle(
      c,
      outer - 18,
      Paint()..color = AppColors.surfaceContainer,
    );
    // Track.
    final r = outer - 9;
    canvas.drawCircle(
      c,
      r,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2
        ..color = AppColors.terracotta.withValues(alpha: 0.18),
    );
    final f = fraction.clamp(0.0, 1.0);
    final sweep = 2 * math.pi * f;
    if (f > 0) {
      canvas.drawArc(
        Rect.fromCircle(center: c, radius: r),
        -math.pi / 2,
        sweep,
        false,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 3
          ..strokeCap = StrokeCap.round
          ..color = AppColors.secondary,
      );
    }
    // Head marker.
    final a = -math.pi / 2 + sweep;
    canvas.drawCircle(
      Offset(c.dx + r * math.cos(a), c.dy + r * math.sin(a)),
      4,
      Paint()..color = AppColors.primaryContainer,
    );
  }

  @override
  bool shouldRepaint(_PadRingPainter old) => old.fraction != fraction;
}

class _CountInput extends StatelessWidget {
  final TextEditingController controller;
  final double minutes;
  final String label;
  final VoidCallback onSubmitted;

  const _CountInput({
    required this.controller,
    required this.minutes,
    required this.label,
    required this.onSubmitted,
  });

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<TextEditingValue>(
      valueListenable: controller,
      builder: (context, value, _) {
        final n = int.tryParse(value.text.trim());
        final pace = n == null || minutes <= 0 ? null : n / minutes;
        return AppCard(
          padding: const EdgeInsets.all(AppSpace.md),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(label, style: AppText.labelLg),
              const SizedBox(height: AppSpace.sm),
              TextField(
                controller: controller,
                autofocus: true,
                keyboardType: TextInputType.number,
                inputFormatters: [
                  FilteringTextInputFormatter.digitsOnly,
                  LengthLimitingTextInputFormatter(6),
                ],
                decoration: const InputDecoration(
                  labelText: 'Istig\'for soni',
                  hintText: 'masalan, 55',
                ),
                onSubmitted: (_) => onSubmitted(),
              ),
              if (pace != null) ...[
                const SizedBox(height: AppSpace.sm),
                Pill(
                  text: 'Marom: ${Fmt.pace(pace)} ta / daqiqa',
                  icon: Icons.graphic_eq,
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 4,
                  ),
                ),
              ],
            ],
          ),
        );
      },
    );
  }
}

/// Gentle comparison with earlier measurements — never praises speed.
(String, Color, Color) _comparison(double? current, double? reference) {
  if (current == null) {
    return (
      'Kutilmoqda',
      AppColors.surfaceContainerHigh,
      AppColors.onSurfaceVariant,
    );
  }
  if (reference == null) {
    return (
      'Birinchi o\'lchov',
      AppColors.secondaryContainer,
      AppColors.onSecondaryContainer,
    );
  }
  final ratio = current / reference;
  if (ratio > 1.15) {
    return ('Shoshilmang', AppColors.terracottaContainer, AppColors.terracotta);
  }
  if (ratio < 0.85) {
    return ('Sokin marom', AppColors.surfaceContainerHigh, AppColors.secondary);
  }
  return (
    'Barqaror sokinlik',
    AppColors.secondaryContainer,
    AppColors.onSecondaryContainer,
  );
}

class _LivePaceCard extends StatelessWidget {
  final double? pace;
  final double? reference;
  const _LivePaceCard({required this.pace, required this.reference});

  @override
  Widget build(BuildContext context) {
    final (label, bg, fg) = _comparison(pace, reference);
    return AppCard(
      color: AppColors.surfaceContainer,
      padding: const EdgeInsets.all(AppSpace.md),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const IconBadge(
                icon: Icons.speed,
                size: 32,
                background: AppColors.surfaceContainerHigh,
                foreground: AppColors.onSurfaceVariant,
              ),
              const SizedBox(width: AppSpace.sm),
              Expanded(
                child: Text('Joriy hisoblangan marom', style: AppText.labelLg),
              ),
              Pill(
                text: label,
                background: bg,
                foreground: fg,
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 3,
                ),
              ),
            ],
          ),
          const SizedBox(height: AppSpace.sm),
          Text.rich(
            TextSpan(
              children: [
                TextSpan(
                  text: '~${pace == null ? 0 : Fmt.pace(pace!)}',
                  style: AppText.displayCounter.copyWith(fontSize: 34),
                ),
                TextSpan(
                  text: '  ta / daqiqa',
                  style: AppText.bodyLg.copyWith(
                    color: AppColors.onSurfaceVariant,
                  ),
                ),
              ],
            ),
          ),
          const Divider(height: AppSpace.lg, color: AppColors.hairline),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Icon(
                Icons.favorite_border,
                size: 18,
                color: AppColors.onSurfaceVariant,
              ),
              const SizedBox(width: AppSpace.sm),
              Expanded(
                child: Text(
                  'Tezlik muhim emas, samimiyat va barqarorlik ustun. Qalb '
                  'huzurini his eting.',
                  style: AppText.bodySm,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _HistoryCard extends StatelessWidget {
  final PaceSummary? summary;
  final CalibrationMeasurement? last;
  final double? current;

  const _HistoryCard({
    required this.summary,
    required this.last,
    required this.current,
  });

  String _ago(DateTime t) {
    final days = DateTime.now().difference(t).inDays;
    if (days <= 0) return 'Bugun';
    if (days == 1) return 'Kecha';
    return '$days kun oldin';
  }

  @override
  Widget build(BuildContext context) {
    final s = summary;
    final (label, bg, fg) = _comparison(current, s?.median);
    return AppCard(
      color: AppColors.surfaceContainer,
      padding: const EdgeInsets.all(AppSpace.md),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text('Avvalgi o\'lchov tarixi', style: AppText.labelLg),
              ),
              if (last != null)
                Text(
                  _ago(last!.measuredAt),
                  style: AppText.labelSm.copyWith(fontWeight: FontWeight.w500),
                ),
            ],
          ),
          const SizedBox(height: AppSpace.sm),
          if (s == null)
            Text(
              'Hali o\'lchov yo\'q. Bu sizning birinchi o\'lchovingiz.',
              style: AppText.bodySm,
            )
          else
            Row(
              children: [
                const IconBadge(
                  icon: Icons.history,
                  size: 40,
                  background: AppColors.secondaryContainer,
                  foreground: AppColors.onSecondaryContainer,
                ),
                const SizedBox(width: AppSpace.md),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        '${Fmt.pace(s.median)} ta / daqiqa',
                        style: AppText.headlineSm,
                      ),
                      Text(
                        'Median: ${s.measurementCount} ta o\'lchov natijasi asosida',
                        style: AppText.labelSm,
                      ),
                    ],
                  ),
                ),
                if (current != null)
                  Pill(
                    text: label == 'Barqaror sokinlik' ? 'Mos kelmoqda' : label,
                    background: bg,
                    foreground: fg,
                    padding: const EdgeInsets.symmetric(
                      horizontal: 8,
                      vertical: 3,
                    ),
                  ),
              ],
            ),
        ],
      ),
    );
  }
}

class _QuoteCard extends StatelessWidget {
  const _QuoteCard();

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 120,
      padding: const EdgeInsets.all(AppSpace.md),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(AppRadius.xl),
        gradient: const LinearGradient(
          begin: Alignment.bottomLeft,
          end: Alignment.topRight,
          colors: [
            AppColors.primaryContainer,
            Color(0xFF6E8A78),
            AppColors.surfaceContainerHigh,
          ],
          stops: [0, 0.6, 1],
        ),
      ),
      alignment: Alignment.bottomLeft,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          Expanded(
            child: Text(
              '«Allohni ko\'rib turgandek zikr qiling...»',
              style: AppText.bodyLg.copyWith(
                color: AppColors.surface,
                fontStyle: FontStyle.italic,
              ),
            ),
          ),
          Icon(
            Icons.eco_outlined,
            size: 40,
            color: AppColors.surface.withValues(alpha: 0.5),
          ),
        ],
      ),
    );
  }
}
