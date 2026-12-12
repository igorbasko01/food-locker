import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:food_locker/core/units.dart';
import 'package:food_locker/features/weight/data/weekly_weight_change.dart';
import 'package:food_locker/features/weight/data/weight.dart';
import 'package:food_locker/features/weight/data/weight_analytics.dart';
import 'package:food_locker/ui/widgets/dashed_outline.dart';
import 'package:food_locker/ui/widgets/weekly_change_color.dart';
import 'package:food_locker/ui/widgets/weekly_change_heatmap.dart';
import 'package:food_locker/ui/widgets/weekly_change_summary.dart';

void main() {
  /// The week [index] grids back from the 9th of August, moving [delta]
  /// against the week before it.
  WeeklyWeightChange week(int index, {double? delta}) {
    final start = DateTime(2026, 8, 9 - 7 * index);
    if (delta == null) return WeeklyWeightChange(weekStart: start);
    return WeeklyWeightChange(
      weekStart: start,
      entries: [WeightEntry(date: start, weight: Weight(80.0 + delta, MeasurementSystem.metric))],
      previousEntries: [
        WeightEntry(
          date: DateTime(start.year, start.month, start.day - 7),
          weight: Weight(80.0, MeasurementSystem.metric),
        ),
      ],
    );
  }

  List<WeeklyWeightChange> emptyYear() =>
      [for (var i = 51; i >= 0; i--) week(i)];

  Future<void> pump(
    WidgetTester tester,
    List<WeeklyWeightChange> weeks, {
    MeasurementSystem system = MeasurementSystem.metric,
    bool showNotStarted = false,
  }) => tester.pumpWidget(
    MaterialApp(
      home: Scaffold(
        body: WeeklyChangeHeatmap(
          weeks: weeks,
          system: system,
          showNotStarted: showNotStarted,
        ),
      ),
    ),
  );

  // Nothing inside the heatmap but a cell decorates a box, so these are the
  // cells, in row-major order.
  Finder cells() => find.descendant(
    of: find.byType(WeeklyChangeHeatmap),
    matching: find.byType(DecoratedBox),
  );

  List<Color?> cellColors(WidgetTester tester) => tester
      .widgetList<DecoratedBox>(cells())
      .map((box) => (box.decoration as BoxDecoration).color)
      .toList();

  String readoutFor(WeeklyWeightChange? week) =>
      weeklyChangeSummary(week).join('\n');

  testWidgets('draws 52 cells in 4 rows of 13', (tester) async {
    await pump(tester, emptyYear());

    expect(
      find.descendant(
        of: find.byType(WeeklyChangeHeatmap),
        matching: find.byType(Row),
      ),
      findsNWidgets(WeeklyChangeHeatmap.rows),
    );
    expect(cellColors(tester), hasLength(52));
    // The grid must hold exactly the weeks analytics supplies: the list is
    // oldest-first, so a grid too small would silently drop the newest weeks.
    expect(
      WeeklyChangeHeatmap.rows * WeeklyChangeHeatmap.columns,
      WeightAnalytics.heatmapWeeks,
    );
  });

  testWidgets('a week with nothing to compare is drawn as no data', (
    tester,
  ) async {
    await pump(tester, emptyYear());

    expect(
      cellColors(tester).every((color) => color == weeklyChangeNoDataColor),
      isTrue,
    );
  });

  testWidgets('a gain and a loss of equal size get different colours', (
    tester,
  ) async {
    final weeks = emptyYear();
    weeks[0] = week(51, delta: 1.5);
    weeks[1] = week(50, delta: -1.5);

    await pump(tester, weeks);
    final colors = cellColors(tester);

    expect(colors[0], isNot(colors[1]));
    expect(colors[0], isNot(weeklyChangeNoDataColor));
    expect(colors[1], isNot(weeklyChangeNoDataColor));
  });

  testWidgets('a bigger change is drawn darker', (tester) async {
    final weeks = emptyYear();
    weeks[0] = week(51, delta: -0.1);
    weeks[1] = week(50, delta: -1.5);

    await pump(tester, weeks);
    final colors = cellColors(tester);

    expect(colors[1]!.computeLuminance(), lessThan(colors[0]!.computeLuminance()));
  });

  testWidgets('the current week takes the last cell', (tester) async {
    final weeks = emptyYear();
    weeks[51] = week(0, delta: 2.0);

    await pump(tester, weeks);
    final colors = cellColors(tester);

    expect(colors.last, isNot(weeklyChangeNoDataColor));
    expect(
      colors.take(51).every((color) => color == weeklyChangeNoDataColor),
      isTrue,
    );
  });

  Finder dottedCells() => find.byWidgetPredicate(
    (w) =>
        w is CustomPaint &&
        w.foregroundPainter is DashedOutlinePainter &&
        (w.foregroundPainter as DashedOutlinePainter).color ==
            weeklyChangeNotStartedColor,
  );

  testWidgets('weeks before the first weigh-in are drawn as not started', (
    tester,
  ) async {
    final weeks = emptyYear();
    weeks[10] = week(41, delta: -0.5);

    await pump(tester, weeks, showNotStarted: true);
    final colors = cellColors(tester);

    expect(colors.take(10).every((c) => c == Colors.transparent), isTrue);
    expect(colors[10], isNot(weeklyChangeNoDataColor));
    expect(
      colors.skip(11).every((c) => c == weeklyChangeNoDataColor),
      isTrue,
    );
    expect(dottedCells(), findsNWidgets(10));
  });

  testWidgets('a log older than the grid leaves nothing not started', (
    tester,
  ) async {
    final weeks = emptyYear();
    // The oldest cell is measured against a logged week before the grid.
    weeks[0] = week(51, delta: -0.5);

    await pump(tester, weeks, showNotStarted: true);

    expect(dottedCells(), findsNothing);
  });

  testWidgets('with nothing logged every week but the current one is dotted', (
    tester,
  ) async {
    await pump(tester, emptyYear(), showNotStarted: true);

    // The current week is dashed in the primary colour instead.
    expect(dottedCells(), findsNWidgets(51));
  });

  testWidgets('without showNotStarted empty weeks stay grey', (tester) async {
    await pump(tester, emptyYear());

    expect(dottedCells(), findsNothing);
  });

  testWidgets('the current week with a figure is outlined solid', (
    tester,
  ) async {
    final weeks = emptyYear();
    weeks[51] = week(0, delta: -0.5);

    await pump(tester, weeks);
    final borders = tester
        .widgetList<DecoratedBox>(cells())
        .map((box) => (box.decoration as BoxDecoration).border)
        .toList();

    expect(borders.last, isNotNull);
    expect(borders.take(51).every((border) => border == null), isTrue);
  });

  testWidgets('an empty current week is outlined dashed', (tester) async {
    await pump(tester, emptyYear());

    final dashed = find.byWidgetPredicate(
      (w) =>
          w is CustomPaint &&
          w.foregroundPainter is DashedOutlinePainter &&
          (w.foregroundPainter as DashedOutlinePainter).dash > 0,
    );
    expect(dashed, findsOneWidget);
  });

  testWidgets('a short list leaves the trailing cells as no data', (
    tester,
  ) async {
    await pump(tester, [week(51, delta: -1.0)]);
    final colors = cellColors(tester);

    expect(colors, hasLength(52));
    expect(colors.first, isNot(weeklyChangeNoDataColor));
    expect(
      colors.skip(1).every((color) => color == weeklyChangeNoDataColor),
      isTrue,
    );
  });

  testWidgets('the same week reads stronger on a quieter grid', (
    tester,
  ) async {
    final quiet = emptyYear();
    final dramatic = emptyYear();
    for (var i = 0; i < 10; i++) {
      quiet[i] = week(51 - i, delta: -1.0);
      dramatic[i] = week(51 - i, delta: -8.0);
    }
    quiet[10] = week(41, delta: -0.9);
    dramatic[10] = week(41, delta: -0.9);

    await pump(tester, quiet);
    final onQuiet = cellColors(tester)[10]!;
    await pump(tester, dramatic);
    final onDramatic = cellColors(tester)[10]!;

    expect(onQuiet.computeLuminance(), lessThan(onDramatic.computeLuminance()));
  });

  group('cell readout', () {
    // A week that gained on the one before it.
    final gainingWeek = WeeklyWeightChange(
      weekStart: DateTime(2026, 3, 8),
      entries: [WeightEntry(date: DateTime(2026, 3, 10), weight: Weight(83.0, MeasurementSystem.metric))],
      previousEntries: [WeightEntry(date: DateTime(2026, 3, 3), weight: Weight(82.4, MeasurementSystem.metric))],
    );
    final losingWeek = WeeklyWeightChange(
      weekStart: DateTime(2026, 3, 15),
      entries: [WeightEntry(date: DateTime(2026, 3, 16), weight: Weight(81.8, MeasurementSystem.metric))],
      previousEntries: [WeightEntry(date: DateTime(2026, 3, 9), weight: Weight(83.0, MeasurementSystem.metric))],
    );

    List<WeeklyWeightChange> yearOpeningWith(List<WeeklyWeightChange> first) =>
        [...first, ...emptyYear().skip(first.length)];

    testWidgets('holding a cell names its week and the means behind it', (
      tester,
    ) async {
      await pump(tester, yearOpeningWith([gainingWeek]));

      final gesture = await tester.startGesture(
        tester.getCenter(cells().first),
      );
      await tester.pump();

      expect(find.text(readoutFor(gainingWeek)), findsOneWidget);

      await gesture.up();
      await tester.pumpAndSettle();

      expect(find.text(readoutFor(gainingWeek)), findsNothing);
    });

    testWidgets('dragging carries the readout to the next cell', (
      tester,
    ) async {
      await pump(tester, yearOpeningWith([gainingWeek, losingWeek]));

      final gesture = await tester.startGesture(
        tester.getCenter(cells().first),
      );
      await tester.pump();
      await gesture.moveTo(tester.getCenter(cells().at(1)));
      await tester.pump();

      expect(find.text(readoutFor(losingWeek)), findsOneWidget);
      expect(find.text(readoutFor(gainingWeek)), findsNothing);

      await gesture.up();
      await tester.pumpAndSettle();
    });

    testWidgets('dragging off the grid ends the readout', (tester) async {
      await pump(tester, yearOpeningWith([gainingWeek]));

      final gesture = await tester.startGesture(
        tester.getCenter(cells().first),
      );
      await tester.pump();
      expect(find.text(readoutFor(gainingWeek)), findsOneWidget);

      await gesture.moveTo(const Offset(400, 560));
      await tester.pump();

      expect(find.text(readoutFor(gainingWeek)), findsNothing);

      await gesture.up();
      await tester.pumpAndSettle();
    });

    testWidgets('a blank week says so rather than staying silent', (
      tester,
    ) async {
      await pump(tester, emptyYear());

      final gesture = await tester.startGesture(
        tester.getCenter(cells().first),
      );
      await tester.pump();

      expect(find.textContaining('No weigh-ins logged'), findsOneWidget);

      await gesture.up();
      await tester.pumpAndSettle();
    });

    testWidgets('a cell past the end of the list reads as no data', (
      tester,
    ) async {
      await pump(tester, [gainingWeek]);

      final gesture = await tester.startGesture(tester.getCenter(cells().at(1)));
      await tester.pump();

      expect(find.text(readoutFor(null)), findsOneWidget);

      await gesture.up();
      await tester.pumpAndSettle();
    });

    testWidgets('the readout opens clear of the finger holding the cell', (
      tester,
    ) async {
      // A cell in the last row, so there is room above it to open into.
      final weeks = emptyYear();
      weeks[51] = week(0, delta: 0.6);
      await pump(tester, weeks);

      final cell = tester.getRect(cells().at(51));
      final gesture = await tester.startGesture(cell.center);
      await tester.pump();

      expect(
        tester.getRect(find.text(readoutFor(weeks[51]))).bottom,
        lessThan(cell.top),
      );

      await gesture.up();
      await tester.pumpAndSettle();
    });

    testWidgets('each cell is readable without holding it', (tester) async {
      final handle = tester.ensureSemantics();
      await pump(tester, yearOpeningWith([gainingWeek]));

      expect(
        find.bySemanticsLabel(weeklyChangeSummary(gainingWeek).join('. ')),
        findsOneWidget,
      );

      handle.dispose();
    });
  });
}
