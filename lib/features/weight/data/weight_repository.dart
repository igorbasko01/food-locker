import 'package:food_locker/features/weight/data/weight.dart';

/// The weigh-in store's building blocks. Queries derived from them (sorting,
/// open-ended ranges, lows, trends) belong in extensions such as
/// `WeightQueries` or in `WeightAnalytics`, not here.
abstract class WeightRepository {
  WeightEntry? getWeightForDay(DateTime date);
  Future<void> saveWeight(WeightEntry weight);
  List<WeightEntry> getAllWeights();

  /// Weigh-ins whose calendar day falls in `[from, to)` — both bounds and each
  /// weigh-in are compared day-granular (normalised to their calendar day).
  /// Empty when the range holds none.
  List<WeightEntry> getWeightsInRange(DateTime from, DateTime to);

  Future<void> deleteWeight(DateTime date);
  Future<void> clear();

  /// Whether the store holds no weigh-in. Implementations answer from the
  /// store's own bookkeeping rather than by reading the entries.
  bool get isEmpty;
}
