import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';
import 'package:food_locker/features/bite/data/bite_manager.dart';
import 'package:food_locker/features/bite/data/pacing_zone.dart';
import 'package:food_locker/ui/widgets/pacing_zone_style.dart';
import 'package:provider/provider.dart';
import 'package:wakelock_plus/wakelock_plus.dart';

/// The bite counter: today's count, the current meal's, and the big tap target
/// that logs a bite and shows the pacing zone.
///
/// Logging a meal is a stop-start affair, and the gaps between bites can be
/// longer than the system screen timeout. So each tap keeps the screen awake
/// until the `b2` boundary plus [_clearGrace], re-armed on every bite. The lock
/// is released when that window lapses, when [isActive] turns false, when the
/// app is backgrounded, and on dispose, so it never leaks beyond this widget.
class BiteCounter extends StatefulWidget {
  const BiteCounter({super.key, this.isActive = true});

  /// Whether the tab holding this counter is visible. When `false` the
  /// wake-lock is released so it does not hold the screen on from behind
  /// another tab.
  final bool isActive;

  @override
  State<BiteCounter> createState() => _BiteCounterState();
}

class _BiteCounterState extends State<BiteCounter> with WidgetsBindingObserver {
  /// Extra time the screen is held awake past the `b2` boundary, so it does not
  /// blank the instant the next bite becomes due.
  static const Duration _clearGrace = Duration(seconds: 15);

  Timer? _releaseTimer;
  bool _wakeEnabled = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void didUpdateWidget(BiteCounter oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!widget.isActive) {
      // Left this tab: drop the lock immediately rather than waiting out
      // the remainder of the window on some other screen.
      _releaseWakelock();
    } else if (!oldWidget.isActive) {
      // Became the visible tab: re-read the store so the day count, the
      // current-meal number, and the pacing state reflect any day rollover or
      // meal that ended while another tab was showing.
      _refreshBiteState();
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state != AppLifecycleState.resumed) {
      // Nothing to keep awake once the app is no longer in the foreground.
      _releaseWakelock();
    } else if (widget.isActive) {
      // Resumed onto this tab: the app may have sat backgrounded across a
      // day boundary or the end of a meal, so re-read the store.
      _refreshBiteState();
    }
  }

  void _refreshBiteState() {
    unawaited(context.read<BiteManager>().refresh());
  }

  Future<void> _handleBite() async {
    final biteManager = context.read<BiteManager>();
    await biteManager.logBite();
    // Hold the screen on for the whole pacing interval (b2) plus a grace
    // cushion, measured from this bite; the next bite re-arms it.
    _keepAwakeForWindow(biteManager.b2 + _clearGrace);
  }

  void _keepAwakeForWindow(Duration window) {
    if (!widget.isActive) return;
    _releaseTimer?.cancel();
    _releaseTimer = Timer(window, _releaseWakelock);
    if (!_wakeEnabled) {
      _wakeEnabled = true;
      WakelockPlus.enable();
    }
  }

  void _releaseWakelock() {
    _releaseTimer?.cancel();
    _releaseTimer = null;
    if (_wakeEnabled) {
      _wakeEnabled = false;
      WakelockPlus.disable();
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _releaseWakelock();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final biteManager = context.watch<BiteManager>();

    if (biteManager.isUnavailable) return const _UnavailableNotice();

    return Column(
      children: [
        Text(
          "Today's Bites",
          textAlign: TextAlign.center,
          style: theme.textTheme.titleMedium?.copyWith(
            color: theme.colorScheme.onSurfaceVariant,
            fontWeight: FontWeight.w500,
            letterSpacing: 0.5,
          ),
        ),
        Text(
          '${biteManager.todayCount}',
          style: theme.textTheme.displayMedium?.copyWith(
            fontWeight: FontWeight.bold,
            color: theme.colorScheme.primary,
          ),
        ),
        // Reserves the line's height even between meals, so the button below
        // doesn't jump when a meal starts or ends.
        Semantics(
          label: biteManager.currentMealBites > 0
              ? 'Current meal: ${biteManager.currentMealBites} bites'
              : null,
          excludeSemantics: true,
          child: Text(
            biteManager.currentMealBites > 0
                ? 'This meal: ${biteManager.currentMealBites}'
                : '',
            textAlign: TextAlign.center,
            style: theme.textTheme.bodyMedium?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
            ),
          ),
        ),
        const SizedBox(height: 16),
        _BiteButton(
          zone: biteManager.pacingZone,
          remaining: biteManager.isPacing
              ? biteManager.b2 - (biteManager.sinceLastBite ?? Duration.zero)
              : null,
          onTap: _handleBite,
        ),
        const SizedBox(height: 12),
        Text(
          'Tap for each bite',
          textAlign: TextAlign.center,
          style: theme.textTheme.bodyMedium?.copyWith(
            color: theme.colorScheme.onSurfaceVariant,
          ),
        ),
      ],
    );
  }
}

