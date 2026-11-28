import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/theme/app_theme.dart';
import '../../core/utils/formatters.dart';
import '../../domain/entities/session.dart';
import '../providers/data_providers.dart';
import '../widgets/common.dart';
import 'manual_entry_screen.dart';

/// Completion summary right after a session, and details for any session.
class SessionDetailScreen extends ConsumerStatefulWidget {
  final String sessionId;
  final bool justCompleted;

  const SessionDetailScreen({
    super.key,
    required this.sessionId,
    this.justCompleted = false,
  });

  @override
  ConsumerState<SessionDetailScreen> createState() =>
      _SessionDetailScreenState();
}

class _SessionDetailScreenState extends ConsumerState<SessionDetailScreen> {
  final _noteController = TextEditingController();
  final _exactController = TextEditingController();
  bool _exactOpen = false;
  bool _saving = false;
  bool _deleted = false;

  /// Stored values the text fields were last synced from.
  String? _syncedNote;
  String? _syncedExact;

  @override
  void initState() {
    super.initState();
    final s = ref.read(sessionByIdProvider(widget.sessionId));
    if (s != null) _syncFrom(s);
  }

  @override
  void dispose() {
    _noteController.dispose();
    _exactController.dispose();
    super.dispose();
  }

  /// Keeps fields in sync with the stored session (e.g. after it was edited
  /// on another screen) without discarding text the user is typing.
  void _syncFrom(Session s) {
    final note = s.note ?? '';
    if (_syncedNote == null || (note != _syncedNote && _noteController.text.trim() == _syncedNote)) {
      _noteController.text = note;
    }
    _syncedNote = note;
    final exact = s.exactCount?.toString() ?? '';
    if (_syncedExact == null || (exact != _syncedExact && _exactController.text.trim() == _syncedExact)) {
      _exactController.text = exact;
    }
    _syncedExact = exact;
  }

  Future<void> _applyExact(Session s, {required bool clear}) async {
    int? value;
    if (!clear) {
      value = int.tryParse(_exactController.text.trim());
      if (value == null || value < 0) {
        showMessage(context, 'Iltimos, 0 yoki undan katta son kiriting');
        return;
      }
    }
    await ref.read(sessionsProvider.notifier).edit(
          s,
          exactCount: value,
          note: s.note,
        );
    if (!mounted) return;
    FocusScope.of(context).unfocus();
    setState(() {
      _exactOpen = false;
      if (clear) _exactController.clear();
    });
    showMessage(
        context, clear ? 'Aniq son olib tashlandi' : 'Aniq son saqlandi');
  }

  Future<void> _save(Session s) async {
    // A typed-but-not-applied exact count is saved too, never dropped.
    var exact = s.exactCount;
    final exactText = _exactController.text.trim();
    if (exactText.isNotEmpty && exactText != (s.exactCount?.toString() ?? '')) {
      final parsed = int.tryParse(exactText);
      if (parsed == null || parsed < 0) {
        showMessage(context, 'Iltimos, 0 yoki undan katta son kiriting');
        return;
      }
      exact = parsed;
    }
    setState(() => _saving = true);
    try {
      final note = _noteController.text.trim();
      if (note != (s.note ?? '') || exact != s.exactCount) {
        await ref
            .read(sessionsProvider.notifier)
            .edit(s, exactCount: exact, note: note);
      }
      if (!mounted) return;
      HapticFeedback.lightImpact();
      showMessage(context, 'Saqlandi');
      Navigator.of(context).pop();
    } catch (_) {
      if (mounted) {
        setState(() => _saving = false);
        showMessage(context, 'Saqlashda xatolik yuz berdi');
      }
    }
  }

