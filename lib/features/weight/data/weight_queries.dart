import 'package:food_locker/features/weight/data/weight.dart';
import 'package:food_locker/features/weight/data/weight_repository.dart';

/// Reads built from [WeightRepository]'s building blocks.
extension WeightQueries on WeightRepository {
  /// Weigh-ins on or after [since]'s calendar day, newest first.
  /// Unbounded at the top, so future-dated weigh-ins are included.
  List<WeightEntry> getWeightsSince(DateTime since) {
    final sinceDay = DateTime(since.year, since.month, since.day);
    final weights = getAllWeights().where((w) {
      final day = DateTime(w.date.year, w.date.month, w.date.day);
      return !day.isBefore(sinceDay);
    }).toList();
    weights.sort((a, b) => b.date.compareTo(a.date));
    return weights;
  }
}