/// Shown in place of the counter when the bite store could not be opened.
class _UnavailableNotice extends StatelessWidget {
  const _UnavailableNotice();

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24.0),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.error_outline, size: 48, color: theme.colorScheme.error),
            const SizedBox(height: 16),
            Text(
              "Couldn't open your bite log.",
              textAlign: TextAlign.center,
              style: theme.textTheme.titleMedium,
            ),
            const SizedBox(height: 8),
            Text(
              kIsWeb
                  ? 'Refresh the page to try again.'
                  : 'Restart the app to try again.',
              textAlign: TextAlign.center,
              style: theme.textTheme.bodyMedium?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// The large circular tap target and the pacing surface itself: its fill
/// animates to the current [zone]'s colour (red / amber / green) and, below its
/// "Bite" action label, it names the current zone — so the feedback lives under
/// the thumb. [remaining] — the seconds left until the clear point — shows
/// inside the button while pacing, hidden at `b2`.
///
/// Logging stays feedback, not lockout: the button is tappable in every zone, a
/// tap always logs immediately, and the colour never green-lights an early bite
/// (red/amber mean "still costly"). The fixed 'Log a bite' semantics label keeps
/// the action announced independently of the visual zone label.
class _BiteButton extends StatelessWidget {
  const _BiteButton({
    required this.zone,
    required this.remaining,
    required this.onTap,
  });

  final PacingZone zone;
  final Duration? remaining;
  final Future<void> Function() onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final style = PacingZoneStyle.of(zone);
    final countdown = remaining;

    return Semantics(
      button: true,
      label: 'Log a bite',
      child: AnimatedContainer(
        // Animate zone-colour changes so they glide instead of snapping.
        duration: const Duration(milliseconds: 250),
        curve: Curves.easeOut,
        width: 200,
        height: 200,
        decoration: BoxDecoration(
          color: style.fillColor,
          shape: BoxShape.circle,
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: 0.2),
              blurRadius: 8,
              offset: const Offset(0, 4),
            ),
          ],
        ),
        child: Material(
          color: Colors.transparent,
          shape: const CircleBorder(),
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: onTap,
            customBorder: const CircleBorder(),
            child: Stack(
              alignment: Alignment.center,
              children: [
                // Centred so the icon and labels don't shift as the countdown
                // appears and disappears.
                Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      Icons.restaurant_rounded,
                      size: 52,
                      color: style.onFillColor,
                    ),
                    const SizedBox(height: 8),
                    Text(
                      'Bite',
                      style: theme.textTheme.headlineSmall?.copyWith(
                        color: style.onFillColor,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      style.label,
                      textAlign: TextAlign.center,
                      style: theme.textTheme.titleSmall?.copyWith(
                        color: style.onFillColor.withValues(alpha: 0.9),
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                ),
                if (countdown != null)
                  Positioned(
                    bottom: 24,
                    child: Text(
                      '${_ceilSeconds(countdown)}s',
                      textAlign: TextAlign.center,
                      style: theme.textTheme.titleMedium?.copyWith(
                        color: style.onFillColor.withValues(alpha: 0.85),
                        fontWeight: FontWeight.w600,
                        fontFeatures: const [FontFeature.tabularFigures()],
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  /// Seconds left, rounded *up* and floored at zero, so the countdown reads a
  /// whole "1s" for the last fractional second rather than flashing "0s" while
  /// still pacing.
  static int _ceilSeconds(Duration d) {
    final ms = d.inMilliseconds;
    if (ms <= 0) return 0;
    return (ms / Duration.millisecondsPerSecond).ceil();
  }
}
