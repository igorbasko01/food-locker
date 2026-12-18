import 'package:food_locker/features/weight/data/weight.dart';

/// The weigh-in store's building blocks. Queries derived from them (lows,
/// trends, groupings) belong in an extension on this type or in
/// `WeightAnalytics`, not here.
abstract class WeightRepository {
  WeightEntry? getWeightForDay(DateTime date);
  Future<void> saveWeight(WeightEntry weight);

  /// Weigh-ins whose calendar day falls in `[from, to)`, newest first. Both
  /// bounds and each weigh-in are compared day-granular (normalised to their
  /// calendar day). A null bound leaves that side open, so a null [to] keeps
  /// future-dated weigh-ins and no bounds returns every weigh-in. Empty when
  /// the range holds none.
  List<WeightEntry> getWeightsInRange({DateTime? from, DateTime? to});

  Future<void> deleteWeight(DateTime date);
  Future<void> clear();

  /// Whether the store holds no weigh-in. Implementations answer from the
  /// store's own bookkeeping rather than by reading the entries.
  bool get isEmpty;
}