  Future<void> _delete(Session s) async {
    final ok = await confirmAction(
      context,
      title: widget.justCompleted ? 'Seansni bekor qilasizmi?' : 'Seansni o\'chirasizmi?',
      message: 'Bu seans va uning natijalari statistikadan olib tashlanadi. '
          'Bu amalni qaytarib bo\'lmaydi.',
      confirmLabel: 'O\'chirish',
      destructive: true,
    );
    if (!ok || !mounted) return;
    _deleted = true;
    await ref.read(sessionsProvider.notifier).delete(s.id);
    if (!mounted) return;
    showMessage(context, 'Seans o\'chirildi');
    Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    final session = ref.watch(sessionByIdProvider(widget.sessionId));
    final loading = ref.watch(sessionsProvider).isLoading;
    ref.listen(sessionByIdProvider(widget.sessionId), (_, next) {
      if (next != null) _syncFrom(next);
    });

    if (session == null) {
      return Scaffold(
        body: SafeArea(
          child: Column(children: [
            const ScreenHeader(title: 'Seans tafsilotlari', showBack: true),
            Expanded(
              child: Center(
                child: loading || _deleted
                    ? const SizedBox()
                    : Text('Seans topilmadi', style: AppText.bodyMd),
              ),
            ),
          ]),
        ),
      );
    }

    return Scaffold(
      body: SafeArea(
        child: Column(
          children: [
            ScreenHeader(
              title: widget.justCompleted ? 'Seans yakuni' : 'Seans tafsilotlari',
              showBack: true,
              actions: [
                if (session.isManual)
                  IconButton(
                    tooltip: 'Tahrirlash',
                    icon: const Icon(Icons.edit_outlined,
                        size: 22, color: AppColors.onSurfaceVariant),
                    onPressed: () => Navigator.of(context).push(
                      MaterialPageRoute(
                          builder: (_) => ManualEntryScreen(existing: session)),
                    ),
                  ),
              ],
            ),
            Expanded(
              child: ListView(
                padding: const EdgeInsets.fromLTRB(
                    AppSpace.margin, AppSpace.sm, AppSpace.margin, 40),
                children: [
                  if (widget.justCompleted) const _CompletedHeader(),
                  if (!widget.justCompleted) _DateHeader(session: session),
                  _CountCard(
                    session: session,
                    exactOpen: _exactOpen,
                    exactController: _exactController,
                    onToggleExact: () =>
                        setState(() => _exactOpen = !_exactOpen),
                    onApplyExact: () => _applyExact(session, clear: false),
                    onClearExact: () => _applyExact(session, clear: true),
                  ),
                  const SizedBox(height: AppSpace.md),
                  const _JourneyCard(),
                  const SizedBox(height: AppSpace.md),
                  _NoteCard(controller: _noteController),
                  const SizedBox(height: AppSpace.lg),
                  PrimaryButton(
                    label: 'Saqlash',
                    icon: Icons.bookmark_added_outlined,
                    busy: _saving,
                    onPressed: () => _save(session),
                  ),
                  const SizedBox(height: AppSpace.sm),
                  Center(
                    child: QuietButton(
                      label: widget.justCompleted
                          ? 'Seansni bekor qilish'
                          : 'Seansni o\'chirish',
                      icon: Icons.delete_outline,
                      color: AppColors.onSurfaceVariant,
                      style: AppText.labelLg,
                      onPressed: () => _delete(session),
                    ),
                  ),
                  const SizedBox(height: AppSpace.xs),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(Icons.shield_outlined,
                          size: 14,
                          color: AppColors.onSurfaceVariant
                              .withValues(alpha: 0.6)),
                      const SizedBox(width: 6),
                      Flexible(
                        child: Text(
                          'Faqat qurilmangizda, shaxsiy daftaringizda saqlanadi',
                          style: AppText.labelSm.copyWith(
                              color: AppColors.onSurfaceVariant
                                  .withValues(alpha: 0.6)),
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
    );
  }
}

class _CompletedHeader extends StatelessWidget {
  const _CompletedHeader();

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: AppSpace.lg),
      child: Column(
        children: [
          Container(
            width: 64,
            height: 64,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: AppColors.secondaryContainer.withValues(alpha: 0.4),
            ),
            child: const Icon(Icons.spa, size: 32, color: AppColors.secondary),
          ),
          const SizedBox(height: AppSpace.sm),
          Text('SEANS YAKUNLANDI',
              style: AppText.labelSm.copyWith(
                  color: AppColors.secondary, letterSpacing: 1)),
          const SizedBox(height: 4),
          const Text('Alhamdulillah', style: AppText.headlineLg),
          const SizedBox(height: 4),
          const SizedBox(
            width: 280,
            child: Text(
              'Sokin zikringiz qalbga osoyishtalik, yo\'lingizga '
              'yengillik olib kelsin.',
              textAlign: TextAlign.center,
              style: AppText.bodySm,
            ),
          ),
        ],
      ),
    );
  }
}

class _DateHeader extends StatelessWidget {
  final Session session;
  const _DateHeader({required this.session});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: AppSpace.md),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  session.isManual ? 'QO\'LDA KIRITILGAN' : 'VAQT BILAN O\'LCHANGAN',
                  style: AppText.eyebrow,
                ),
                const SizedBox(height: 2),
                Text(Fmt.dateWithWeekday(session.date),
                    style: AppText.headlineMd),
                if (!session.isManual)
                  Text(
                    '${Fmt.time(session.startedAt)} – ${Fmt.time(session.endedAt)}',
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

class _CountCard extends StatelessWidget {
  final Session session;
  final bool exactOpen;
  final TextEditingController exactController;
  final VoidCallback onToggleExact;
  final VoidCallback onApplyExact;
  final VoidCallback onClearExact;

  const _CountCard({
    required this.session,
    required this.exactOpen,
    required this.exactController,
    required this.onToggleExact,
    required this.onApplyExact,
    required this.onClearExact,
  });

  @override
  Widget build(BuildContext context) {
    final s = session;
    final String countLabel = switch (s.countType) {
      CountType.exact => '+${Fmt.number(s.exactCount ?? 0)}',
      CountType.estimated => '+${Fmt.number(s.estimatedCount ?? 0)}',
      CountType.none => '—',
    };
    final String typeLabel = switch (s.countType) {
      CountType.exact => 'Aniq son (siz kiritgan)',
      CountType.estimated =>
        'Tabiiy sur\'at asosida taxminiy (~${Fmt.pace(s.paceUsed ?? 0)}/daq)',
      CountType.none => 'Sur\'at o\'lchanmagan — faqat vaqt saqlandi',
    };

    return AppCard(
      child: Column(
        children: [
          Row(
            children: [
              const Icon(Icons.schedule,
                  size: 18, color: AppColors.onSurfaceVariant),
              const SizedBox(width: 4),
              Text('Davomiylik', style: AppText.labelMd),
              const Spacer(),
              Text(Fmt.duration(s.activeSeconds),
                  style: AppText.bodyMd.copyWith(
                      fontWeight: FontWeight.w500, color: AppColors.primary)),
            ],
          ),
          const SizedBox(height: AppSpace.md),
          Text('ISTIG\'FOR',
              style: AppText.labelMd.copyWith(letterSpacing: 1)),
          const SizedBox(height: 4),
          FittedBox(child: Text(countLabel, style: AppText.displayCounter)),
          const SizedBox(height: AppSpace.sm),
          Pill(
            text: typeLabel,
            icon: s.isExact ? Icons.check : Icons.graphic_eq,
            background: s.isExact
                ? AppColors.secondaryContainer
                : AppColors.surfaceContainer,
            foreground:
                s.isExact ? AppColors.onSecondaryContainer : AppColors.onSurfaceVariant,
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
          ),
          if (s.isExact && s.estimatedCount != null) ...[
            const SizedBox(height: 4),
            Text(
              'Sur\'at bo\'yicha taxmin: ~${Fmt.number(s.estimatedCount!)}',
              style: AppText.labelSm.copyWith(fontWeight: FontWeight.w500),
            ),
          ],
          const SizedBox(height: AppSpace.md),
          Material(
            color: AppColors.surfaceContainerHigh.withValues(alpha: 0.6),
            borderRadius: BorderRadius.circular(AppRadius.md),
            child: InkWell(
              borderRadius: BorderRadius.circular(AppRadius.md),
              onTap: onToggleExact,
              child: Padding(
                padding:
                    const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                child: Row(
                  children: [
                    const Icon(Icons.tune, size: 18, color: AppColors.secondary),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        s.isExact ? 'Aniq sonni o\'zgartirish' : 'Aniq sonni kiritish',
                        style: AppText.labelMd.copyWith(
                            color: AppColors.primary,
                            fontWeight: FontWeight.w500),
                      ),
                    ),
                    AnimatedRotation(
                      turns: exactOpen ? 0.5 : 0,
                      duration: const Duration(milliseconds: 200),
                      child: const Icon(Icons.expand_more,
                          size: 18, color: AppColors.outline),
                    ),
                  ],
                ),
              ),
            ),
          ),
          AnimatedSize(
            duration: const Duration(milliseconds: 200),
            child: !exactOpen
                ? const SizedBox(width: double.infinity)
                : Padding(
                    padding: const EdgeInsets.only(top: AppSpace.sm),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('Tasbeh yoki hisoblagichdagi son',
                            style: AppText.labelSm),
                        if (!s.isManual && s.activeSeconds >= 60)
                          Padding(
                            padding: const EdgeInsets.only(top: 2),
                            child: Text(
                              'Aniq son hisobdagi tezlikni haqiqiy '
                              'maromingizga moslashtiradi.',
                              style: AppText.labelSm.copyWith(
                                  color: AppColors.secondary,
                                  fontWeight: FontWeight.w500),
                            ),
                          ),
                        const SizedBox(height: 6),
                        Row(
                          children: [
                            Expanded(
                              child: TextField(
                                controller: exactController,
                                keyboardType: TextInputType.number,
                                inputFormatters: [
                                  FilteringTextInputFormatter.digitsOnly
                                ],
                                decoration: const InputDecoration(
                                    hintText: 'masalan, 1000'),
                                onSubmitted: (_) => onApplyExact(),
                              ),
                            ),
                            const SizedBox(width: 8),
                            FilledButton(
                              onPressed: onApplyExact,
                              style: FilledButton.styleFrom(
                                backgroundColor: AppColors.secondary,
                                shape: RoundedRectangleBorder(
                                    borderRadius:
                                        BorderRadius.circular(AppRadius.md)),
                                padding: const EdgeInsets.symmetric(
                                    horizontal: 16, vertical: 14),
                              ),
                              child: const Text('Qo\'llash'),
                            ),
                          ],
                        ),
                        if (s.isExact)
                          Align(
                            alignment: Alignment.centerLeft,
                            child: QuietButton(
                              label: s.paceUsed != null
                                  ? 'Aniq sonni olib tashlash (taxminiyga qaytish)'
                                  : 'Aniq sonni olib tashlash',
                              onPressed: onClearExact,
                              color: AppColors.onSurfaceVariant,
                            ),
                          ),
                      ],
                    ),
                  ),
          ),
        ],
      ),
    );
  }
}

