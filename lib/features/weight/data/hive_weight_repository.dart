import 'package:food_locker/features/weight/data/hive_weight_entry.dart';
import 'package:food_locker/features/weight/data/weight.dart';
import 'package:food_locker/features/weight/data/weight_repository.dart';
import 'package:hive_ce/hive.dart';

class HiveWeightRepository implements WeightRepository {
  final Box<HiveWeightEntry> _box;

  HiveWeightRepository(this._box);

  /// The box key for [date]'s day. Existing users' boxes are stored under
  /// this exact format, so changing it orphans their weigh-ins.
  static String _key(DateTime date) => '${date.year}-${date.month}-${date.day}';

  @override
  WeightEntry? getWeightForDay(DateTime date) {
    return _box.get(_key(date))?.toEntry();
  }

  @override
  List<WeightEntry> getAllWeights() {
    return _box.values.map((stored) => stored.toEntry()).toList();
  }

  @override
  List<WeightEntry> getWeightsInRange(DateTime from, DateTime to) {
    final fromDay = DateTime(from.year, from.month, from.day);
    final toDay = DateTime(to.year, to.month, to.day);
    return getAllWeights().where((w) {
      final day = DateTime(w.date.year, w.date.month, w.date.day);
      return !day.isBefore(fromDay) && day.isBefore(toDay);
    }).toList();
  }

  @override
  Future<void> saveWeight(WeightEntry weight) async {
    await _box.put(_key(weight.date), HiveWeightEntry.fromEntry(weight));
  }

  @override
  Future<void> deleteWeight(DateTime date) async {
    await _box.delete(_key(date));
  }

  @override
  Future<void> clear() async {
    await _box.clear();
  }

  @override
  bool get isEmpty => _box.isEmpty;
}
