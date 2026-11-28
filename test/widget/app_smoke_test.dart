import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:istigfar_tracker/data/database/app_database.dart';
import 'package:istigfar_tracker/main.dart';
import 'package:istigfar_tracker/presentation/providers/core_providers.dart';
import 'package:istigfar_tracker/presentation/providers/data_providers.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

/// Renders every main screen with real data to catch layout errors.
void main() {
  sqfliteFfiInit();

  testWidgets('all tabs render with data, in Uzbek', (tester) async {
    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 2.75;
    addTearDown(tester.view.reset);

    SharedPreferences.setMockInitialValues({});
    late ProviderContainer container;
    late AppDatabase db;

    await tester.runAsync(() async {
      db = await AppDatabase.open(
          factory: databaseFactoryFfi, path: inMemoryDatabasePath);
      container = ProviderContainer(overrides: [
        appDatabaseProvider.overrideWithValue(db),
        sharedPreferencesProvider
            .overrideWithValue(await SharedPreferences.getInstance()),
      ]);
      await container.read(calibrationProvider.future);
      await container.read(calibrationProvider.notifier).add(
          durationSeconds: 60, count: 44, measuredAt: DateTime.now());
      final today = container.read(todayProvider);
      final sessions = container.read(sessionsProvider.notifier);
      await container.read(sessionsProvider.future);
      await sessions.addManual(
          id: 'a', date: today, durationSeconds: 720, useEstimate: true);
      await sessions.addManual(
          id: 'b',
          date: today.previous,
          durationSeconds: 600,
          exactCount: 2250,
          useEstimate: false);
      await container.read(activeSessionProvider.future);
    });

    await tester.pumpWidget(UncontrolledProviderScope(
      container: container,
      child: const IstigfarApp(),
    ));
    await tester.pump(const Duration(seconds: 1));

    await tester.scrollUntilVisible(find.text('Boshlash'), 300);
    expect(find.text('Boshlash'), findsOneWidget);
    await tester.scrollUntilVisible(find.text('Bugungi faoliyat'), -300);
    expect(find.text('Bugungi faoliyat'), findsOneWidget);
    expect(find.text('UMUMIY NATIJA'), findsOneWidget);
    // 12 min × (44 × 0.87) = 459 estimated + 2 250 exact.
    expect(find.text('~2\u00A0709'), findsOneWidget);

    await tester.tap(find.text('Taqvim'));
    await tester.pump(const Duration(seconds: 1));
    expect(find.text('Joriy ketma-ketlik'), findsOneWidget);
    expect(find.text('2 kun'), findsWidgets);

    await tester.tap(find.text('Kalibrlash').last);
    await tester.pump(const Duration(seconds: 1));
    expect(find.text('HISOBDAGI TEZLIK'), findsOneWidget);
    expect(find.textContaining('Dastlabki'), findsOneWidget);

    await tester.tap(find.text('Statistika'));
    await tester.pump(const Duration(seconds: 1));
    expect(find.text('Haftalik'), findsOneWidget);
    await tester.scrollUntilVisible(find.text('Aniq son jami'), 300);
    expect(find.text('Aniq son jami'), findsOneWidget);

    expect(tester.takeException(), isNull);

    await tester.pumpWidget(const SizedBox());
    container.dispose();
    await tester.runAsync(db.close);
  });
}
