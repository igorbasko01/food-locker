import 'package:material_ui/material_ui.dart';
import 'package:food_locker/features/settings/data/settings_manager.dart';
import 'package:food_locker/features/weight/data/weight_manager.dart';
import 'package:food_locker/ui/widgets/add_weight_dialog.dart';
import 'package:food_locker/ui/widgets/bite_counter.dart';
import 'package:food_locker/ui/widgets/weekly_change_heatmap.dart';
import 'package:provider/provider.dart';

/// The day's actions on one screen: the weekly heatmap, today's weigh-in, and
/// the bite counter.
///
/// The counter fills whatever height is left, so on a typical phone nothing
/// scrolls and a scroll gesture can't land on the bite button by accident;
/// shorter screens fall back to scrolling.
class HomePage extends StatelessWidget {
  const HomePage({super.key, this.isActive = true});

  /// Whether Home is the visible tab, passed on to the [BiteCounter] for its
  /// wake-lock.
  final bool isActive;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final weeklyChanges = context.watch<WeightManager>().weeklyChanges;
    final system = context.select((SettingsManager m) => m.measurementSystem);

    return Scaffold(
      body: CustomScrollView(
        slivers: [
          SliverPadding(
            padding: const EdgeInsets.fromLTRB(16.0, 8.0, 16.0, 0.0),
            sliver: SliverList.list(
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
                const SizedBox(height: 12),
                const TodayWeightButton(),
              ],
            ),
          ),
          SliverFillRemaining(
            hasScrollBody: false,
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 16.0),
              child: Center(child: BiteCounter(isActive: isActive)),
            ),
          ),
        ],
      ),
    );
  }
}

/// Logs today's weight, or edits it once logged. The weight itself is never
/// shown here, only whether today has one.
class TodayWeightButton extends StatelessWidget {
  const TodayWeightButton({super.key});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final manager = context.watch<WeightManager>();
    final system = context.select((SettingsManager m) => m.measurementSystem);
    final today = manager.getWeightForDate(DateTime.now());
    final logged = today != null;

    final style = FilledButton.styleFrom(
      minimumSize: const Size.fromHeight(52),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      textStyle: theme.textTheme.titleMedium,
    );
    void onPressed() =>
        showWeightDialog(context, manager, system, entry: today);

    return logged
        ? FilledButton.tonalIcon(
            style: style,
            onPressed: onPressed,
            icon: const Icon(Icons.check_circle_rounded),
            label: const Text("Today's weight logged · Edit"),
          )
        : FilledButton.icon(
            style: style,
            onPressed: onPressed,
            icon: const Icon(Icons.add_rounded),
            label: const Text('Log Weight'),
          );
  }
}
