import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../theme/app_shapes.dart';
import '../theme/palette.dart';
import '../theme/tokens.dart';
import '../utils/glyphs.dart';
import '../utils/text_editing.dart';

/// The calculator display: earlier equations stacked on top, then the
/// right-aligned expression with a caret and the result below it. In
/// scientific mode [angleUnit] shows a DEG/RAD capsule at the top left.
class CalcDisplay extends StatelessWidget {
  final TextEditingController controller;
  final String result;

  /// Evaluated equations, oldest first.
  final List<String> tape;

  /// Index into [tape] being edited in place; it shows the caret.
  final int? editing;

  /// A stacked equation was tapped, by index into [tape].
  final ValueChanged<int>? onTapeTap;

  /// The expression holds a result from `=`; show it as the result.
  final bool evaluated;
  final String? angleUnit;
  final bool compact;

  const CalcDisplay({
    super.key,
    required this.controller,
    required this.result,
    this.tape = const [],
    this.editing,
    this.onTapeTap,
    this.evaluated = false,
    this.angleUnit,
    this.compact = false,
  });

  @override
  Widget build(BuildContext context) {
    final p = Palette.of(context);
    final scientific = angleUnit != null;
    final shown = evaluated ? controller.text : result;
    final baseResultStyle = scientific || compact
        ? Numerals.displayCompact
        : Numerals.display;
    final scaledResultSize = (baseResultStyle.fontSize ?? 48) / 1.1;

    return _AccentTopGlow(
      accentColor: p.accent,
      seed: Object.hash(scientific, compact, evaluated),
      child: Container(
        width: double.infinity,
        padding: EdgeInsets.symmetric(
          horizontal: 28,
          vertical: compact ? 6 : 12,
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            if (scientific)
              Align(
                alignment: Alignment.centerLeft,
                child: _AngleCapsule(
                  label: angleUnit!,
                  color: p.fill,
                  textColor: p.label2,
                ),
              ),
            Expanded(
              child: _TapeRoller(
                controller: controller,
                lines: [
                  for (final (i, line) in tape.indexed)
                    displayGlyphs(i == editing ? controller.text : line),
                  if (editing == null && !evaluated)
                    displayGlyphs(controller.text),
                ],
                caret: editing ?? (evaluated ? null : tape.length),
                focus: editing ?? (evaluated ? tape.length - 1 : tape.length),
                onTap: (i) {
                  if (i < tape.length) onTapeTap?.call(i);
                },
              ),
            ),
            const SizedBox(height: 4),
            AnimatedSwitcher(
              duration: Motion.quick,
              switchInCurve: Motion.enter,
              switchOutCurve: Motion.exit,
              transitionBuilder: (child, animation) => FadeTransition(
                opacity: animation,
                child: SlideTransition(
                  position: Tween<Offset>(
                    begin: const Offset(0, 0.12),
                    end: Offset.zero,
                  ).animate(animation),
                  child: child,
                ),
              ),
              child: FittedBox(
                key: ValueKey<String>(shown),
                fit: BoxFit.scaleDown,
                alignment: Alignment.centerRight,
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 4,
                    vertical: 2,
                  ),
                  child: Text(
                    displayGlyphs(shown),
                    maxLines: 1,
                    style: baseResultStyle.copyWith(
                      fontSize: scaledResultSize,
                      color: p.label,
                      shadows: [
                        Shadow(
                          color: p.accent.withValues(alpha: 0.35),
                          blurRadius: 10,
                          offset: Offset.zero,
                        ),
                      ],
                    ),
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

/// Soft circular radial glow in the active accent color from a random top side
/// (top-left or top-right), smoothly fading outward across the display.
class _AccentTopGlow extends StatefulWidget {
  const _AccentTopGlow({
    required this.accentColor,
    required this.child,
    this.seed,
  });

  final Color accentColor;
  final Widget child;
  final Object? seed;

  @override
  State<_AccentTopGlow> createState() => _AccentTopGlowState();
}

class _AccentTopGlowState extends State<_AccentTopGlow> {
  final math.Random _rng = math.Random();
  late Alignment _origin;

  @override
  void initState() {
    super.initState();
    _origin = _pickRandomTopSide();
  }

  @override
  void didUpdateWidget(covariant _AccentTopGlow oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.seed != widget.seed) {
      _origin = _pickRandomTopSide();
    }
  }

  Alignment _pickRandomTopSide() {
    final fromRight = _rng.nextBool();
    final x = fromRight
        ? (0.76 + _rng.nextDouble() * 0.24)
        : (-1.0 + _rng.nextDouble() * 0.24);
    final y = -1.0 + _rng.nextDouble() * 0.14;
    return Alignment(x, y);
  }

  @override
  Widget build(BuildContext context) {
    final glowColor = widget.accentColor.withValues(alpha: 0.22);

    return Stack(
      fit: StackFit.passthrough,
      children: [
        Positioned.fill(
          child: IgnorePointer(
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 520),
              curve: Curves.easeOutCubic,
              decoration: BoxDecoration(
                gradient: RadialGradient(
                  center: _origin,
                  radius: 0.78,
                  colors: [
                    glowColor,
                    glowColor.withValues(alpha: 0.09),
                    Colors.transparent,
                  ],
                  stops: const [0.0, 0.45, 1.0],
                ),
              ),
            ),
          ),
        ),
        widget.child,
      ],
    );
  }
}

class _AngleCapsule extends StatelessWidget {
  const _AngleCapsule({
    required this.label,
    required this.color,
    required this.textColor,
  });

  final String label;
  final Color color;
  final Color textColor;

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 28,
      padding: const EdgeInsets.symmetric(horizontal: 12),
      decoration: ShapeDecoration(
        color: color,
        shape: AppShapes.of(context).border(28 / 2),
      ),
      child: Center(
        widthFactor: 1,
        child: Text(
          label,
          style: AppText.footnote.copyWith(
            fontWeight: FontWeight.w600,
            color: textColor,
          ),
        ),
      ),
    );
  }
}

/// Equations on a 3D drum, oldest first. The [focus] line sits at the front;
/// the others roll away over the top and can be scrolled into view.
class _TapeRoller extends StatefulWidget {
  const _TapeRoller({
    required this.lines,
    required this.focus,
    this.caret,
    this.onTap,
    this.controller,
  });

  final List<String> lines;
  final int focus;

  /// The line being typed into, if any.
  final int? caret;
  final ValueChanged<int>? onTap;
  final TextEditingController? controller;

  @override
  State<_TapeRoller> createState() => _TapeRollerState();
}

class _TapeRollerState extends State<_TapeRoller> {
  static const double _itemExtent = 44;

  late final FixedExtentScrollController _controller =
      FixedExtentScrollController(initialItem: math.max(0, widget.focus));

  @override
  void didUpdateWidget(_TapeRoller oldWidget) {
    super.didUpdateWidget(oldWidget);
    final lines = widget.lines;
    final focus = widget.focus;
    // A new line, a new focus or typing brings the focused line to the front.
    final changed =
        focus != oldWidget.focus ||
        lines.length != oldWidget.lines.length ||
        focus >= oldWidget.lines.length ||
        lines[focus] != oldWidget.lines[focus];
    if (changed) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted || !_controller.hasClients) return;
        _controller.animateToItem(
          focus,
          duration: Motion.gentle,
          curve: Motion.enter,
        );
      });
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    // The wheel centers its selected item and recedes toward its own middle.
    // Doubling it and clipping the lower and right halves puts the front item
    // next to the result and makes lines recede straight back along the right.
    return LayoutBuilder(
      builder: (context, box) => ClipRect(
        child: OverflowBox(
          alignment: Alignment.topLeft,
          minWidth: box.maxWidth * 2,
          maxWidth: box.maxWidth * 2,
          minHeight: 0,
          maxHeight: math.max(0, box.maxHeight * 2 - _itemExtent),
          child: _wheel(Palette.of(context), box.maxWidth),
        ),
      ),
    );
  }

  Widget _wheel(Palette p, double width) {
    final baseExpr = Numerals.expression;
    final style = baseExpr.copyWith(
      fontSize: (baseExpr.fontSize ?? 24) * 1.1,
      color: p.label2,
    );
    return ListWheelScrollView.useDelegate(
      controller: _controller,
      itemExtent: _itemExtent,
      diameterRatio: 1.4,
      perspective: 0.006,
      overAndUnderCenterOpacity: 0.5,
      physics: const FixedExtentScrollPhysics(),
      childDelegate: ListWheelChildBuilderDelegate(
        childCount: widget.lines.length,
        builder: (context, i) {
          final isActive = i == widget.caret && widget.controller != null;
          return Padding(
            padding: EdgeInsets.only(right: width),
            child: isActive
                ? Align(
                    alignment: Alignment.centerRight,
                    child: _ActiveExpressionLine(
                      controller: widget.controller!,
                      style: style,
                      accentColor: p.accent,
                      maxWidth: width,
                    ),
                  )
                : GestureDetector(
                    behavior: HitTestBehavior.opaque,
                    onTap: () => widget.onTap?.call(i),
                    child: Align(
                      alignment: Alignment.centerRight,
                      child: FittedBox(
                        fit: BoxFit.scaleDown,
                        child: Text(widget.lines[i], maxLines: 1, style: style),
                      ),
                    ),
                  ),
          );
        },
      ),
    );
  }
}

