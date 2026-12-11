import 'package:flutter/foundation.dart';
import 'package:food_locker/core/date_range.dart';
import 'package:food_locker/features/weight/data/weekly_weight_change.dart';
import 'package:food_locker/features/weight/data/weight.dart';
import 'package:food_locker/features/weight/data/weight_analytics.dart';
import 'package:food_locker/features/weight/data/weight_repository.dart';

class WeightManager extends ChangeNotifier {
  final WeightRepository _weightRepository;
  final WeightAnalytics _analytics;

  // TODO: Add pagination for weight history loading to handle large datasets efficiently.
  List<WeightEntry> _weights = [];
  DateRange _historyRange = const DateRange.lastDays(7);

  WeightManager(this._weightRepository)
    : _analytics = WeightAnalytics(_weightRepository);

  Future<void> initialize() async {
    _reloadHistory();
  }

  /// Re-reads the store, for callers that replaced its contents without going
  /// through this manager — a backup restore. Ordinary mutations reload
  /// themselves.
  Future<void> refresh() async {
    _reloadHistory();
  }

  DateRange get historyRange => _historyRange;

  /// The weigh-ins inside [historyRange], newest first.
  ///
  /// The range is re-checked on read, not trusted from load time: [_weights] is
  /// loaded unbounded at the top, so it stays a superset as the clock moves on,
  /// and an app left open across midnight would keep listing the day that fell
  /// out of range.
  List<WeightEntry> get history => _weights
      .where((weight) => _historyRange.contains(weight.date))
      .toList(growable: false);

  /// Whether the store holds any weigh-in at all, in or out of [historyRange].
  bool get hasAnyWeights => !_weightRepository.isEmpty;

  void selectHistoryRange(DateRange range) {
    if (range == _historyRange) return;
    _historyRange = range;
    _reloadHistory();
  }

  /// The one load path: every mutation reloads and notifies through here.
  void _reloadHistory() {
    _weights = _weightRepository.getWeightsSince(_historyRange.from);
    notifyListeners();
  }

  Future<void> addWeight(DateTime date, Weight weight) async {
    final entry = WeightEntry(date: date, weight: weight);
    await _weightRepository.saveWeight(entry);

    _reloadHistory();
  }

  Future<void> updateWeight(
    DateTime oldDate,
    DateTime newDate,
    Weight weight,
  ) async {
    final oldDateOnly = DateTime(oldDate.year, oldDate.month, oldDate.day);
    final newDateOnly = DateTime(newDate.year, newDate.month, newDate.day);

    if (oldDateOnly != newDateOnly) {
      await _weightRepository.deleteWeight(oldDate);
    }

    final entry = WeightEntry(date: newDate, weight: weight);
    await _weightRepository.saveWeight(entry);

    _reloadHistory();
  }

  Future<void> deleteWeight(DateTime date) async {
    await _weightRepository.deleteWeight(date);

    _reloadHistory();
  }

  WeightEntry? getWeightForDate(DateTime date) =>
      _weightRepository.getWeightForDay(date);

  Weight? get lowestAllTime => _analytics.lowestAllTime;

  /// The most recent weigh-in, the Weight tab's headline figure.
  WeightEntry? get latestEntry => _analytics.latestEntry;

  /// The earliest weigh-in, which the heatmap counts its first week from.
  WeightEntry? get firstEntry => _analytics.firstEntry;

  /// The weigh-in holding [lowestAllTime], for dating the low.
  WeightEntry? get lowestEntry => _analytics.lowestEntry;

  /// How far the latest weigh-in sits above the all-time low; never negative.
  WeightChange? get changeFromLowest => _analytics.changeFromLowest;

  /// The weigh-in holding the all-time high, for dating the peak.
  WeightEntry? get highestEntry => _analytics.highestEntry;

  /// The latest weigh-in against the all-time high; never positive.
  WeightChange? get changeFromHighest => _analytics.changeFromHighest;

  /// The 30-day least-squares trend, as weight per week.
  WeightChange? get trendPerWeek => _analytics.trendPerWeek();

  /// The last year of weekly weight change, oldest first, for the Home heatmap.
  List<WeeklyWeightChange> get weeklyChanges => _analytics.weeklyChanges();
}
