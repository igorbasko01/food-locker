import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:food_locker/core/date_format.dart';
import 'package:food_locker/core/units.dart';
import 'package:food_locker/features/weight/data/weight.dart';
import 'package:food_locker/ui/theme.dart';
import 'package:food_locker/ui/widgets/add_weight_dialog.dart';

void main() {
  Future<void> pumpDialog(
    WidgetTester tester,
    DateTime initialDate, {
    MeasurementSystem system = MeasurementSystem.metric,
    Weight? initialWeight,
  }) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: appTheme,
        home: Scaffold(
          body: AddWeightDialog(
            initialDate: initialDate,
            initialWeight: initialWeight,
            system: system,
          ),
        ),
      ),
    );
  }

  /// The map the dialog pops, captured by pushing it from a route.
  Future<Map<String, dynamic>?> submit(
    WidgetTester tester, {
    required MeasurementSystem system,
    Weight? initialWeight,
    String? typed,
  }) async {
    Map<String, dynamic>? result;
    await tester.pumpWidget(
      MaterialApp(
        theme: appTheme,
        home: Builder(
          builder: (context) => Scaffold(
            body: ElevatedButton(
              onPressed: () async {
                result = await showDialog<Map<String, dynamic>>(
                  context: context,
                  builder: (_) => AddWeightDialog(
                    initialDate: DateTime(2026, 3, 8),
                    initialWeight: initialWeight,
                    system: system,
                  ),
                );
              },
              child: const Text('open'),
            ),
          ),
        ),
      ),
    );

    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();

    if (typed != null) {
      await tester.enterText(find.byType(TextField), typed);
    }
    await tester.tap(find.text('Save'));
    await tester.pumpAndSettle();

    return result;
  }

  testWidgets('the date button renders the picked date locale-aware', (
    tester,
  ) async {
    final date = DateTime(2026, 3, 8);

    await pumpDialog(tester, date);

    expect(find.text(fullDateWithWeekday(date)), findsOneWidget);
  });

  testWidgets('the field is labelled with the system being typed', (
    tester,
  ) async {
    await pumpDialog(tester, DateTime(2026, 3, 8));
    expect(find.text('Weight (kg)'), findsOneWidget);

    await pumpDialog(
      tester,
      DateTime(2026, 3, 8),
      system: MeasurementSystem.imperial,
    );
    expect(find.text('Weight (lbs)'), findsOneWidget);
  });

  testWidgets('an existing entry prefills in the preferred system', (
    tester,
  ) async {
    await pumpDialog(
      tester,
      DateTime(2026, 3, 8),
      system: MeasurementSystem.imperial,
      initialWeight: Weight(72.5748, MeasurementSystem.metric),
    );

    expect(find.text('160.00'), findsOneWidget);
  });

  testWidgets('an existing entry prefills with two decimals', (tester) async {
    await pumpDialog(tester, DateTime(2026, 3, 8), initialWeight: Weight(72.35, MeasurementSystem.metric));

    expect(find.text('72.35'), findsOneWidget);
  });

  testWidgets('a two-decimal kilogram entry is stored as typed', (
    tester,
  ) async {
    final result = await submit(
      tester,
      system: MeasurementSystem.metric,
      typed: '72.35',
    );

    expect((result!['weight'] as Weight).value(MeasurementSystem.metric), 72.35);
  });

  testWidgets('a whole-pound entry saves as kilograms', (tester) async {
    final result = await submit(
      tester,
      system: MeasurementSystem.imperial,
      typed: '160',
    );

    expect((result!['weight'] as Weight).value(MeasurementSystem.metric), closeTo(72.5748, 1e-4));
  });

  testWidgets('a one-decimal pound entry saves as kilograms', (tester) async {
    final result = await submit(
      tester,
      system: MeasurementSystem.imperial,
      typed: '159.8',
    );

    expect((result!['weight'] as Weight).value(MeasurementSystem.metric), closeTo(72.4841, 1e-4));
  });

  testWidgets('kilograms are stored as typed', (tester) async {
    final result = await submit(
      tester,
      system: MeasurementSystem.metric,
      typed: '75.5',
    );

    expect((result!['weight'] as Weight).value(MeasurementSystem.metric), 75.5);
  });

  testWidgets('saving an untouched imperial edit leaves the stored kg exact', (
    tester,
  ) async {
    const stored = 72.57432;

    final result = await submit(
      tester,
      system: MeasurementSystem.imperial,
      initialWeight: Weight(stored, MeasurementSystem.metric),
    );

    expect((result!['weight'] as Weight).value(MeasurementSystem.metric), stored);
  });

  testWidgets('a deliberate imperial edit converts the new figure', (
    tester,
  ) async {
    final result = await submit(
      tester,
      system: MeasurementSystem.imperial,
      initialWeight: Weight(72.57432, MeasurementSystem.metric),
      typed: '158.0',
    );

    expect((result!['weight'] as Weight).value(MeasurementSystem.metric), closeTo(71.6676, 1e-3));
  });

  testWidgets('a non-positive entry does not pop a value', (tester) async {
    await pumpDialog(tester, DateTime(2026, 3, 8));

    await tester.enterText(find.byType(TextField), '0');
    await tester.tap(find.text('Save'));
    await tester.pumpAndSettle();

    expect(find.text('Log Weight'), findsOneWidget);
  });
}
