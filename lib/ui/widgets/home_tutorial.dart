import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

/// The Home widgets the tutorial points at. [HomePage] attaches the keys and
/// the tutorial reads their positions back.
class HomeTutorialTargets {
  final GlobalKey weightButton = GlobalKey(debugLabel: 'tutorial weight');
  final GlobalKey biteButton = GlobalKey(debugLabel: 'tutorial bite');
  final GlobalKey heatmap = GlobalKey(debugLabel: 'tutorial heatmap');
}

class _Step {
  const _Step(this.title, this.body, {required this.round});

  final String title;
  final String body;

  /// Whether the spotlight is a stadium or circle rather than a rounded box.
  final bool round;
}

const List<_Step> _steps = [
  _Step(
    'Weigh in each morning',
    'Tap Log weight right after you wake up. One weigh-in a day is enough.',
    round: true,
  ),
  _Step(
    'Tap once per bite',
    'Tap the big button each time you take a bite. The ring shows when the '
        'next bite is due.',
    round: true,
  ),
  _Step(
    'Watch your week',
    "Each square compares a week's average weight with the week before. "
        'Green means it went down, red means it went up.',
    round: false,
  ),
];

/// A first-run walkthrough of Home: one card per [_steps] entry, each pointing
/// at its widget through a spotlight cut out of a scrim. Cards change with
/// Next, Back or a horizontal swipe; Skip and Done both call [onClose].
///
/// Laid over the whole shell, so nothing underneath takes a tap meanwhile.
class HomeTutorial extends StatefulWidget {
  const HomeTutorial({super.key, required this.targets, required this.onClose});

  final HomeTutorialTargets targets;
  final VoidCallback onClose;

  @override
  State<HomeTutorial> createState() => _HomeTutorialState();
}

class _HomeTutorialState extends State<HomeTutorial> {
  final PageController _controller = PageController();

  /// Each step's target in this widget's coordinates, or null where the target
  /// isn't on screen. Null as a whole until the first measurement.
  List<Rect?>? _rects;

  List<GlobalKey> get _keys => [
    widget.targets.weightButton,
    widget.targets.biteButton,
    widget.targets.heatmap,
  ];

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _measure() {
    if (!mounted) return;
    final self = context.findRenderObject() as RenderBox?;
    if (self == null || !self.hasSize) return;
    final rects = [for (final key in _keys) _rectOf(key.currentContext, self)];
    if (_rects == null || !_sameRects(rects, _rects!)) {
      setState(() => _rects = rects);
    }
  }

  static Rect? _rectOf(BuildContext? target, RenderBox self) {
    final box = target?.findRenderObject() as RenderBox?;
    if (box == null || !box.attached || !box.hasSize) return null;
    final topLeft = self.globalToLocal(box.localToGlobal(Offset.zero));
    return topLeft & box.size;
  }

  static bool _sameRects(List<Rect?> a, List<Rect?> b) {
    for (var i = 0; i < a.length; i++) {
      if (a[i] != b[i]) return false;
    }
    return true;
  }

  void _previous() => _controller.previousPage(
    duration: const Duration(milliseconds: 300),
    curve: Curves.easeOutCubic,
  );

  void _next() => _controller.nextPage(
    duration: const Duration(milliseconds: 300),
    curve: Curves.easeOutCubic,
  );

  @override
  Widget build(BuildContext context) {
    // Re-measured after every build, and a resize rebuilds, so the spotlight
    // follows its target.
    MediaQuery.sizeOf(context);
    WidgetsBinding.instance.addPostFrameCallback((_) => _measure());
    final rects = _rects;

    return BlockSemantics(
      child: Material(
        type: MaterialType.transparency,
        // Swallows taps the cards don't take, the spotlight's included.
        child: ColoredBox(
          color: Colors.transparent,
          child: rects == null
              ? const SizedBox.expand()
              : Stack(
                  fit: StackFit.expand,
                  children: [
                    AnimatedBuilder(
                      animation: _controller,
                      builder: (context, _) => CustomPaint(
                        painter: _ScrimPainter(_spotlight(rects)),
                      ),
                    ),
                    PageView.builder(
                      controller: _controller,
                      itemCount: _steps.length,
                      itemBuilder: (context, index) =>
                          _placeCard(index, rects[index]),
                    ),
                  ],
                ),
        ),
      ),
    );
  }

