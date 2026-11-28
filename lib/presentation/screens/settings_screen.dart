import 'dart:convert';
import 'dart:typed_data';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/theme/app_theme.dart';
import '../../core/utils/date_key.dart';
import '../../core/utils/formatters.dart';
import '../../data/backup/backup_service.dart';
import '../providers/core_providers.dart';
import '../providers/data_providers.dart';
import '../providers/settings_providers.dart';
import '../widgets/common.dart';
import '../widgets/session_widgets.dart';
import 'history_screen.dart';

class SettingsScreen extends ConsumerStatefulWidget {
  const SettingsScreen({super.key});

  @override
  ConsumerState<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends ConsumerState<SettingsScreen> {
  bool _busy = false;

  Future<void> _toggleReminder(bool enable) async {
    final ok = await ref.read(reminderProvider.notifier).setEnabled(enable);
    if (!mounted) return;
    if (!ok) {
      showMessage(context,
          'Bildirishnomalarga ruxsat berilmadi. Uni telefon sozlamalarida yoqishingiz mumkin.');
    } else {
      showMessage(context, enable ? 'Kunlik eslatma yoqildi' : 'Eslatma o\'chirildi');
    }
  }

  Future<void> _pickTime() async {
    final current = ref.read(reminderProvider).minutesOfDay;
    final picked = await showTimePicker(
      context: context,
      initialTime: TimeOfDay(hour: current ~/ 60, minute: current % 60),
      helpText: 'Eslatma vaqti',
      cancelText: 'Bekor qilish',
      confirmText: 'Tanlash',
      builder: (ctx, child) => MediaQuery(
        data: MediaQuery.of(ctx).copyWith(alwaysUse24HourFormat: true),
        child: child!,
      ),
    );
    if (picked != null) {
      await ref
          .read(reminderProvider.notifier)
          .setTime(picked.hour * 60 + picked.minute);
    }
  }

  Future<void> _export() async {
    setState(() => _busy = true);
    try {
      final json = await ref.read(backupServiceProvider).exportJson();
      final today = DateKey.today();
      final uri = await FilePicker.saveFile(
        fileName: 'istigfar_zaxira_$today.json',
        bytes: Uint8List.fromList(utf8.encode(json)),
        mimeType: 'application/json',
        dialogTitle: 'Zaxira nusxasini saqlash',
      );
      if (mounted && uri != null) {
        showMessage(context, 'Ma\'lumotlar eksport qilindi');
      }
    } catch (e) {
      if (mounted) showMessage(context, 'Eksport qilib bo\'lmadi');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _import() async {
    setState(() => _busy = true);
    try {
      final files = await FilePicker.pickFiles(
        dialogTitle: 'Zaxira faylini tanlang',
        type: FileType.any,
      );
      if (files.isEmpty) return;
      final bytes = await files.first.readAsBytes();
      final BackupData data;
      try {
        // Validate everything before touching the database.
        data = BackupService.parse(utf8.decode(bytes));
      } on FormatException catch (e) {
        if (mounted) showMessage(context, 'Fayl noto\'g\'ri: ${e.message}');
        return;
      }
      if (!mounted) return;
      final currentTarget = ref.read(targetProvider);
      final ok = await confirmAction(
        context,
        title: 'Ma\'lumotlarni import qilish',
        message: 'Faylda ${data.sessions.length} ta seans va '
            '${data.calibrations.length} ta o\'lchov bor.\n\n'
            'Mavjud ma\'lumotlar o\'chirilmaydi va o\'zgartirilmaydi — faqat '
            'yangi yozuvlar qo\'shiladi.'
            '${data.target != null && data.target != currentTarget ? '\n\nMaqsad ${Fmt.number(data.target!)} ga o\'rnatiladi.' : ''}',
        confirmLabel: 'Import qilish',
      );
      if (!ok) return;
      final result = await ref.read(backupServiceProvider).merge(data);
      _invalidateAll();
      if (mounted) {
        showMessage(
          context,
          'Qo\'shildi: ${result.sessionsAdded} seans, ${result.calibrationsAdded} o\'lchov. '
          'O\'tkazib yuborildi (mavjud): ${result.sessionsSkipped + result.calibrationsSkipped}.',
        );
      }
    } catch (e) {
      if (mounted) showMessage(context, 'Import qilib bo\'lmadi');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _reset() async {
    final first = await confirmAction(
      context,
      title: 'Barcha ma\'lumotlarni o\'chirish',
      message: 'Barcha seanslar, kalibrlash o\'lchovlari va sozlamalar butunlay '
          'o\'chiriladi. Avval eksport qilib olishingizni tavsiya qilamiz.',
      confirmLabel: 'Davom etish',
      destructive: true,
    );
    if (!first || !mounted) return;
    final second = await confirmAction(
      context,
      title: 'Ishonchingiz komilmi?',
      message: 'Bu amalni qaytarib bo\'lmaydi.',
      confirmLabel: 'Hammasini o\'chirish',
      destructive: true,
    );
    if (!second) return;
    await ref.read(notificationServiceProvider).cancelReminder();
    await ref.read(backupServiceProvider).resetAll();
    _invalidateAll();
    if (mounted) showMessage(context, 'Barcha ma\'lumotlar o\'chirildi');
  }

  void _invalidateAll() {
    ref.invalidate(sessionsProvider);
    ref.invalidate(calibrationProvider);
    ref.invalidate(activeSessionProvider);
    ref.invalidate(targetProvider);
    ref.invalidate(reminderProvider);
    ref.invalidate(breathAuraProvider);
  }

  @override
  Widget build(BuildContext context) {
    final target = ref.watch(targetProvider);
    final reminder = ref.watch(reminderProvider);

    return Scaffold(
      body: SafeArea(
        child: Column(
          children: [
            const ScreenHeader(title: 'Sozlamalar', showBack: true),
            Expanded(
              child: AbsorbPointer(
                absorbing: _busy,
                child: ListView(
                  padding: const EdgeInsets.fromLTRB(
                      AppSpace.margin, AppSpace.sm, AppSpace.margin, 40),
                  children: [
                    const _Section('MAQSAD'),
                    _SettingsGroup(children: [
                      _SettingsTile(
                        icon: Icons.flag_outlined,
                        title: 'Umumiy maqsad',
                        subtitle: '${Fmt.number(target)} istig\'for',
                        onTap: () => editTargetDialog(context, ref),
                      ),
                    ]),
                    const _Section('ESLATMALAR'),
                    _SettingsGroup(children: [
                      _SettingsTile(
                        icon: Icons.notifications_none,
                        title: 'Kunlik eslatma',
                        subtitle: '“Bugun ham bir oz vaqt ajratishingiz mumkin.”',
                        trailing: Switch(
                          value: reminder.enabled,
                          onChanged: _toggleReminder,
                        ),
                      ),
                      _SettingsTile(
                        icon: Icons.schedule,
                        title: 'Eslatma vaqti',
                        subtitle: Fmt.timeOfDay(reminder.minutesOfDay),
                        enabled: reminder.enabled,
                        onTap: reminder.enabled ? _pickTime : null,
                      ),
                    ]),
                    const _Section('MA\'LUMOTLAR'),
                    _SettingsGroup(children: [
                      _SettingsTile(
                        icon: Icons.history,
                        title: 'Seans tarixi',
                        onTap: () => Navigator.of(context).push(
                            MaterialPageRoute(
                                builder: (_) => const HistoryScreen())),
                      ),
                      _SettingsTile(
                        icon: Icons.upload_file_outlined,
                        title: 'Eksport (JSON)',
                        subtitle: 'Barcha ma\'lumotlarning zaxira nusxasi',
                        onTap: _export,
                      ),
                      _SettingsTile(
                        icon: Icons.download_outlined,
                        title: 'Import (JSON)',
                        subtitle: 'Mavjud ma\'lumotlar saqlanib qoladi',
                        onTap: _import,
                      ),
                      _SettingsTile(
                        icon: Icons.delete_forever_outlined,
                        title: 'Barcha ma\'lumotlarni o\'chirish',
                        color: AppColors.terracotta,
                        onTap: _reset,
                      ),
                    ]),
                    const SizedBox(height: AppSpace.lg),
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Icon(Icons.shield_outlined,
                            size: 16,
                            color: AppColors.onSurfaceVariant
                                .withValues(alpha: 0.7)),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            'Barcha ma\'lumotlar faqat qurilmangizda saqlanadi. '
                            'Internet, hisob, reklama yoki kuzatuv yo\'q.',
                            style: AppText.bodySm,
                          ),
                        ),
                      ],
                    ),
                    if (_busy)
                      const Padding(
                        padding: EdgeInsets.only(top: AppSpace.lg),
                        child: Center(child: CircularProgressIndicator()),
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

class _Section extends StatelessWidget {
  final String title;
  const _Section(this.title);

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(top: AppSpace.lg, bottom: AppSpace.sm),
        child: Text(title, style: AppText.eyebrow),
      );
}

class _SettingsGroup extends StatelessWidget {
  final List<Widget> children;
  const _SettingsGroup({required this.children});

  @override
  Widget build(BuildContext context) {
    return AppCard(
      padding: EdgeInsets.zero,
      child: Column(
        children: [
          for (var i = 0; i < children.length; i++) ...[
            children[i],
            if (i < children.length - 1)
              const Divider(
                  height: 1,
                  indent: 56,
                  color: AppColors.hairline,
                  thickness: 1),
          ],
        ],
      ),
    );
  }
}

class _SettingsTile extends StatelessWidget {
  final IconData icon;
  final String title;
  final String? subtitle;
  final Widget? trailing;
  final VoidCallback? onTap;
  final bool enabled;
  final Color color;

  const _SettingsTile({
    required this.icon,
    required this.title,
    this.subtitle,
    this.trailing,
    this.onTap,
    this.enabled = true,
    this.color = AppColors.primary,
  });

  @override
  Widget build(BuildContext context) {
    return Opacity(
      opacity: enabled ? 1 : 0.5,
      child: ListTile(
        onTap: onTap,
        leading: Icon(icon, color: color == AppColors.primary ? AppColors.secondary : color),
        title: Text(title, style: AppText.labelLg.copyWith(color: color)),
        subtitle: subtitle == null
            ? null
            : Text(subtitle!, style: AppText.bodySm),
        trailing: trailing ??
            (onTap != null
                ? const Icon(Icons.chevron_right, color: AppColors.outline)
                : null),
      ),
    );
  }
}
