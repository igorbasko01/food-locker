import 'package:flutter_test/flutter_test.dart';
import 'package:food_locker/core/units.dart';
import 'package:food_locker/features/weight/data/hive_weight_repository.dart';
import 'package:food_locker/features/weight/data/weight.dart';
import '../../helpers/test_repositories.dart';

void main() {
  group('HiveWeightRepository', () {
    late HiveWeightRepository repository;

    setUp(() async {
      repository = await openTestWeightRepository();
    });

    test('stores each weigh-in under its unpadded year-month-day key',
        () async {
      // Existing users' boxes are keyed in this format; a change orphans them.
      final box = await openTestWeightBox();
      final repository = HiveWeightRepository(box);

      await repository.saveWeight(WeightEntry(date: DateTime(2023, 5, 20, 8, 15), weight: Weight(80.0, MeasurementSystem.metric)));
      await repository.saveWeight(WeightEntry(date: DateTime(2023, 11, 3), weight: Weight(79.0, MeasurementSystem.metric)));

      expect(box.keys.toSet(), {'2023-5-20', '2023-11-3'});
    });

    test('a second save on the same day replaces the first', () async {
      await repository.saveWeight(WeightEntry(date: DateTime(2023, 5, 20, 7), weight: Weight(80.0, MeasurementSystem.metric)));
      await repository.saveWeight(WeightEntry(date: DateTime(2023, 5, 20, 21), weight: Weight(79.5, MeasurementSystem.metric)));

      expect(repository.getAllWeights(), hasLength(1));
      expect(repository.getWeightForDay(DateTime(2023, 5, 20))?.weight.value(MeasurementSystem.metric), 79.5);
    });

    test('getWeightForDay finds the weigh-in by its calendar day', () async {
      await repository.saveWeight(WeightEntry(date: DateTime(2023, 5, 20), weight: Weight(80.0, MeasurementSystem.metric)));

      expect(repository.getWeightForDay(DateTime(2023, 5, 20, 23, 59))?.weight.value(MeasurementSystem.metric), 80.0);
      expect(repository.getWeightForDay(DateTime(2023, 5, 21)), isNull);
    });

    test('deleteWeight removes only that day', () async {
      await repository.saveWeight(WeightEntry(date: DateTime(2023, 5, 20), weight: Weight(80.0, MeasurementSystem.metric)));
      await repository.saveWeight(WeightEntry(date: DateTime(2023, 5, 21), weight: Weight(79.0, MeasurementSystem.metric)));

      await repository.deleteWeight(DateTime(2023, 5, 20, 12));

      expect(repository.getAllWeights().map((w) => w.date), [DateTime(2023, 5, 21)]);
    });

    test('getWeightsInRange returns only weigh-ins inside [from, to)', () async {
      final before = DateTime(2023, 5, 9);
      final fromDay = DateTime(2023, 5, 10);
      final inside = DateTime(2023, 5, 12);
      final toDay = DateTime(2023, 5, 15);
      await repository.saveWeight(WeightEntry(date: before, weight: Weight(70.0, MeasurementSystem.metric)));
      await repository.saveWeight(WeightEntry(date: fromDay, weight: Weight(71.0, MeasurementSystem.metric)));
      await repository.saveWeight(WeightEntry(date: inside, weight: Weight(72.0, MeasurementSystem.metric)));
      await repository.saveWeight(WeightEntry(date: toDay, weight: Weight(73.0, MeasurementSystem.metric))); // exclusive

      final days = repository
          .getWeightsInRange(fromDay, toDay)
          .map((w) => w.date)
          .toSet();

      // `from` inclusive, `to` exclusive: the 10th and 12th, not the 9th or 15th.
      expect(days, {fromDay, inside});
    });

    test('getWeightsInRange normalises the bounds to their calendar day',
        () async {
      // A weigh-in stored with a time component still counts by its day: with
      // `to` at midnight of the day after, that day is inside the range.
      await repository.saveWeight(
        WeightEntry(date: DateTime(2023, 5, 12, 14, 30), weight: Weight(72.0, MeasurementSystem.metric)),
      );

      final result = repository.getWeightsInRange(
        DateTime(2023, 5, 12),
        DateTime(2023, 5, 13),
      );

      expect(result, hasLength(1));
      expect(result.single.weight.value(MeasurementSystem.metric), 72.0);
    });

    test('getWeightsInRange is empty when nothing falls in range', () async {
      await repository.saveWeight(WeightEntry(date: DateTime(2023, 5, 1), weight: Weight(70.0, MeasurementSystem.metric)));

      expect(
        repository.getWeightsInRange(DateTime(2023, 6, 1), DateTime(2023, 6, 30)),
        isEmpty,
      );
    });

    test('isEmpty tracks whether the store holds anything', () async {
      expect(repository.isEmpty, isTrue);

      await repository.saveWeight(WeightEntry(date: DateTime(2023, 5, 1), weight: Weight(70.0, MeasurementSystem.metric)));
      expect(repository.isEmpty, isFalse);

      await repository.deleteWeight(DateTime(2023, 5, 1));
      expect(repository.isEmpty, isTrue);

      await repository.saveWeight(WeightEntry(date: DateTime(2023, 5, 2), weight: Weight(71.0, MeasurementSystem.metric)));
      await repository.clear();
      expect(repository.isEmpty, isTrue);
    });
  });
}
