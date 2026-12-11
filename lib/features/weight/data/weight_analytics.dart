import 'package:food_locker/core/units.dart';
import 'package:food_locker/features/weight/data/weekly_weight_change.dart';
import 'package:food_locker/features/weight/data/weight.dart';
import 'package:food_locker/features/weight/data/weight_repository.dart';

class WeightAnalytics {
  final WeightRepository _weightRepository;

  WeightAnalytics(this._weightRepository);

  /// Weeks the Home heatmap draws.
  static const int heatmapWeeks = 52;

  /// Days [trendPerWeek] looks back over, the day it is asked about
  /// included.
  static const int trendWindowDays = 30;

  Weight? get lowestAllTime => lowestEntry?.weight;

  /// The most recent weigh-in, or null when the store holds none.
  WeightEntry? get latestEntry {
    final entries = _loggedEntries;
    if (entries.isEmpty) return null;
    return entries.reduce(_newer);
  }

  /// The earliest weigh-in, or null when the store holds none.
  WeightEntry? get firstEntry {
    final entries = _loggedEntries;
    if (entries.isEmpty) return null;
    return entries.reduce(_older);
  }

  /// The weigh-in holding [lowestAllTime]; the later one when the low was hit
  /// more than once, so the date reads as the last time it was reached.
  WeightEntry? get lowestEntry {
    final entries = _loggedEntries;
    if (entries.isEmpty) return null;
    return entries.reduce(_lower);
  }

  /// How far the latest weigh-in sits above the all-time low. Never negative —
  /// the low is computed over the same entries, the latest one included.
  WeightChange? get changeFromLowest {
    final entries = _loggedEntries;
    if (entries.isEmpty) return null;
    return entries.reduce(_newer).weight.diff(entries.reduce(_lower).weight);
  }

  /// The heaviest weigh-in; the later one when the peak was hit more than
  /// once, so the date reads as the last time it was reached.
  WeightEntry? get highestEntry {
    final entries = _loggedEntries;
    if (entries.isEmpty) return null;
    return entries.reduce(_higher);
  }

  /// The latest weigh-in against the all-time high: the most weight lost.
  /// Never positive, since the high includes the latest weigh-in.
  WeightChange? get changeFromHighest {
    final latest = latestEntry;
    final highest = highestEntry;
    if (latest == null || highest == null) return null;
    return latest.weight.diff(highest.weight);
  }

  /// Weigh-ins on or before today. A weigh-in dated ahead of today is not the
  /// weight anyone is at, so it is left out here as it is from the windows
  /// [trendPerWeek] and [weeklyChanges] measure over.
  List<WeightEntry> get _loggedEntries {
    final today = _dayOf(DateTime.now());
    return _weightRepository
        .getAllWeights()
        .where((entry) => !_dayOf(entry.date).isAfter(today))
        .toList(growable: false);
  }

  static WeightEntry _newer(WeightEntry a, WeightEntry b) => b.date.isAfter(a.date) ? b : a;

  static WeightEntry _older(WeightEntry a, WeightEntry b) => b.date.isBefore(a.date) ? b : a;

  static WeightEntry _lower(WeightEntry a, WeightEntry b) {
    if (b.weight < a.weight) return b;
    if (b.weight == a.weight && b.date.isAfter(a.date)) return b;
    return a;
  }

  static WeightEntry _higher(WeightEntry a, WeightEntry b) {
    if (a.weight < b.weight) return b;
    if (b.weight == a.weight && b.date.isAfter(a.date)) return b;
    return a;
  }

