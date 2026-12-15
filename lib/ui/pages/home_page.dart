import 'package:material_ui/material_ui.dart';
import 'package:food_locker/core/units.dart';
import 'package:food_locker/features/settings/data/settings_manager.dart';
import 'package:food_locker/features/weight/data/weight.dart';
import 'package:food_locker/features/weight/data/weight_manager.dart';
import 'package:food_locker/ui/widgets/add_weight_dialog.dart';
import 'package:food_locker/ui/widgets/bite_counter.dart';
import 'package:food_locker/ui/widgets/home_tutorial.dart';
import 'package:food_locker/ui/widgets/weekly_change_color.dart';
import 'package:food_locker/ui/widgets/weekly_change_heatmap.dart';
import 'package:food_locker/ui/widgets/weekly_change_legend.dart';
import 'package:provider/provider.dart';

/// The day's actions on one screen: the weekly heatmap under a header holding
/// today's weigh-in, and the bite counter.
///
/// The counter fills whatever height is left, so on a typical phone nothing
/// scrolls and a scroll gesture can't land on the bite button by accident;
/// shorter screens fall back to scrolling.
class HomePage extends StatelessWidget {
  const HomePage({super.key, this.isActive = true, this.tutorialTargets});

  /// Whether Home is the visible tab, passed on to the [BiteCounter] for its
  /// wake-lock.
  final bool isActive;

  /// Where the widgets the first-run tutorial points at are tagged.
  final HomeTutorialTargets? tutorialTargets;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final manager = context.watch<WeightManager>();
    final weeklyChanges = manager.weeklyChanges;
    final system = context.select((SettingsManager m) => m.measurementSystem);

