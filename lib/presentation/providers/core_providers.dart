import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../core/utils/date_key.dart';
import '../../data/backup/backup_service.dart';
import '../../data/database/app_database.dart';
import '../../data/repositories/active_session_repository.dart';
import '../../data/repositories/calibration_repository.dart';
import '../../data/repositories/session_repository.dart';
import '../../data/repositories/settings_repository.dart';
import '../../services/notification_service.dart';

/// Overridden in `main()` once the database is open.
final appDatabaseProvider = Provider<AppDatabase>(
  (ref) => throw UnimplementedError('appDatabaseProvider overridden in main'),
);

/// Overridden in `main()`.
final sharedPreferencesProvider = Provider<SharedPreferences>(
  (ref) => throw UnimplementedError('sharedPreferencesProvider overridden'),
);

/// Injectable clock so time-dependent logic is testable.
final clockProvider = Provider<DateTime Function()>((ref) => DateTime.now);

final sessionRepositoryProvider = Provider<SessionRepository>(
    (ref) => SessionRepository(ref.watch(appDatabaseProvider).db));

final calibrationRepositoryProvider = Provider<CalibrationRepository>(
    (ref) => CalibrationRepository(ref.watch(appDatabaseProvider).db));

final activeSessionRepositoryProvider = Provider<ActiveSessionRepository>(
    (ref) => ActiveSessionRepository(ref.watch(appDatabaseProvider).db));

final settingsRepositoryProvider = Provider<SettingsRepository>(
    (ref) => SettingsRepository(ref.watch(sharedPreferencesProvider)));

final backupServiceProvider = Provider<BackupService>((ref) => BackupService(
    ref.watch(appDatabaseProvider).db, ref.watch(settingsRepositoryProvider)));

final notificationServiceProvider =
    Provider<NotificationService>((ref) => NotificationService());

/// The current local day; updates itself shortly after midnight.
final todayProvider = NotifierProvider<TodayNotifier, DateKey>(TodayNotifier.new);

class TodayNotifier extends Notifier<DateKey> {
  @override
  DateKey build() {
    final clock = ref.watch(clockProvider);
    final timer = Timer.periodic(const Duration(seconds: 30), (_) {
      final d = DateKey.fromDateTime(clock());
      if (d != state) state = d;
    });
    ref.onDispose(timer.cancel);
    return DateKey.fromDateTime(clock());
  }

  /// Re-reads the clock (e.g. when the app returns to the foreground).
  void refresh() {
    final d = DateKey.fromDateTime(ref.read(clockProvider)());
    if (d != state) state = d;
  }
}

/// Emits every second while watched. Only drives repainting; all values are
/// computed from stored timestamps.
final tickerProvider = StreamProvider.autoDispose<DateTime>((ref) {
  final clock = ref.watch(clockProvider);
  return Stream<DateTime>.periodic(const Duration(seconds: 1), (_) => clock());
});
