import 'package:flutter_test/flutter_test.dart';
import 'package:food_locker/core/units.dart';
import 'package:food_locker/features/weight/data/hive_weight_repository.dart';
import 'package:food_locker/features/weight/data/weight.dart';
import 'package:food_locker/features/weight/data/weight_queries.dart';
import '../../helpers/test_repositories.dart';

void main() {
  group('WeightQueries', () {
    late HiveWeightRepository repository;

    setUp(() async {
      repository = await openTestWeightRepository();
    });

    test('getWeightsSince keeps the day itself and everything after it', () async {
      final since = DateTime(2023, 5, 10);
      await repository.saveWeight(WeightEntry(date: DateTime(2023, 5, 9), weight: Weight(70.0, MeasurementSystem.metric)));
      await repository.saveWeight(WeightEntry(date: since, weight: Weight(71.0, MeasurementSystem.metric)));
      // Stored with a time component, and dated past `since` — both still count.
      await repository.saveWeight(
        WeightEntry(date: DateTime(2023, 5, 12, 14, 30), weight: Weight(72.0, MeasurementSystem.metric)),
      );

      final values = repository.getWeightsSince(since).map((w) => w.weight.value(MeasurementSystem.metric)).toSet();

      expect(values, {71.0, 72.0});
    });

    test('getWeightsSince returns the weigh-ins newest first', () async {
      await repository.saveWeight(WeightEntry(date: DateTime(2023, 5, 10), weight: Weight(71.0, MeasurementSystem.metric)));
      await repository.saveWeight(WeightEntry(date: DateTime(2023, 5, 14), weight: Weight(74.0, MeasurementSystem.metric)));
      await repository.saveWeight(WeightEntry(date: DateTime(2023, 5, 12), weight: Weight(72.0, MeasurementSystem.metric)));

      final dates = repository
          .getWeightsSince(DateTime(2023, 5, 10))
          .map((w) => w.date)
          .toList();

      expect(dates, [
        DateTime(2023, 5, 14),
        DateTime(2023, 5, 12),
        DateTime(2023, 5, 10),
      ]);
    });

    test('getWeightsSince is empty when every weigh-in predates it', () async {
      await repository.saveWeight(WeightEntry(date: DateTime(2023, 5, 1), weight: Weight(70.0, MeasurementSystem.metric)));

      expect(repository.getWeightsSince(DateTime(2023, 6, 1)), isEmpty);
    });
  });
}
