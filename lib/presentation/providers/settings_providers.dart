import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'core_providers.dart';

class ReminderSettings {
  final bool enabled;
  final int minutesOfDay;
  const ReminderSettings({required this.enabled, required this.minutesOfDay});
}

final reminderProvider =
    NotifierProvider<ReminderNotifier, ReminderSettings>(ReminderNotifier.new);

class ReminderNotifier extends Notifier<ReminderSettings> {
  @override
  ReminderSettings build() {
    final s = ref.watch(settingsRepositoryProvider);
    return ReminderSettings(
        enabled: s.reminderEnabled, minutesOfDay: s.reminderMinutes);
  }

  /// Enables reminders after asking for permission. Returns false if the
  /// permission was denied (reminders stay off).
  Future<bool> setEnabled(bool enabled) async {
    final settings = ref.read(settingsRepositoryProvider);
    final notifications = ref.read(notificationServiceProvider);
    if (enabled) {
      final granted = await notifications.requestPermission();
      if (!granted) return false;
      await notifications.scheduleDaily(state.minutesOfDay);
    } else {
      await notifications.cancelReminder();
    }
    await settings.setReminderEnabled(enabled);
    state = ReminderSettings(enabled: enabled, minutesOfDay: state.minutesOfDay);
    return true;
  }

  Future<void> setTime(int minutesOfDay) async {
    await ref.read(settingsRepositoryProvider).setReminderMinutes(minutesOfDay);
    if (state.enabled) {
      await ref.read(notificationServiceProvider).scheduleDaily(minutesOfDay);
    }
    state = ReminderSettings(enabled: state.enabled, minutesOfDay: minutesOfDay);
  }
}

final breathAuraProvider =
    NotifierProvider<BreathAuraNotifier, bool>(BreathAuraNotifier.new);

class BreathAuraNotifier extends Notifier<bool> {
  @override
  bool build() => ref.watch(settingsRepositoryProvider).breathAura;

  Future<void> toggle() async {
    final next = !state;
    await ref.read(settingsRepositoryProvider).setBreathAura(next);
    state = next;
  }
}