    return Scaffold(
      body: CustomScrollView(
        slivers: [
          SliverPadding(
            padding: const EdgeInsets.fromLTRB(16.0, 8.0, 16.0, 0.0),
            sliver: SliverList.list(
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        'Weekly change',
                        style: theme.textTheme.titleSmall,
                      ),
                    ),
                    KeyedSubtree(
                      key: tutorialTargets?.weightButton,
                      child: TodayWeightButton(
                        thisWeek: weeklyChanges.last.delta,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                Column(
                  key: tutorialTargets?.heatmap,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    WeeklyChangeHeatmap(
                      weeks: weeklyChanges,
                      system: system,
                      showNotStarted: true,
                    ),
                    // An empty grid on its own reads as a bug rather than as
                    // a log with nothing in it yet.
                    if (!weeklyChanges.any((week) => week.hasData))
                      const _FillsInHint(),
                  ],
                ),
                const SizedBox(height: 8),
                const WeeklyChangeLegend(),
              ],
            ),
          ),
          SliverFillRemaining(
            hasScrollBody: false,
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 16.0),
              child: Center(
                child: BiteCounter(
                  isActive: isActive,
                  buttonKey: tutorialTargets?.biteButton,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Points from under the grid up at the current week's cell, where the first
/// colour will appear.
class _FillsInHint extends StatelessWidget {
  const _FillsInHint();

  static const double _arrow = 16;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final color = theme.colorScheme.primary;

    return LayoutBuilder(
      builder: (context, constraints) {
        final cell = constraints.maxWidth / WeeklyChangeHeatmap.columns;
        return Padding(
          padding: EdgeInsets.only(top: 6, right: cell / 2 - _arrow / 2),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.end,
            spacing: 6,
            children: [
              Flexible(
                child: Text(
                  'The grid fills in as you log your weight',
                  textAlign: TextAlign.end,
                  style: theme.textTheme.labelLarge?.copyWith(color: color),
                ),
              ),
              Icon(Icons.arrow_upward_rounded, size: _arrow, color: color),
            ],
          ),
        );
      },
    );
  }
}

/// Logs today's weight, or edits it once logged, and carries this week's
/// change so the figure sits beside the grid it summarises. The weight itself
/// is never shown here.
class TodayWeightButton extends StatelessWidget {
  const TodayWeightButton({super.key, this.thisWeek});

  /// The current week's change, the last cell of the heatmap; null until it
  /// and the week before both hold a weigh-in.
  final WeightChange? thisWeek;

  static const double _height = 40;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final manager = context.watch<WeightManager>();
    final system = context.select((SettingsManager m) => m.measurementSystem);
    final today = manager.getWeightForDate(DateTime.now());
    final change = thisWeek;
    void onPressed() =>
        showWeightDialog(context, manager, system, entry: today);

    final tonal = theme.colorScheme.secondaryContainer;
    final onTonal = theme.colorScheme.onSecondaryContainer;
    final figure = change == null
        ? null
        : _ChangeFigure(change: change, system: system, neutral: onTonal);

    if (today != null) {
      return _Pill(
        label: [
          "Today's weight logged",
          if (change != null) 'This week ${_spoken(change, system)}',
          'Edit',
        ].join('. '),
        color: tonal,
        onPressed: onPressed,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 14),
          child: IconTheme.merge(
            data: IconThemeData(color: onTonal, size: 18),
            child: DefaultTextStyle.merge(
              style: TextStyle(color: onTonal),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                spacing: 8,
                children: figure == null
                    ? const [
                        Icon(Icons.check_circle_outline_rounded),
                        Text('Weighed · Edit'),
                      ]
                    : [
                        figure,
                        SizedBox(
                          height: 18,
                          child: VerticalDivider(
                            width: 1,
                            color: onTonal.withValues(alpha: 0.3),
                          ),
                        ),
                        const Icon(Icons.edit_outlined, size: 16),
                        const Text('Edit'),
                      ],
              ),
            ),
          ),
        ),
      );
    }

    if (figure == null) {
      return FilledButton.icon(
        style: FilledButton.styleFrom(
          // Desktop density would shrink it on web, out of line with the
          // other states' pill.
          visualDensity: VisualDensity.standard,
          minimumSize: const Size(0, _height),
          padding: const EdgeInsets.symmetric(horizontal: 16),
        ),
        onPressed: onPressed,
        icon: const Icon(Icons.add_rounded),
        label: const Text('Log weight'),
      );
    }

    // Weighed earlier this week but not today: the week's figure so far, and
    // the action still to take.
    final onPrimary = theme.colorScheme.onPrimary;
    return _Pill(
      label: 'Log weight. This week so far ${_spoken(change!, system)}',
      color: tonal,
      onPressed: onPressed,
      child: Row(
        mainAxisSize: MainAxisSize.min,
        // Full height, so the pill's rounded end clips the Log segment.
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.only(left: 14, right: 10),
            child: figure,
          ),
          ColoredBox(
            color: theme.colorScheme.primary,
            child: Padding(
              padding: const EdgeInsets.only(left: 10, right: 14),
              child: Row(
                spacing: 4,
                children: [
                  Icon(Icons.add_rounded, size: 18, color: onPrimary),
                  Text('Log', style: TextStyle(color: onPrimary)),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  /// "down 0.43 kg", "up 0.43 kg", or "no change".
  static String _spoken(WeightChange change, MeasurementSystem system) {
    final value = change.value(system);
    if (value == 0) return 'no change';
    return '${value < 0 ? 'down' : 'up'} ${_magnitude(change, system)}';
  }

  static String _magnitude(WeightChange change, MeasurementSystem system) =>
      change.stringify(system).replaceFirst(RegExp(r'^[+-]'), '');
}

/// A stadium-shaped button announced as one [label], whatever it draws.
class _Pill extends StatelessWidget {
  const _Pill({
    required this.label,
    required this.color,
    required this.onPressed,
    required this.child,
  });

  final String label;
  final Color color;
  final VoidCallback onPressed;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      // Its own node, so the label doesn't merge with the title beside it.
      container: true,
      button: true,
      label: label,
      excludeSemantics: true,
      child: Material(
        color: color,
        shape: const StadiumBorder(),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onPressed,
          child: DefaultTextStyle.merge(
            style: Theme.of(context).textTheme.labelLarge,
            child: SizedBox(
              height: TodayWeightButton._height,
              child: child,
            ),
          ),
        ),
      ),
    );
  }
}

/// The week's change as an arrow and a magnitude, green for a loss and red for
/// a gain like the heatmap's cells.
class _ChangeFigure extends StatelessWidget {
  const _ChangeFigure({
    required this.change,
    required this.system,
    required this.neutral,
  });

  final WeightChange change;
  final MeasurementSystem system;

  /// The colour of a change that rounds to zero.
  final Color neutral;

  @override
  Widget build(BuildContext context) {
    final value = change.value(system);
    final color = value < 0
        ? weeklyChangeLossRamp.last
        : (value > 0 ? weeklyChangeGainRamp.last : neutral);

    return Row(
      mainAxisSize: MainAxisSize.min,
      spacing: 2,
      children: [
        if (value != 0)
          Icon(
            value < 0
                ? Icons.arrow_downward_rounded
                : Icons.arrow_upward_rounded,
            size: 16,
            color: color,
          ),
        Text(
          TodayWeightButton._magnitude(change, system),
          style: TextStyle(color: color, fontWeight: FontWeight.w700),
        ),
      ],
    );
  }
}