class _JourneyCard extends ConsumerWidget {
  const _JourneyCard();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final p = ref.watch(progressProvider);
    final approx = p.includesEstimates ? '~' : '';
    final minutes = p.remainingMinutes;
    return AppCard(
      child: Column(
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('UMUMIY YO\'L',
                        style: AppText.labelSm.copyWith(
                            color: AppColors.secondary, letterSpacing: 1)),
                    const SizedBox(height: 2),
                    Text('${Fmt.percent(p.fraction)} bajarildi',
                        style: AppText.headlineSm),
                  ],
                ),
              ),
              SizedBox(
                width: 48,
                height: 48,
                child: ProgressRing(
                  fraction: p.fraction,
                  strokeWidth: 3.2,
                  color: AppColors.secondary,
                  trackColor: AppColors.surfaceContainerHighest,
                  child: Text('${(p.fraction * 100).round()}%',
                      style: AppText.labelSm.copyWith(
                          color: AppColors.primary, fontSize: 10)),
                ),
              ),
            ],
          ),
          const SizedBox(height: AppSpace.md),
          Row(
            children: [
              Text('Natija', style: AppText.bodySm),
              const Spacer(),
              Text.rich(TextSpan(children: [
                TextSpan(
                  text: '$approx${Fmt.number(p.completed)}',
                  style: AppText.bodySm.copyWith(
                      color: AppColors.primary,
                      fontWeight: FontWeight.w500,
                      fontFeatures: AppText.tabular),
                ),
                TextSpan(
                    text: ' / ${Fmt.number(p.target)}', style: AppText.bodySm),
              ])),
            ],
          ),
          const SizedBox(height: 8),
          ThinBar(fraction: p.fraction),
          const SizedBox(height: 8),
          Row(
            children: [
              Container(
                width: 6,
                height: 6,
                decoration: const BoxDecoration(
                    color: AppColors.secondary, shape: BoxShape.circle),
              ),
              const SizedBox(width: 4),
              Text('Qolgan: $approx${Fmt.number(p.remaining)}',
                  style: AppText.labelSm),
              const Spacer(),
              Text(
                p.isReached
                    ? 'Maqsadga yetildi'
                    : minutes == null
                        ? 'Vaqt: kalibrlash kerak'
                        : '~${Fmt.hours(minutes)} qoldi',
                style: AppText.labelSm,
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _NoteCard extends StatelessWidget {
  final TextEditingController controller;
  const _NoteCard({required this.controller});

  @override
  Widget build(BuildContext context) {
    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Row(
            children: [
              Icon(Icons.edit_note, size: 20, color: AppColors.secondary),
              SizedBox(width: 8),
              Text('Qalb qaydi', style: AppText.headlineSm),
            ],
          ),
          const SizedBox(height: AppSpace.sm),
          Text(
            'Ushbu lahzadagi osoyishtalik, niyat yoki duoni yozib qo\'ying.',
            style: AppText.bodySm,
          ),
          const SizedBox(height: AppSpace.sm),
          TextField(
            controller: controller,
            minLines: 3,
            maxLines: 6,
            maxLength: 1000,
            textCapitalization: TextCapitalization.sentences,
            style: AppText.bodySm.copyWith(color: AppColors.onSurface),
            decoration: const InputDecoration(
              hintText: 'Tongdan keyingi sokin hozirlik; sabr uchun shukr...',
              counterText: '',
            ),
          ),
        ],
      ),
    );
  }
}
