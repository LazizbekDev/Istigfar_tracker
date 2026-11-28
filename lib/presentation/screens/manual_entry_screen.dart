import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/theme/app_theme.dart';
import '../../core/utils/date_key.dart';
import '../../core/utils/formatters.dart';
import '../../core/utils/id_generator.dart';
import '../../domain/entities/session.dart';
import '../../domain/logic/count_estimator.dart';
import '../providers/core_providers.dart';
import '../providers/data_providers.dart';
import '../widgets/common.dart';

/// Adds a previous session, or edits a manually entered one.
class ManualEntryScreen extends ConsumerStatefulWidget {
  final Session? existing;
  final DateKey? initialDate;

  const ManualEntryScreen({super.key, this.existing, this.initialDate});

  @override
  ConsumerState<ManualEntryScreen> createState() => _ManualEntryScreenState();
}

class _ManualEntryScreenState extends ConsumerState<ManualEntryScreen> {
  final _formKey = GlobalKey<FormState>();
  final _hours = TextEditingController();
  final _minutes = TextEditingController();
  final _exact = TextEditingController();
  final _note = TextEditingController();

  /// Generated once so a double tap can never create two records.
  final String _newId = generateId();

  DateKey? _date;
  bool _useEstimate = true;
  bool _saving = false;

  bool get _isEdit => widget.existing != null;

  @override
  void initState() {
    super.initState();
    final e = widget.existing;
    if (e != null) {
      _hours.text = '${e.activeSeconds ~/ 3600}';
      _minutes.text = '${(e.activeSeconds % 3600 / 60).round()}';
      if (e.exactCount != null) _exact.text = '${e.exactCount}';
      _note.text = e.note ?? '';
      _date = e.date;
    } else {
      _date = widget.initialDate;
    }
    for (final c in [_hours, _minutes, _exact]) {
      c.addListener(() => setState(() {}));
    }
  }

  @override
  void dispose() {
    for (final c in [_hours, _minutes, _exact, _note]) {
      c.dispose();
    }
    super.dispose();
  }

  int get _durationSeconds {
    final h = int.tryParse(_hours.text.trim()) ?? 0;
    final m = int.tryParse(_minutes.text.trim()) ?? 0;
    return h * 3600 + m * 60;
  }

  int? get _exactValue {
    final t = _exact.text.trim();
    return t.isEmpty ? null : int.tryParse(t);
  }

  Future<void> _pickDate() async {
    final today = ref.read(todayProvider);
    final picked = await showDatePicker(
      context: context,
      initialDate: (_date ?? today).startOfDay,
      firstDate: DateTime(2000),
      lastDate: today.startOfDay,
      helpText: 'Sanani tanlang',
      cancelText: 'Bekor qilish',
      confirmText: 'Tanlash',
    );
    if (picked != null) setState(() => _date = DateKey.fromDateTime(picked));
  }

