import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:istigfar_tracker/data/database/app_database.dart';
import 'package:istigfar_tracker/main.dart';
import 'package:istigfar_tracker/presentation/providers/core_providers.dart';
import 'package:istigfar_tracker/presentation/providers/data_providers.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

/// Tap-to-count calibration: first tap starts the clock, taps are counted,
/// the measurement ends on time and is saved with the right pace.
void main() {
  sqfliteFfiInit();

  testWidgets('tap counting calibration end to end', (tester) async {
    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 2.75;
    addTearDown(tester.view.reset);
    SharedPreferences.setMockInitialValues({});

    var now = DateTime(2026, 11, 28, 9);
    late ProviderContainer container;
    late AppDatabase db;
    await tester.runAsync(() async {
      db = await AppDatabase.open(
          factory: databaseFactoryFfi, path: inMemoryDatabasePath);
      container = ProviderContainer(overrides: [
        appDatabaseProvider.overrideWithValue(db),
        sharedPreferencesProvider
            .overrideWithValue(await SharedPreferences.getInstance()),
        clockProvider.overrideWithValue(() => now),
      ]);
      await container.read(calibrationProvider.future);
      await container.read(sessionsProvider.future);
      await container.read(activeSessionProvider.future);
    });

    await tester.pumpWidget(UncontrolledProviderScope(
        container: container, child: const IstigfarApp()));
    await tester.pump();
    await tester.tap(find.text('Kalibrlash').last);
    await tester.pump(const Duration(milliseconds: 300));
    await tester.tap(find.text('Yangi o\'lchov'));
    await tester.pumpAndSettle();
    expect(find.text('Tabiiy maromingizni aniqlang'), findsOneWidget);
    expect(find.text('Tayyor'), findsOneWidget);

    // 55 taps over one minute; the first tap starts the timer.
    final pad = find.text('ASTAG\'FIRULLOH');
    Scrollable.ensureVisible(tester.element(pad), alignment: 0.5);
    await tester.pumpAndSettle();
    for (var i = 0; i < 55; i++) {
      await tester.tap(pad);
      now = now.add(const Duration(milliseconds: 1000));
      await tester.pump(const Duration(milliseconds: 10));
      if (i == 0) {
        // The pad scrolls to the centre after the first tap.
        await tester.pump(const Duration(milliseconds: 400));
        await tester.pump(const Duration(milliseconds: 400));
      }
    }
    expect(find.text('55'), findsOneWidget);
    expect(find.text('O\'lchov jarayonida'), findsOneWidget);

    // Time runs out; extra taps are ignored.
    now = now.add(const Duration(seconds: 10));
    await tester.pump(const Duration(milliseconds: 250));
    expect(find.text('Yakunlandi'), findsOneWidget);
    await tester.tap(pad, warnIfMissed: false);
    await tester.pump();
    expect(find.text('55'), findsOneWidget);

    await tester.runAsync(() async {
      await tester.tap(find.text('Saqlash'));
      await Future<void>.delayed(const Duration(milliseconds: 200));
    });
    await tester.pumpAndSettle();

    final m = container.read(calibrationProvider).value!.measurements.single;
    expect(m.count, 55);
    expect(m.durationSeconds, 60);
    // Default 87% attention correction is applied to the estimate pace.
    expect(container.read(effectivePaceProvider)!.pace, closeTo(47.85, 0.01));
    expect(find.text('HISOBDAGI TEZLIK'), findsOneWidget);
    expect(tester.takeException(), isNull);

    await tester.pumpWidget(const SizedBox());
    container.dispose();
    await tester.runAsync(db.close);
  });
}
