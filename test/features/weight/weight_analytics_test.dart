import 'package:flutter_test/flutter_test.dart';
import 'package:food_locker/core/units.dart';
import 'package:food_locker/features/weight/data/persistent_weight_repository.dart';
import 'package:food_locker/features/weight/data/weight.dart';
import 'package:food_locker/features/weight/data/weight_analytics.dart';
import '../../helpers/test_repositories.dart';

void main() {
  late PersistentWeightRepository repository;
  late WeightAnalytics analytics;

  setUp(() async {
    repository = await openTestWeightRepository();
    analytics = WeightAnalytics(repository);
  });

  Future<void> log(DateTime date, double value) =>
      repository.saveWeight(WeightEntry(date: date, weight: Weight(value, MeasurementSystem.metric)));

  group('trendPerWeek', () {
    // The 30-day window ending here opens on 2024-01-01.
    final asOf = DateTime(2024, 1, 30);

    test('is null with nothing logged', () {
      expect(analytics.trendPerWeek(asOf: asOf), isNull);
    });

    test('is the least-squares slope, per week', () async {
      await log(DateTime(2024, 1, 1), 80.0);
      await log(DateTime(2024, 1, 8), 79.0);
      await log(DateTime(2024, 1, 15), 78.0);
      await log(DateTime(2024, 1, 22), 77.0);

      expect(analytics.trendPerWeek(asOf: asOf)?.value(MeasurementSystem.metric), closeTo(-1.0, 1e-9));
    });

    test('is unmoved by irregular spacing on the same line', () async {
      await log(DateTime(2024, 1, 1), 80.0);
      await log(DateTime(2024, 1, 2), 79.0);
      await log(DateTime(2024, 1, 21), 60.0);

      // A kilogram a day, whatever the gaps between weigh-ins.
      expect(analytics.trendPerWeek(asOf: asOf)?.value(MeasurementSystem.metric), closeTo(-7.0, 1e-9));
    });

    test('fits a line through two weigh-ins a day apart', () async {
      await log(DateTime(2024, 1, 28), 80.0);
      await log(DateTime(2024, 1, 29), 79.0);

      // A kilogram a day, read off the only two points there are.
      expect(analytics.trendPerWeek(asOf: asOf)?.value(MeasurementSystem.metric), closeTo(-7.0, 1e-9));
    });

    test('is null for a lone weigh-in, which has no slope to fit', () async {
      await log(DateTime(2024, 1, 15), 80.0);

      expect(analytics.trendPerWeek(asOf: asOf), isNull);
    });

    test('ignores weigh-ins outside the 30-day window', () async {
      await log(DateTime(2024, 1, 1), 80.0);
      await log(DateTime(2024, 1, 8), 79.0);
      await log(DateTime(2024, 1, 15), 78.0);
      // The day before the window opens, and a future-dated entry.
      await log(DateTime(2023, 12, 31), 20.0);
      await log(DateTime(2024, 2, 5), 200.0);

      expect(analytics.trendPerWeek(asOf: asOf)?.value(MeasurementSystem.metric), closeTo(-1.0, 1e-9));
    });
  });

  group('latest and lowest', () {
    test('are null with nothing logged', () {
      expect(analytics.latestEntry, isNull);
      expect(analytics.lowestEntry, isNull);
      expect(analytics.changeFromLowest, isNull);
    });

    test('report the newest weigh-in and the all-time low', () async {
      await log(DateTime(2024, 1, 1), 80.0);
      await log(DateTime(2024, 1, 8), 72.5);
      await log(DateTime(2024, 1, 15), 74.0);

      expect(analytics.latestEntry?.date, DateTime(2024, 1, 15));
      expect(analytics.lowestEntry?.weight.value(MeasurementSystem.metric), 72.5);
      expect(analytics.changeFromLowest?.value(MeasurementSystem.metric), closeTo(1.5, 1e-9));
    });

    test('date the low at the last time it was reached', () async {
      await log(DateTime(2024, 1, 1), 72.5);
      await log(DateTime(2024, 1, 8), 75.0);
      await log(DateTime(2024, 1, 15), 72.5);

      expect(analytics.lowestEntry?.date, DateTime(2024, 1, 15));
      expect(analytics.changeFromLowest?.value(MeasurementSystem.metric), 0.0);
    });

    test('read zero when the latest weigh-in is the low', () async {
      await log(DateTime(2024, 1, 1), 80.0);
      await log(DateTime(2024, 1, 15), 72.0);

      expect(analytics.changeFromLowest?.value(MeasurementSystem.metric), 0.0);
    });

    test('carry a single weigh-in on their own', () async {
      await log(DateTime(2024, 1, 15), 72.0);

      expect(analytics.latestEntry?.weight.value(MeasurementSystem.metric), 72.0);
      expect(analytics.lowestEntry?.weight.value(MeasurementSystem.metric), 72.0);
      expect(analytics.changeFromLowest?.value(MeasurementSystem.metric), 0.0);
    });

    test('leave out a weigh-in dated ahead of today', () async {
      final now = DateTime.now();
      final today = DateTime(now.year, now.month, now.day);
      await log(today, 74.0);
      await log(DateTime(today.year, today.month, today.day + 3), 60.0);

      expect(analytics.latestEntry?.weight.value(MeasurementSystem.metric), 74.0);
      expect(analytics.lowestEntry?.weight.value(MeasurementSystem.metric), 74.0);
      expect(analytics.lowestAllTime?.value(MeasurementSystem.metric), 74.0);
      expect(analytics.changeFromLowest?.value(MeasurementSystem.metric), 0.0);
    });

    test('take a weigh-in dated today', () async {
      final now = DateTime.now();
      final today = DateTime(now.year, now.month, now.day);
      await log(DateTime(today.year, today.month, today.day - 3), 80.0);
      await log(today, 74.0);

      expect(analytics.latestEntry?.weight.value(MeasurementSystem.metric), 74.0);
    });
  });

  group('firstEntry', () {
    test('is null with nothing logged', () {
      expect(analytics.firstEntry, isNull);
    });

    test('is the earliest weigh-in, whatever order they were logged in', () async {
      await log(DateTime(2024, 1, 15), 72.0);
      await log(DateTime(2024, 1, 3), 75.0);
      await log(DateTime(2024, 1, 9), 74.0);

      expect(analytics.firstEntry?.date, DateTime(2024, 1, 3));
    });
  });

  group('highest and changeFromHighest', () {
    test('are null with nothing logged', () {
      expect(analytics.highestEntry, isNull);
      expect(analytics.changeFromHighest, isNull);
    });

    test('read zero for a single weigh-in', () async {
      await log(DateTime(2024, 1, 15), 72.0);

      expect(analytics.highestEntry?.weight.value(MeasurementSystem.metric), 72.0);
      expect(analytics.changeFromHighest?.value(MeasurementSystem.metric), 0.0);
    });

    test('read zero when the latest weigh-in is the peak', () async {
      await log(DateTime(2024, 1, 1), 72.0);
      await log(DateTime(2024, 1, 15), 80.0);

      expect(analytics.highestEntry?.date, DateTime(2024, 1, 15));
      expect(analytics.changeFromHighest?.value(MeasurementSystem.metric), 0.0);
    });

    test('measure the loss since the peak', () async {
      await log(DateTime(2024, 1, 1), 78.0);
      await log(DateTime(2024, 1, 8), 82.5);
      await log(DateTime(2024, 1, 15), 76.0);

      expect(analytics.highestEntry?.date, DateTime(2024, 1, 8));
      expect(analytics.changeFromHighest?.value(MeasurementSystem.metric), closeTo(-6.5, 1e-9));
    });

    test('date the peak at the last time it was reached', () async {
      await log(DateTime(2024, 1, 1), 80.0);
      await log(DateTime(2024, 1, 8), 80.0);
      await log(DateTime(2024, 1, 15), 75.0);

      expect(analytics.highestEntry?.date, DateTime(2024, 1, 8));
    });

    test('leave out a weigh-in dated ahead of today', () async {
      final now = DateTime.now();
      final today = DateTime(now.year, now.month, now.day);
      await log(today, 74.0);
      await log(DateTime(today.year, today.month, today.day + 3), 90.0);

      expect(analytics.highestEntry?.weight.value(MeasurementSystem.metric), 74.0);
      expect(analytics.changeFromHighest?.value(MeasurementSystem.metric), 0.0);
    });

    test('display in the imperial system', () async {
      await log(DateTime(2024, 1, 1), 80.0);
      await log(DateTime(2024, 1, 15), 75.0);

      final change = analytics.changeFromHighest!;
      expect(change.value(MeasurementSystem.imperial), -11.02);
      expect(change.stringify(MeasurementSystem.imperial), '-11.02 lbs');
    });
  });
}