  Future<void> _save() async {
    if (_saving) return;
    if (!_formKey.currentState!.validate()) return;
    final seconds = _durationSeconds;
    if (seconds <= 0) {
      showMessage(context, 'Davomiylik noldan katta bo\'lishi kerak');
      return;
    }
    setState(() => _saving = true);
    final DateKey today = ref.read(todayProvider);
    final date = _date ?? today;
    final notifier = ref.read(sessionsProvider.notifier);
    try {
      if (_isEdit) {
        await notifier.edit(
          widget.existing!,
          date: date,
          durationSeconds: seconds,
          exactCount: _exactValue,
          note: _note.text,
        );
      } else {
        await notifier.addManual(
          id: _newId,
          date: date,
          durationSeconds: seconds,
          exactCount: _exactValue,
          useEstimate: _useEstimate,
          note: _note.text,
        );
      }
      if (!mounted) return;
      showMessage(context, _isEdit ? 'O\'zgarishlar saqlandi' : 'Seans qo\'shildi');
      Navigator.of(context).pop();
    } on ArgumentError catch (e) {
      if (mounted) {
        setState(() => _saving = false);
        showMessage(context, '${e.message}');
      }
    } catch (_) {
      if (mounted) {
        setState(() => _saving = false);
        showMessage(context, 'Saqlashda xatolik yuz berdi');
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final today = ref.watch(todayProvider);
    final pace = ref.watch(effectivePaceProvider);
    final date = _date ?? today;

    // Pace for the preview: edits keep the session's own historical pace.
    final double? previewPace =
        _isEdit ? widget.existing!.paceUsed : pace?.pace;
    final estimate = (_exactValue == null && (_isEdit || _useEstimate))
        ? estimateCount(activeSeconds: _durationSeconds, pace: previewPace)
        : null;

    return Scaffold(
      body: SafeArea(
        child: Column(
          children: [
            ScreenHeader(
              title: _isEdit ? 'Seansni tahrirlash' : 'Avvalgi seans',
              showBack: true,
            ),
            Expanded(
              child: Form(
                key: _formKey,
                child: ListView(
                  padding: const EdgeInsets.fromLTRB(
                      AppSpace.margin, AppSpace.sm, AppSpace.margin, 40),
                  children: [
                    Text(
                      'Ilgari bajargan istig\'foringizni qo\'shing. U statistika '
                      'va taqvimda boshqa seanslar kabi hisobga olinadi.',
                      style: AppText.bodySm,
                    ),
                    const SizedBox(height: AppSpace.lg),
                    AppCard(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text('Davomiylik', style: AppText.headlineSm),
                          const SizedBox(height: AppSpace.sm),
                          Row(
                            children: [
                              Expanded(
                                child: _NumberField(
                                  controller: _hours,
                                  label: 'Soat',
                                  validator: (v) {
                                    final n = int.tryParse(v ?? '');
                                    if ((v ?? '').isNotEmpty &&
                                        (n == null || n > 24)) {
                                      return '0–24';
                                    }
                                    return null;
                                  },
                                ),
                              ),
                              const SizedBox(width: AppSpace.sm),
                              Expanded(
                                child: _NumberField(
                                  controller: _minutes,
                                  label: 'Daqiqa',
                                  validator: (v) {
                                    final n = int.tryParse(v ?? '');
                                    if ((v ?? '').isNotEmpty &&
                                        (n == null || n > 59)) {
                                      return '0–59';
                                    }
                                    return null;
                                  },
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: AppSpace.lg),
                          const Text('Sana', style: AppText.headlineSm),
                          const SizedBox(height: AppSpace.sm),
                          Material(
                            color: AppColors.surfaceContainerLowest,
                            borderRadius: BorderRadius.circular(AppRadius.md),
                            child: InkWell(
                              borderRadius:
                                  BorderRadius.circular(AppRadius.md),
                              onTap: _pickDate,
                              child: Container(
                                padding: const EdgeInsets.all(12),
                                decoration: BoxDecoration(
                                  borderRadius:
                                      BorderRadius.circular(AppRadius.md),
                                  border:
                                      Border.all(color: AppColors.hairline),
                                ),
                                child: Row(
                                  children: [
                                    const Icon(Icons.calendar_today_outlined,
                                        size: 18, color: AppColors.secondary),
                                    const SizedBox(width: 8),
                                    Expanded(
                                      child: Text(
                                        date == today
                                            ? 'Bugun, ${Fmt.dateShort(date)}'
                                            : Fmt.dateWithWeekday(date),
                                        style: AppText.bodyMd,
                                      ),
                                    ),
                                    Text('O\'zgartirish',
                                        style: AppText.labelMd.copyWith(
                                            color: AppColors.secondary)),
                                  ],
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: AppSpace.md),
                    AppCard(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text('Aniq son (ixtiyoriy)',
                              style: AppText.headlineSm),
                          const SizedBox(height: 4),
                          Text(
                            'Agar sanagan bo\'lsangiz, kiriting. Aniq son hech '
                            'qachon avtomatik o\'zgartirilmaydi.',
                            style: AppText.bodySm,
                          ),
                          const SizedBox(height: AppSpace.sm),
                          _NumberField(
                            controller: _exact,
                            label: 'Istig\'for soni',
                            validator: (v) {
                              if ((v ?? '').isEmpty) return null;
                              final n = int.tryParse(v!);
                              if (n == null || n < 0) return 'Noto\'g\'ri son';
                              return null;
                            },
                          ),
                          const SizedBox(height: AppSpace.md),
                          _EstimateInfo(
                            hasExact: _exactValue != null,
                            isEdit: _isEdit,
                            previewPace: previewPace,
                            estimate: estimate,
                            useEstimate: _useEstimate,
                            onToggle: (v) => setState(() => _useEstimate = v),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: AppSpace.md),
                    AppCard(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text('Izoh (ixtiyoriy)',
                              style: AppText.headlineSm),
                          const SizedBox(height: AppSpace.sm),
                          TextField(
                            controller: _note,
                            minLines: 2,
                            maxLines: 5,
                            maxLength: 1000,
                            textCapitalization: TextCapitalization.sentences,
                            decoration: const InputDecoration(
                              hintText: 'Niyat, duo yoki his-tuyg\'u...',
                              counterText: '',
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: AppSpace.lg),
                    PrimaryButton(
                      label: 'Saqlash',
                      icon: Icons.bookmark_added_outlined,
                      busy: _saving,
                      onPressed: _save,
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _EstimateInfo extends StatelessWidget {
  final bool hasExact;
  final bool isEdit;
  final double? previewPace;
  final int? estimate;
  final bool useEstimate;
  final ValueChanged<bool> onToggle;

  const _EstimateInfo({
    required this.hasExact,
    required this.isEdit,
    required this.previewPace,
    required this.estimate,
    required this.useEstimate,
    required this.onToggle,
  });

  @override
  Widget build(BuildContext context) {
    if (hasExact) {
      return const Pill(
        text: 'Aniq son sifatida saqlanadi',
        icon: Icons.check,
        background: AppColors.secondaryContainer,
        foreground: AppColors.onSecondaryContainer,
        padding: EdgeInsets.symmetric(horizontal: 12, vertical: 4),
      );
    }
    if (previewPace == null) {
      return Text(
        isEdit
            ? 'Bu seans uchun sur\'at qayd etilmagan — faqat davomiylik saqlanadi.'
            : 'Sur\'at hali o\'lchanmagan — faqat davomiylik saqlanadi. '
                'Taxminiy son o\'ylab topilmaydi.',
        style: AppText.bodySm,
      );
    }
    final preview = estimate == null
        ? null
        : '≈ ${Fmt.number(estimate!)} istig\'for (${Fmt.pace(previewPace!)} / daq)';
    if (isEdit) {
      return Text(
        'Taxminiy son seansning asl sur\'ati bilan hisoblanadi'
        '${preview != null ? ': $preview' : '.'}',
        style: AppText.bodySm,
      );
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Expanded(
              child: Text('Sur\'at asosida taxminiy sonni hisoblash',
                  style: AppText.labelLg),
            ),
            Switch(value: useEstimate, onChanged: onToggle),
          ],
        ),
        if (useEstimate && preview != null)
          Pill(
            text: 'Taxminiy: $preview',
            icon: Icons.graphic_eq,
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
          ),
      ],
    );
  }
}

class _NumberField extends StatelessWidget {
  final TextEditingController controller;
  final String label;
  final FormFieldValidator<String>? validator;

  const _NumberField({
    required this.controller,
    required this.label,
    this.validator,
  });

  @override
  Widget build(BuildContext context) {
    return TextFormField(
      controller: controller,
      keyboardType: TextInputType.number,
      inputFormatters: [
        FilteringTextInputFormatter.digitsOnly,
        LengthLimitingTextInputFormatter(7),
      ],
      decoration: InputDecoration(labelText: label),
      validator: validator,
    );
  }
}