  /// Least-squares slope over the last [trendWindowDays] days of weigh-ins,
  /// expressed as weight per week.
  ///
  /// Regressing value on day number rather than on position in the list, so
  /// gaps in the log stretch the x axis instead of distorting the slope.
  ///
  /// Null when the window holds nothing, or when everything in it lands on one
  /// day and leaves no x axis to regress against.
  WeightChange? trendPerWeek({DateTime? asOf}) {
    final today = _dayOf(asOf ?? DateTime.now());
    final from = DateTime(
      today.year,
      today.month,
      today.day - (trendWindowDays - 1),
    );
    final entries = _weightRepository.getWeightsInRange(
      from,
      DateTime(today.year, today.month, today.day + 1),
    );
    if (entries.isEmpty) return null;

    final days = [
      for (final entry in entries) _daysBetween(from, entry.date).toDouble(),
    ];
    final values = [for (final entry in entries) entry.weight.value(MeasurementSystem.metric)];
    final meanDay = days.reduce((a, b) => a + b) / days.length;
    final meanValue = values.reduce((a, b) => a + b) / values.length;

    var covariance = 0.0;
    var variance = 0.0;
    for (var i = 0; i < entries.length; i++) {
      final dayOffset = days[i] - meanDay;
      covariance += dayOffset * (values[i] - meanValue);
      variance += dayOffset * dayOffset;
    }
    if (variance == 0) return null;

    return WeightChange(covariance / variance * 7, MeasurementSystem.metric);
  }

  /// The last [weeks] Sunday-to-Saturday weeks of weight change, oldest first
  /// and ending with the week holding [asOf] — the week still in progress.
  ///
  /// Always [weeks] long: a week the store has too little for is present with
  /// no delta rather than missing, so callers can index it as a fixed grid.
  ///
  /// Each week is paired with the one before it, so one more week than is
  /// drawn is read: the oldest cell would otherwise have no predecessor and
  /// could never report a delta.
  List<WeeklyWeightChange> weeklyChanges({
    int weeks = heatmapWeeks,
    DateTime? asOf,
  }) {
    assert(weeks > 0);
    final weekStarts = _weekStartsEndingAt(asOf ?? DateTime.now(), weeks + 1);
    final entriesByWeek = <DateTime, List<WeightEntry>>{};

    for (final weight in _weightRepository.getWeightsSince(weekStarts.first)) {
      final start = _weekStart(weight.date);
      // getWeightsSince is unbounded above, so future-dated weigh-ins arrive
      // with no cell to sit in.
      if (start.isAfter(weekStarts.last)) continue;
      entriesByWeek.putIfAbsent(start, () => []).add(weight);
    }

    return [
      for (var i = 1; i < weekStarts.length; i++)
        WeeklyWeightChange(
          weekStart: weekStarts[i],
          entries: entriesByWeek[weekStarts[i]] ?? const [],
          previousEntries: entriesByWeek[weekStarts[i - 1]] ?? const [],
        ),
    ];
  }

  /// Calendar days from [from] to [to]. Compared in UTC so a daylight-saving
  /// shift inside the span cannot round a whole day away.
  static int _daysBetween(DateTime from, DateTime to) =>
      DateTime.utc(to.year, to.month, to.day)
          .difference(DateTime.utc(from.year, from.month, from.day))
          .inDays;

  static DateTime _dayOf(DateTime date) =>
      DateTime(date.year, date.month, date.day);

  /// [weekStart] moved [weeks] weeks earlier, stepping by calendar components
  /// so the walk stays on Sundays across a daylight-saving shift.
  static DateTime _shiftWeeks(DateTime weekStart, int weeks) =>
      DateTime(weekStart.year, weekStart.month, weekStart.day - 7 * weeks);

  /// The Sunday opening [date]'s week, at local midnight. Dart counts Mon=1…
  /// Sun=7, so `% 7` maps Sunday to a zero offset.
  static DateTime _weekStart(DateTime date) =>
      DateTime(date.year, date.month, date.day - (date.weekday % 7));

  /// [weeks] consecutive week starts, oldest first, the last being [asOf]'s.
  static List<DateTime> _weekStartsEndingAt(DateTime asOf, int weeks) {
    final current = _weekStart(asOf);
    return [
      for (var back = weeks - 1; back >= 0; back--) _shiftWeeks(current, back),
    ];
  }
}
