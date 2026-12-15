import 'dart:async';
import 'dart:math' as math;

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
  const BiteCounter({super.key, this.isActive = true, this.buttonKey});

  /// Whether the tab holding this counter is visible. When `false` the
  /// wake-lock is released so it does not hold the screen on from behind
  /// another tab.
  final bool isActive;

  /// Attached to the round button alone, for something that points at it.
  final Key? buttonKey;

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

    final zone = biteManager.pacingZone;
    final b2 = biteManager.b2;
    final since = biteManager.sinceLastBite ?? Duration.zero;
    final pacing = biteManager.isPacing && zone != PacingZone.inTheClear;

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          'Tap the button for each bite',
          textAlign: TextAlign.center,
          style: theme.textTheme.bodyLarge?.copyWith(
            color: theme.colorScheme.onSurfaceVariant,
          ),
        ),
        const SizedBox(height: 14),
        _BiteButton(
          key: widget.buttonKey,
          zone: zone,
          count: biteManager.todayCount,
          // The ring fills while the next bite should wait, and is whole once
          // it is fine to take.
          progress: pacing && b2 > Duration.zero
              ? (since.inMilliseconds / b2.inMilliseconds).clamp(0.0, 1.0)
              : 1.0,
          onTap: _handleBite,
        ),
        const SizedBox(height: 14),
        _MealStatus(
          bites: biteManager.currentMealBites,
          zone: zone,
          remaining: pacing ? b2 - since : null,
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

/// The large circular tap target and the pacing surface: its fill takes the
/// current [zone]'s colour (red / amber / green), and the ring around it fills
/// as the wait for the next bite runs out. Today's [count] sits inside it, under
/// the thumb.
///
/// Logging stays feedback, not lockout: the button is tappable in every zone, a
/// tap always logs immediately, and the colour never green-lights an early bite
/// (red/amber mean "still costly"). The semantics label starts with a fixed 'Log
/// a bite', so the action is announced independently of the visual zone.
class _BiteButton extends StatelessWidget {
  const _BiteButton({
    super.key,
    required this.zone,
    required this.count,
    required this.progress,
    required this.onTap,
  });

  static const double _ringSize = 280;
  static const double _buttonSize = 232;

  final PacingZone zone;
  final int count;

  /// How much of the ring is filled, 0 to 1.
  final double progress;
  final Future<void> Function() onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final style = PacingZoneStyle.of(zone);

    return Semantics(
      container: true,
      button: true,
      label: 'Log a bite. $count ${count == 1 ? 'bite' : 'bites'} today',
      excludeSemantics: true,
      child: SizedBox.square(
        dimension: _ringSize,
        child: Stack(
          alignment: Alignment.center,
          children: [
            Positioned.fill(
              child: TweenAnimationBuilder<double>(
                // Eased between the manager's ticks so the ring sweeps
                // rather than steps.
                tween: Tween(end: progress),
                duration: const Duration(milliseconds: 300),
                builder: (context, value, _) => CustomPaint(
                  painter: _RingPainter(
                    progress: value,
                    color: style.fillColor,
                    track: theme.colorScheme.surfaceContainerHighest,
                  ),
                ),
              ),
            ),
            AnimatedContainer(
              // Animate zone-colour changes so they glide instead of snapping.
              duration: const Duration(milliseconds: 250),
              curve: Curves.easeOut,
              width: _buttonSize,
              height: _buttonSize,
              decoration: BoxDecoration(
                color: style.fillColor,
                shape: BoxShape.circle,
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withValues(alpha: 0.22),
                    blurRadius: 14,
                    offset: const Offset(0, 6),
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
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(
                        Icons.restaurant_rounded,
                        size: 32,
                        color: style.onFillColor,
                      ),
                      Text(
                        '$count',
                        style: theme.textTheme.displayLarge?.copyWith(
                          color: style.onFillColor,
                          fontWeight: FontWeight.bold,
                          height: 1.1,
                          fontFeatures: const [FontFeature.tabularFigures()],
                        ),
                      ),
                      Text(
                        'bites today',
                        style: theme.textTheme.titleSmall?.copyWith(
                          color: style.onFillColor,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// The pacing ring: a full [track], and an arc of [color] from twelve o'clock
/// covering [progress] of it.
class _RingPainter extends CustomPainter {
  const _RingPainter({
    required this.progress,
    required this.color,
    required this.track,
  });

  static const double _stroke = 10;

  final double progress;
  final Color color;
  final Color track;

  @override
  void paint(Canvas canvas, Size size) {
    final rect = (Offset.zero & size).deflate(_stroke / 2 + 2);
    final paint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = _stroke
      ..strokeCap = StrokeCap.round;
    canvas.drawOval(rect, paint..color = track);
    if (progress <= 0) return;
    canvas.drawArc(
      rect,
      -math.pi / 2,
      2 * math.pi * progress,
      false,
      paint..color = color,
    );
  }

  @override
  bool shouldRepaint(_RingPainter oldDelegate) =>
      progress != oldDelegate.progress ||
      color != oldDelegate.color ||
      track != oldDelegate.track;
}

/// One line on the meal under way: "No meal yet", or its bite count and
/// whether to wait or go ahead.
class _MealStatus extends StatelessWidget {
  const _MealStatus({
    required this.bites,
    required this.zone,
    required this.remaining,
  });

  final int bites;
  final PacingZone zone;

  /// Time left before the next bite is clear, or null when it already is.
  final Duration? remaining;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final style = theme.textTheme.bodyLarge?.copyWith(
      color: theme.colorScheme.onSurfaceVariant,
    );
    if (bites == 0) return Text('No meal yet', style: style);

    final left = remaining;
    final count = '$bites ${bites == 1 ? 'bite' : 'bites'}';
    final (verdict, spoken, color) = left == null
        ? ('ready', 'ready', const Color(0xFF1B5E20))
        : (
            'wait ${_ceilSeconds(left)}s',
            'wait ${_ceilSeconds(left)} seconds',
            zone == PacingZone.tooSoon
                ? const Color(0xFFB71C1C)
                : const Color(0xFF7A4F00),
          );

    return Semantics(
      container: true,
      label: 'Current meal: $count, $spoken',
      excludeSemantics: true,
      child: Text.rich(
        TextSpan(
          text: 'Meal · $count · ',
          children: [
            TextSpan(
              text: verdict,
              style: TextStyle(color: color, fontWeight: FontWeight.w700),
            ),
          ],
        ),
        style: style?.copyWith(fontFeatures: const [FontFeature.tabularFigures()]),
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
