import 'package:material_ui/material_ui.dart';
import 'package:food_locker/ui/widgets/dashed_outline.dart';
import 'package:food_locker/ui/widgets/weekly_change_color.dart';

/// Explains the heatmap's cells: the loss and gain ramps, a week before the
/// first weigh-in, and the outlined current week.
class WeeklyChangeLegend extends StatelessWidget {
  const WeeklyChangeLegend({super.key});

  static const double _swatch = 10;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final primary = theme.colorScheme.primary;
    final style = theme.textTheme.bodySmall?.copyWith(
      color: theme.colorScheme.onSurfaceVariant,
    );

    // Three of each ramp's four shades: enough to show the direction of
    // strength without crowding a narrow screen.
    List<Widget> ramp(List<Color> colors) => [
      for (final i in const [0, 2, 3])
        _Swatch(child: ColoredBox(color: colors[i])),
    ];

    return DefaultTextStyle.merge(
      style: style,
      child: Wrap(
        alignment: WrapAlignment.spaceBetween,
        crossAxisAlignment: WrapCrossAlignment.center,
        spacing: 12,
        runSpacing: 6,
        children: [
          _Entry(children: [
            const Text('Down'),
            ...ramp(weeklyChangeLossRamp),
            const SizedBox(width: 2),
            const Text('Up'),
            ...ramp(weeklyChangeGainRamp),
          ]),
          _Entry(children: [
            const _Swatch(
              child: CustomPaint(
                painter: DashedOutlinePainter.dotted(
                  color: weeklyChangeNotStartedColor,
                  radius: 2,
                ),
              ),
            ),
            const Text('Not started'),
            const SizedBox(width: 6),
            _Swatch(
              child: DecoratedBox(
                decoration: BoxDecoration(
                  border: Border.all(color: primary, width: 2),
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
            ),
            const Text('This week'),
          ]),
        ],
      ),
    );
  }
}

class _Entry extends StatelessWidget {
  const _Entry({required this.children});

  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      spacing: 4,
      children: children,
    );
  }
}

class _Swatch extends StatelessWidget {
  const _Swatch({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    return ClipRRect(
      borderRadius: BorderRadius.circular(2),
      child: SizedBox.square(
        dimension: WeeklyChangeLegend._swatch,
        child: child,
      ),
    );
  }
}