  /// The hole between the steps on either side of the current scroll offset,
  /// so it glides from one target to the next as the cards are swiped.
  RRect? _spotlight(List<Rect?> rects) {
    final page = _controller.hasClients && _controller.position.haveDimensions
        ? _controller.page ?? 0
        : 0.0;
    final from = page.floor().clamp(0, _steps.length - 1);
    final to = page.ceil().clamp(0, _steps.length - 1);
    final t = page - from;
    final a = _hole(from, rects[from]);
    final b = _hole(to, rects[to]);
    if (a == null || b == null) return t < 0.5 ? a : b;
    return RRect.lerp(a, b, t);
  }

  RRect? _hole(int index, Rect? target) {
    if (target == null) return null;
    final rect = target.inflate(8);
    final radius = _steps[index].round ? rect.shortestSide / 2 : 16.0;
    return RRect.fromRectAndRadius(rect, Radius.circular(radius));
  }

  /// The card for step [index]: under its target when that sits in the top
  /// half, otherwise over it, with an arrow pointing at its centre. It is kept
  /// on screen even when the target is not, so its buttons stay reachable.
  Widget _placeCard(int index, Rect? target) {
    return LayoutBuilder(
      builder: (context, constraints) {
        const margin = 16.0;
        const gap = 14.0;
        final size = constraints.biggest;
        final cardWidth = math.min(size.width - 2 * margin, 360.0);
        final card = _TutorialCard(
          index: index,
          onNext: _next,
          onBack: _previous,
          onClose: widget.onClose,
        );
        if (target == null) {
          return Center(
            child: SizedBox(width: cardWidth, child: card),
          );
        }

        final left = (target.center.dx - cardWidth / 2).clamp(
          margin,
          size.width - margin - cardWidth,
        );
        final arrowX = (target.center.dx - left - _Arrow.width / 2).clamp(
          20.0,
          cardWidth - 20.0 - _Arrow.width,
        );
        final below = target.center.dy < size.height / 2;
        final arrow = Padding(
          padding: EdgeInsets.only(left: arrowX),
          child: _Arrow(up: below),
        );
        final column = Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: below ? [arrow, card] : [card, arrow],
        );

        final padding = MediaQuery.paddingOf(context);
        return CustomSingleChildLayout(
          delegate: _CardPlacement(
            left: left,
            width: cardWidth,
            anchorY: below ? target.bottom + gap : target.top - gap,
            below: below,
            minY: padding.top + margin,
            maxY: size.height - padding.bottom - margin,
          ),
          child: column,
        );
      },
    );
  }
}

/// Puts the card's top at [anchorY] when [below] its target, or its bottom
/// there otherwise, then pulls it back inside [minY]..[maxY]: Home can scroll
/// a target out of view, and the scrim stops the user scrolling it back.
class _CardPlacement extends SingleChildLayoutDelegate {
  _CardPlacement({
    required this.left,
    required this.width,
    required this.anchorY,
    required this.below,
    required this.minY,
    required this.maxY,
  });

  final double left;
  final double width;
  final double anchorY;
  final bool below;
  final double minY;
  final double maxY;

  @override
  BoxConstraints getConstraintsForChild(BoxConstraints constraints) =>
      BoxConstraints.tightFor(width: width);

  @override
  Offset getPositionForChild(Size size, Size childSize) {
    final top = below ? anchorY : anchorY - childSize.height;
    final highest = math.max(minY, maxY - childSize.height);
    return Offset(left, top.clamp(minY, highest));
  }

  @override
  bool shouldRelayout(_CardPlacement old) =>
      old.left != left ||
      old.width != width ||
      old.anchorY != anchorY ||
      old.below != below ||
      old.minY != minY ||
      old.maxY != maxY;
}

class _TutorialCard extends StatelessWidget {
  const _TutorialCard({
    required this.index,
    required this.onNext,
    required this.onBack,
    required this.onClose,
  });

