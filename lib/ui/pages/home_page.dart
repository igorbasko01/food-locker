import 'package:material_ui/material_ui.dart';
import 'package:food_locker/core/date_range.dart';
import 'package:food_locker/core/units.dart';
import 'package:food_locker/features/settings/data/settings_manager.dart';
import 'package:food_locker/features/weight/data/weight.dart';
import 'package:food_locker/features/weight/data/weight_manager.dart';
import 'package:food_locker/ui/widgets/add_weight_dialog.dart';
import 'package:food_locker/ui/widgets/app_version_label.dart';
import 'package:food_locker/ui/widgets/history_range_selector.dart';
import 'package:food_locker/ui/widgets/weekly_change_heatmap.dart';
import 'package:food_locker/ui/widgets/weight_history_tile.dart';
import 'package:provider/provider.dart';

class HomePage extends StatelessWidget {
  const HomePage({super.key});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final weightManager = context.watch<WeightManager>();
    final system = context.watch<SettingsManager>().measurementSystem;
    final history = weightManager.history;
    final range = weightManager.historyRange;
    final weeklyChanges = weightManager.weeklyChanges;

    return Scaffold(
      body: CustomScrollView(
        slivers: [
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16.0, 24.0, 16.0, 16.0),
              child: Column(
                children: [
                  Icon(
                    Icons.monitor_weight_rounded,
                    size: 80,
                    color: theme.colorScheme.primary,
                  ),
                  const SizedBox(height: 16),
                  Text('Weight Locker', style: theme.textTheme.headlineMedium?.copyWith(fontWeight: FontWeight.bold)),
                  const SizedBox(height: 4),
                  Text(
                    'Track your progress.',
                    style: theme.textTheme.bodyMedium?.copyWith(
                      color: theme.colorScheme.onSurfaceVariant,
                    ),
                  ),
                ],
              ),
            ),
          ),
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16.0),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  WeeklyChangeHeatmap(weeks: weeklyChanges, system: system),
                  // An all-grey grid on its own reads as a bug rather than as
                  // a log with nothing in it yet.
                  if (!weeklyChanges.any((week) => week.hasData))
                    Padding(
                      padding: const EdgeInsets.only(top: 8.0),
                      child: Text(
                        'Weigh in regularly to fill this grid — a square needs '
                        'a weigh-in in its own week and in the one before it.',
                        textAlign: TextAlign.center,
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: theme.colorScheme.onSurfaceVariant,
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ),
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16.0, 16.0, 16.0, 8.0),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    'Latest ${range.span} of Weight',
                    style: theme.textTheme.titleLarge?.copyWith(
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  TextButton.icon(
                    onPressed: () =>
                        _showAddWeightDialog(context, weightManager, system),
                    icon: const Icon(Icons.add_rounded),
                    label: const Text('Log Weight'),
                  ),
                ],
              ),
            ),
          ),
          _buildHistorySection(
            history,
            range: range,
            storeIsEmpty: !weightManager.hasAnyWeights,
            system: system,
          ),
          const SliverToBoxAdapter(
            child: AppVersionLabel(),
          ),
        ],
      ),
    );
  }

  void _showAddWeightDialog(
    BuildContext context,
    WeightManager manager,
    MeasurementSystem system,
  ) async {
    final result = await showDialog<Map<String, dynamic>>(
      context: context,
      builder: (context) => AddWeightDialog(
        initialDate: DateTime.now(),
        system: system,
      ),
    );

    if (result != null) {
      manager.addWeight(result['date'] as DateTime, result['weight'] as Weight);
    }
  }

  Widget _buildHistorySection(
    List<WeightEntry> history, {
    required DateRange range,
    required bool storeIsEmpty,
    required MeasurementSystem system,
  }) {
    if (history.isEmpty) {
      return SliverToBoxAdapter(
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 40.0, horizontal: 16.0),
          child: Center(
            child: Text(
              storeIsEmpty
                  ? 'No weight entries yet.\nTap "Log Weight" above to get started!'
                  : 'No weight entries in the last ${range.span.toLowerCase()}.\n'
                        'Tap "Log Weight" above to add one.',
              textAlign: TextAlign.center,
              style: const TextStyle(color: Colors.grey, height: 1.5),
            ),
          ),
        ),
      );
    }

    return SliverList(
      delegate: SliverChildBuilderDelegate(
        (context, index) {
          final item = history[index];
          // Compute difference with previous day (which is at index + 1 in sorted descending list)
          WeightChange? diff;
          if (index + 1 < history.length) {
            diff = item.weight.diff(history[index + 1].weight);
          }

          return WeightHistoryTile(
            item: item,
            diff: diff,
            system: system,
          );
        },
        childCount: history.length,
      ),
    );
  }
}

