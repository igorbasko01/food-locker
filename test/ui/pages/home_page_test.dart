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
import 'package:food_locker/ui/widgets/weekly_change_legend.dart';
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
    expect(find.text('Log weight'), findsOneWidget);
    expect(find.byType(WeeklyChangeLegend), findsOneWidget);
    expect(find.byType(BiteCounter), findsOneWidget);
    // The order top to bottom: the header with the weight button, the
    // heatmap, the bites.
    final weightY = tester.getTopLeft(find.text('Log weight')).dy;
    final heatmapY = tester.getTopLeft(find.byType(WeeklyChangeHeatmap)).dy;
    final bitesY = tester.getTopLeft(find.text('bites today')).dy;
    expect(weightY, lessThan(heatmapY));
    expect(heatmapY, lessThan(bitesY));
    // The button shares its row with the title it reports for.
    expect(
      tester.getCenter(find.text('Weekly change')).dy,
      closeTo(tester.getCenter(find.text('Log weight')).dy, 1),
    );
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

    await tester.tap(find.text('Log weight'));
    await tester.pumpAndSettle();
    expect(find.byType(AddWeightDialog), findsOneWidget);
    await tester.enterText(find.byType(TextField), '72.5');
    await tester.tap(find.text('Save'));
    await tester.pumpAndSettle();

    expect(
      manager.getWeightForDate(today)?.weight.value(MeasurementSystem.metric),
      72.5,
    );
    expect(find.text('Log weight'), findsNothing);
    // The first weigh-in has no week before it to measure against.
    expect(find.text('Weighed · Edit'), findsOneWidget);
  });

  testWidgets('once logged, the button edits today\'s entry', (tester) async {
    final manager = WeightManager(await openTestWeightRepository());
    await manager.addWeight(today, Weight(72.0, MeasurementSystem.metric));
    await pumpPage(tester, manager, size: _dialogSize);

    // The weight itself stays off Home.
    expect(find.textContaining('72'), findsNothing);

    await tester.tap(find.text('Weighed · Edit'));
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

    await tester.tap(find.text('Weighed · Edit'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Delete'));
    await tester.pumpAndSettle();

    expect(manager.getWeightForDate(today), isNull);
    expect(find.text('Log weight'), findsOneWidget);
  });

  testWidgets('yesterday\'s weigh-in leaves today unlogged', (tester) async {
    final manager = WeightManager(await openTestWeightRepository());
    await manager.addWeight(daysAgo(1), Weight(72.0, MeasurementSystem.metric));

    await pumpPage(tester, manager);

    expect(find.text('Log weight'), findsOneWidget);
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

    expect(find.text(_fillsIn), findsNothing);
  });

  testWidgets('a grid with nothing coloured yet says what fills it', (
    tester,
  ) async {
    final manager = WeightManager(await openTestWeightRepository());
    await manager.addWeight(today, Weight(72.0, MeasurementSystem.metric));

    await pumpPage(tester, manager);

    expect(find.text(_fillsIn), findsOneWidget);
  });

  testWidgets('a weigh-in a week ago puts this week\'s loss in the button', (
    tester,
  ) async {
    final manager = WeightManager(await openTestWeightRepository());
    // Seven days back is always the previous week, whatever today is.
    await manager.addWeight(daysAgo(7), Weight(73.0, MeasurementSystem.metric));
    await manager.addWeight(today, Weight(72.0, MeasurementSystem.metric));

    await pumpPage(tester, manager);

    expect(find.text('1.00 kg'), findsOneWidget);
    expect(find.byIcon(Icons.arrow_downward_rounded), findsOneWidget);
    expect(find.text('Edit'), findsOneWidget);
  });

  testWidgets('a gain this week points up', (tester) async {
    final manager = WeightManager(await openTestWeightRepository());
    await manager.addWeight(daysAgo(7), Weight(73.0, MeasurementSystem.metric));
    await manager.addWeight(today, Weight(73.5, MeasurementSystem.metric));

    await pumpPage(tester, manager);

    expect(find.text('0.50 kg'), findsOneWidget);
    expect(find.byIcon(Icons.arrow_upward_rounded), findsOneWidget);
  });

  testWidgets('the button speaks its change and its action', (tester) async {
    final handle = tester.ensureSemantics();
    final manager = WeightManager(await openTestWeightRepository());
    await manager.addWeight(daysAgo(7), Weight(73.0, MeasurementSystem.metric));
    await manager.addWeight(today, Weight(72.0, MeasurementSystem.metric));

    await pumpPage(tester, manager);

    expect(
      find.bySemanticsLabel(
        "Today's weight logged. This week down 1.00 kg. Edit",
      ),
      findsOneWidget,
    );
    handle.dispose();
  });

  group('TodayWeightButton before today\'s weigh-in', () {
    Future<void> pumpButton(WidgetTester tester, WeightChange? thisWeek) async {
      final settingsRepository = await createTestSettingsRepository();
      final manager = WeightManager(await openTestWeightRepository());
      await tester.pumpWidget(
        MaterialApp(
          theme: appTheme,
          home: MultiProvider(
            providers: [
              ChangeNotifierProvider<WeightManager>.value(value: manager),
              ChangeNotifierProvider<SettingsManager>(
                create: (_) => SettingsManager(settingsRepository),
              ),
            ],
            child: Scaffold(
              body: Center(child: TodayWeightButton(thisWeek: thisWeek)),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
    }

    testWidgets('carries the week so far beside the log action', (
      tester,
    ) async {
      await pumpButton(
        tester,
        WeightChange(-0.4, MeasurementSystem.metric),
      );

      expect(find.text('0.40 kg'), findsOneWidget);
      expect(find.text('Log'), findsOneWidget);
    });

    testWidgets('is a plain log button with no change to show', (
      tester,
    ) async {
      await pumpButton(tester, null);

      expect(find.text('Log weight'), findsOneWidget);
      expect(find.textContaining('kg'), findsNothing);
    });

    testWidgets('a change that rounds to zero has no arrow', (tester) async {
      await pumpButton(
        tester,
        WeightChange(0.001, MeasurementSystem.metric),
      );

      expect(find.text('0.00 kg'), findsOneWidget);
      expect(find.byIcon(Icons.arrow_upward_rounded), findsNothing);
      expect(find.byIcon(Icons.arrow_downward_rounded), findsNothing);
    });
  });
}

const _fillsIn = 'The grid fills in as you log your weight';

/// Wide enough for the weight dialog's date row in the test font.
const _dialogSize = Size(800, 1000);