class _ActiveExpressionLine extends StatefulWidget {
  const _ActiveExpressionLine({
    required this.controller,
    required this.style,
    required this.accentColor,
    required this.maxWidth,
  });

  final TextEditingController controller;
  final TextStyle style;
  final Color accentColor;
  final double maxWidth;

  @override
  State<_ActiveExpressionLine> createState() => _ActiveExpressionLineState();
}

class _ActiveExpressionLineState extends State<_ActiveExpressionLine>
    with SingleTickerProviderStateMixin {
  late final AnimationController _popController = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 190),
  );
  late final Animation<double> _popCurve = CurvedAnimation(
    parent: _popController,
    curve: Curves.easeOutBack,
  );
  String _lastGlyphs = '';

  @override
  void initState() {
    super.initState();
    _lastGlyphs = displayGlyphs(widget.controller.text);
    widget.controller.addListener(_handleTextChange);
  }

  @override
  void didUpdateWidget(covariant _ActiveExpressionLine oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.controller != widget.controller) {
      oldWidget.controller.removeListener(_handleTextChange);
      _lastGlyphs = displayGlyphs(widget.controller.text);
      widget.controller.addListener(_handleTextChange);
    }
  }

  void _handleTextChange() {
    final currentGlyphs = displayGlyphs(widget.controller.text);
    if (currentGlyphs == _lastGlyphs) return;
    _lastGlyphs = currentGlyphs;

    // Skip pop on the '444-44' preset; pop subtly on other typed expressions.
    final isExcludedPreset = currentGlyphs == '444-44';
    if (currentGlyphs.isNotEmpty && !isExcludedPreset) {
      _popController.forward(from: 0);
    }
  }

  @override
  void dispose() {
    widget.controller.removeListener(_handleTextChange);
    _popController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: widget.controller,
      builder: (context, _) {
        final text = widget.controller.text;
        final glyphs = displayGlyphs(text);
        final cursor = caretOffset(widget.controller).clamp(0, glyphs.length);
        final before = glyphs.substring(0, cursor);
        final after = glyphs.substring(cursor);

        return SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          reverse: true,
          child: ConstrainedBox(
            constraints: BoxConstraints(
              minWidth: widget.maxWidth,
              minHeight: 44,
            ),
            child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTapUp: (details) {
                final painter = TextPainter(
                  text: TextSpan(text: glyphs, style: widget.style),
                  textDirection: TextDirection.ltr,
                )..layout();
                final textOffset = painter.width < widget.maxWidth
                    ? widget.maxWidth - painter.width
                    : 0.0;
                final textLocalOffset = Offset(
                  details.localPosition.dx - textOffset,
                  details.localPosition.dy,
                );
                final pos = painter.getPositionForOffset(textLocalOffset);
                widget.controller.selection = TextSelection.collapsed(
                  offset: pos.offset,
                );
                painter.dispose();
              },
              child: Align(
                alignment: Alignment.centerRight,
                child: AnimatedBuilder(
                  animation: _popCurve,
                  builder: (context, child) {
                    // Toned-down Material-style pop: subtle scale + tiny lift.
                    final t = _popCurve.value.clamp(0.0, 1.15);
                    final scale = 1.0 + ((t <= 1.0 ? t : (2.0 - t)) * 0.045);
                    final lift = (t <= 1.0 ? t : (2.0 - t)) * -2.0;

                    return Transform.translate(
                      offset: Offset(0, lift),
                      child: Transform.scale(
                        scale: scale,
                        alignment: Alignment.centerRight,
                        child: child,
                      ),
                    );
                  },
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.center,
                    children: [
                      Text(before, style: widget.style, maxLines: 1),
                      Container(
                        width: 2,
                        height: 31,
                        margin: const EdgeInsets.symmetric(horizontal: 1),
                        color: widget.accentColor,
                      ),
                      Text(after, style: widget.style, maxLines: 1),
                    ],
                  ),
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}
