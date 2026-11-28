import 'package:shared_preferences/shared_preferences.dart';

import '../../domain/logic/pace_calculator.dart';

/// Lightweight settings stored in SharedPreferences.
class SettingsRepository {
  static const int defaultTarget = 40000;
  static const int maxTarget = 100000000;

  static const _kTarget = 'target';
  static const _kReminderEnabled = 'reminder_enabled';
  static const _kReminderMinutes = 'reminder_minutes';
  static const _kBreathAura = 'breath_aura';
  static const _kPaceCorrection = 'pace_correction';

  final SharedPreferences _prefs;
  SettingsRepository(this._prefs);

  int get target => _prefs.getInt(_kTarget) ?? defaultTarget;

  Future<void> setTarget(int value) {
    if (value <= 0 || value > maxTarget) {
      throw ArgumentError('Maqsad noto\'g\'ri');
    }
    return _prefs.setInt(_kTarget, value);
  }

  /// Reminders are disabled by default.
  bool get reminderEnabled => _prefs.getBool(_kReminderEnabled) ?? false;
  Future<void> setReminderEnabled(bool v) =>
      _prefs.setBool(_kReminderEnabled, v);

  /// Minutes after local midnight. Defaults to 20:00.
  int get reminderMinutes => _prefs.getInt(_kReminderMinutes) ?? 20 * 60;
  Future<void> setReminderMinutes(int v) =>
      _prefs.setInt(_kReminderMinutes, v.clamp(0, 24 * 60 - 1));

  bool get breathAura => _prefs.getBool(_kBreathAura) ?? true;
  Future<void> setBreathAura(bool v) => _prefs.setBool(_kBreathAura, v);

  /// Attention correction applied to calibration (0.70–1.00).
  double get paceCorrection =>
      (_prefs.getDouble(_kPaceCorrection) ?? PaceCalculator.defaultCorrection)
          .clamp(PaceCalculator.minCorrection, PaceCalculator.maxCorrection)
          .toDouble();
  Future<void> setPaceCorrection(double v) => _prefs.setDouble(
      _kPaceCorrection,
      v.clamp(PaceCalculator.minCorrection, PaceCalculator.maxCorrection).toDouble());

  Future<void> reset() async {
    for (final k in [_kTarget, _kReminderEnabled, _kReminderMinutes, _kBreathAura, _kPaceCorrection]) {
      await _prefs.remove(k);
    }
  }
}
