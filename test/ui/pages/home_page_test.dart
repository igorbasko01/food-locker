import 'package:drift/native.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:food_locker/core/units.dart';
import 'package:food_locker/features/bite/data/bite_database.dart';
import 'package:food_locker/features/bite/data/bite_manager.dart';
import 'package:food_locker/features/bite/data/drift_bite_repository.dart';
import 'package:food_locker/features/settings/data/settings_manager.dart';
import 'package:food_locker/features/weight/data/weight.dart';
import 'package:food_locker/features/weight/data/weight_manager.dart';
import 'package:food_locker/ui/pages/home_page.dart';
import 'package:food_locker/ui/theme.dart';
import 'package:food_locker/ui/widgets/add_weight_dialog.dart';
import 'package:food_locker/ui/widgets/bite_counter.dart';
import 'package:food_locker/ui/widgets/weekly_change_heatmap.dart';
import 'package:provider/provider.dart';
import '../../helpers/test_repositories.dart';

void main() {
  final now = DateTime.now();
  final today = DateTime(now.year, now.month, now.day);
  DateTime daysAgo(int days) =>
      DateTime(today.year, today.month, today.day - days);

  late BiteDatabase db;

  setUp(() => db = BiteDatabase.forTesting(NativeDatabase.memory()));
  tearDown(() => db.close());

  Future<BiteManager> pumpPage(
    WidgetTester tester,
    WeightManager manager, {
    Size size = const Size(412, 870),
  }) async {
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final settingsRepository = await createTestSettingsRepository();
    final biteManager = BiteManager(DriftBiteRepository(db));
    await biteManager.initialize();
    addTearDown(biteManager.dispose);

    await tester.pumpWidget(
      MaterialApp(
        theme: appTheme,
        home: MultiProvider(
          providers: [
            ChangeNotifierProvider<WeightManager>.value(value: manager),
            ChangeNotifierProvider<BiteManager>.value(value: biteManager),
            ChangeNotifierProvider<SettingsManager>(
              create: (_) => SettingsManager(settingsRepository),
            ),
          ],
          child: const HomePage(),
        ),
      ),
    );
    await tester.pumpAndSettle();
    return biteManager;
  }

  testWidgets('holds the heatmap, the weight button and the bite counter', (
    tester,
  ) async {
    final manager = WeightManager(await openTestWeightRepository());

    await pumpPage(tester, manager);

    expect(find.byType(WeeklyChangeHeatmap), findsOneWidget);
    expect(find.text('Log Weight'), findsOneWidget);
    expect(find.byType(BiteCounter), findsOneWidget);
    // The order top to bottom: heatmap, weight, bites.
    final heatmapY = tester.getTopLeft(find.byType(WeeklyChangeHeatmap)).dy;
    final weightY = tester.getTopLeft(find.text('Log Weight')).dy;
    final bitesY = tester.getTopLeft(find.text("Today's Bites")).dy;
    expect(heatmapY, lessThan(weightY));
    expect(weightY, lessThan(bitesY));
  });

  testWidgets('fits a typical phone without scrolling', (tester) async {
    final manager = WeightManager(await openTestWeightRepository());

    await pumpPage(tester, manager, size: const Size(412, 700));

    final position = tester
        .state<ScrollableState>(find.byType(Scrollable))
        .position;
    expect(position.maxScrollExtent, 0);
  });

  testWidgets('a short screen scrolls rather than overflowing', (tester) async {
    final manager = WeightManager(await openTestWeightRepository());

    await pumpPage(tester, manager, size: const Size(360, 480));

    expect(tester.takeException(), isNull);
    final position = tester
        .state<ScrollableState>(find.byType(Scrollable))
        .position;
    expect(position.maxScrollExtent, greaterThan(0));
  });

  testWidgets('logs today\'s weight through the dialog', (tester) async {
    final manager = WeightManager(await openTestWeightRepository());
    await pumpPage(tester, manager, size: _dialogSize);

    await tester.tap(find.text('Log Weight'));
    await tester.pumpAndSettle();
    expect(find.byType(AddWeightDialog), findsOneWidget);
    await tester.enterText(find.byType(TextField), '72.5');
    await tester.tap(find.text('Save'));
    await tester.pumpAndSettle();

    expect(
      manager.getWeightForDate(today)?.weight.value(MeasurementSystem.metric),
      72.5,
    );
    expect(find.text('Log Weight'), findsNothing);
    expect(find.text("Today's weight logged · Edit"), findsOneWidget);
  });

  testWidgets('once logged, the button edits today\'s entry', (tester) async {
    final manager = WeightManager(await openTestWeightRepository());
    await manager.addWeight(today, Weight(72.0, MeasurementSystem.metric));
    await pumpPage(tester, manager, size: _dialogSize);

    // The weight itself stays off Home.
    expect(find.textContaining('72'), findsNothing);

    await tester.tap(find.text("Today's weight logged · Edit"));
    await tester.pumpAndSettle();
    expect(find.text('Edit Weight'), findsOneWidget);
    await tester.enterText(find.byType(TextField), '71.4');
    await tester.tap(find.text('Save'));
    await tester.pumpAndSettle();

    expect(
      manager.getWeightForDate(today)?.weight.value(MeasurementSystem.metric),
      71.4,
    );
  });

  testWidgets('deleting today\'s entry brings back the log button', (
    tester,
  ) async {
    final manager = WeightManager(await openTestWeightRepository());
    await manager.addWeight(today, Weight(72.0, MeasurementSystem.metric));
    await pumpPage(tester, manager, size: _dialogSize);

    await tester.tap(find.text("Today's weight logged · Edit"));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Delete'));
    await tester.pumpAndSettle();

    expect(manager.getWeightForDate(today), isNull);
    expect(find.text('Log Weight'), findsOneWidget);
  });

  testWidgets('yesterday\'s weigh-in leaves today unlogged', (tester) async {
    final manager = WeightManager(await openTestWeightRepository());
    await manager.addWeight(daysAgo(1), Weight(72.0, MeasurementSystem.metric));

    await pumpPage(tester, manager);

    expect(find.text('Log Weight'), findsOneWidget);
  });

  testWidgets('tapping the bite button counts a bite', (tester) async {
    final manager = WeightManager(await openTestWeightRepository());
    final biteManager = await pumpPage(tester, manager);

    await tester.tap(find.byIcon(Icons.restaurant_rounded));
    await tester.pump();
    await tester.pump();

    expect(biteManager.todayCount, 1);
    expect(find.text('1'), findsOneWidget);
  });

  testWidgets('a grid with colour hides the onboarding hint', (tester) async {
    final manager = WeightManager(await openTestWeightRepository());
    // Four weeks of daily weigh-ins, so a week and its predecessor are both
    // logged whatever weekday the test runs on.
    for (var day = 0; day < 28; day++) {
      await manager.addWeight(
        daysAgo(day),
        Weight(70.0 + day, MeasurementSystem.metric),
      );
    }

    await pumpPage(tester, manager);

    expect(find.textContaining('Weigh in regularly'), findsNothing);
  });

  testWidgets('a grid with nothing coloured yet says what fills it', (
    tester,
  ) async {
    final manager = WeightManager(await openTestWeightRepository());
    await manager.addWeight(today, Weight(72.0, MeasurementSystem.metric));

    await pumpPage(tester, manager);

    expect(find.textContaining('Weigh in regularly'), findsOneWidget);
  });
}

/// Wide enough for the weight dialog's date row in the test font.
const _dialogSize = Size(800, 1000);