  final int index;
  final VoidCallback onNext;
  final VoidCallback onBack;
  final VoidCallback onClose;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final step = _steps[index];
    final isLast = index == _steps.length - 1;
    final secondary = TextButton.styleFrom(
      foregroundColor: theme.colorScheme.onSurfaceVariant,
      visualDensity: VisualDensity.compact,
    );

    return Material(
      color: theme.colorScheme.surface,
      elevation: 8,
      borderRadius: BorderRadius.circular(20),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(12, 18, 12, 10),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 8),
              child: Text(
                step.title,
                style: theme.textTheme.titleMedium?.copyWith(
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
            const SizedBox(height: 6),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 8),
              child: Text(
                step.body,
                style: theme.textTheme.bodyMedium?.copyWith(
                  color: theme.colorScheme.onSurfaceVariant,
                ),
              ),
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                // Kept in the layout on the first card, unseen and inert, so
                // the dots don't shift between cards.
                Visibility(
                  visible: index > 0,
                  maintainSize: true,
                  maintainAnimation: true,
                  maintainState: true,
                  child: TextButton(
                    style: secondary,
                    onPressed: onBack,
                    child: const Text('Back'),
                  ),
                ),
                const SizedBox(width: 4),
                _ProgressDots(index: index, count: _steps.length),
                const Spacer(),
                if (!isLast)
                  TextButton(
                    style: secondary,
                    onPressed: onClose,
                    child: const Text('Skip'),
                  ),
                const SizedBox(width: 4),
                FilledButton(
                  onPressed: isLast ? onClose : onNext,
                  child: Text(isLast ? 'Done' : 'Next'),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _ProgressDots extends StatelessWidget {
  const _ProgressDots({required this.index, required this.count});

  final int index;
  final int count;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Semantics(
      label: '${index + 1} of $count',
      excludeSemantics: true,
      child: Row(
        mainAxisSize: MainAxisSize.min,
        spacing: 6,
        children: [
          for (var i = 0; i < count; i++)
            Container(
              width: i == index ? 18 : 8,
              height: 8,
              decoration: BoxDecoration(
                color: i == index ? colors.primary : colors.outlineVariant,
                borderRadius: BorderRadius.circular(4),
              ),
            ),
        ],
      ),
    );
  }
}

/// The notch joining a card to its target.
class _Arrow extends StatelessWidget {
  const _Arrow({required this.up});

  static const double width = 20;
  static const double height = 10;

  final bool up;

  @override
  Widget build(BuildContext context) {
    return CustomPaint(
      size: const Size(width, height),
      painter: _ArrowPainter(
        color: Theme.of(context).colorScheme.surface,
        up: up,
      ),
    );
  }
}

class _ArrowPainter extends CustomPainter {
  _ArrowPainter({required this.color, required this.up});

  final Color color;
  final bool up;

  @override
  void paint(Canvas canvas, Size size) {
    final path = up
        ? (Path()
            ..moveTo(0, size.height)
            ..lineTo(size.width / 2, 0)
            ..lineTo(size.width, size.height))
        : (Path()
            ..moveTo(0, 0)
            ..lineTo(size.width / 2, size.height)
            ..lineTo(size.width, 0));
    canvas.drawPath(path..close(), Paint()..color = color);
  }

  @override
  bool shouldRepaint(_ArrowPainter old) => old.color != color || old.up != up;
}

class _ScrimPainter extends CustomPainter {
  _ScrimPainter(this.hole);

  final RRect? hole;

  @override
  void paint(Canvas canvas, Size size) {
    final scrim = Path()..addRect(Offset.zero & size);
    final hole = this.hole;
    if (hole != null) {
      scrim
        ..addRRect(hole)
        ..fillType = PathFillType.evenOdd;
    }
    canvas.drawPath(
      scrim,
      Paint()..color = Colors.black.withValues(alpha: 0.6),
    );
    if (hole != null) {
      canvas.drawRRect(
        hole,
        Paint()
          ..color = Colors.white.withValues(alpha: 0.8)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2,
      );
    }
  }

  @override
  bool shouldRepaint(_ScrimPainter old) => old.hole != hole;
}
