import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'core/theme/app_theme.dart';
import 'data/database/app_database.dart';
import 'data/repositories/settings_repository.dart';
import 'presentation/providers/core_providers.dart';
import 'presentation/screens/app_shell.dart';
import 'services/notification_service.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  SystemChrome.setSystemUIOverlayStyle(const SystemUiOverlayStyle(
    statusBarColor: Colors.transparent,
    statusBarIconBrightness: Brightness.dark,
    systemNavigationBarColor: AppColors.surface,
    systemNavigationBarIconBrightness: Brightness.dark,
  ));

  final database = await AppDatabase.open();
  final prefs = await SharedPreferences.getInstance();
  final notifications = NotificationService();

  // Re-schedule an enabled reminder so it follows timezone changes.
  final settings = SettingsRepository(prefs);
  if (settings.reminderEnabled) {
    notifications
        .scheduleDaily(settings.reminderMinutes)
        .catchError((Object _) {});
  }

  runApp(ProviderScope(
    overrides: [
      appDatabaseProvider.overrideWithValue(database),
      sharedPreferencesProvider.overrideWithValue(prefs),
      notificationServiceProvider.overrideWithValue(notifications),
    ],
    child: const IstigfarApp(),
  ));
}

class IstigfarApp extends StatelessWidget {
  const IstigfarApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Istig\'for',
      debugShowCheckedModeBanner: false,
      theme: buildAppTheme(),
      locale: const Locale('uz'),
      supportedLocales: const [Locale('uz')],
      localizationsDelegates: GlobalMaterialLocalizations.delegates,
      home: const AppShell(),
    );
  }
}
