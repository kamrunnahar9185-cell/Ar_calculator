import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/physics.dart';

import '../provider/preferences_provider.dart';
import '../theme/tokens.dart';

/// A key surface that darkens, morphs toward a rounded square, pops slightly,
/// and blooms a bubble from the touch point while pressed, then springs back.
class PressMorph extends StatefulWidget {
  const PressMorph({
    super.key,
    required this.label,
    required this.child,
    required this.onTap,
    required this.color,
    required this.pressColor,
    required this.shape,
    this.shadows = const [],
  });

  /// Spoken name for screen readers; the child's text is excluded.
  final String label;
  final Widget child;
  final VoidCallback onTap;
  final Color color;
  final Color pressColor;
  final ButtonShape shape;
  final List<BoxShadow> shadows;

  @override
  State<PressMorph> createState() => _PressMorphState();
}

class _PressMorphState extends State<PressMorph>
    with SingleTickerProviderStateMixin {
  static const double _pressedRadiusFactor = 0.28;
  static const double _roundedRadius = 19;
  static const double _squircleScale = 1.5;

  // Pop / scale tuning: slight press-down dip, springy pop back on release.
  static const double _pressDipScale = 0.94;
  static const double _bubbleMaxScale = 1.15;

  late final AnimationController _controller;
  Offset? _tapOrigin;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      lowerBound: -0.5,
      upperBound: 1.5,
    );
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _press(TapDownDetails details) {
    _tapOrigin = details.localPosition;
    _controller.animateTo(
      1.0,
      duration: Motion.quick,
      curve: Motion.enter,
    );
  }

  void _release() {
    _controller.animateWith(
      SpringSimulation(Motion.soft, _controller.value.clamp(0.0, 1.0), 0, 0),
    );
  }

  static ShapeBorder _border(ButtonShape shape, double radius) {
    final corners = BorderRadius.circular(radius);
    return switch (shape) {
      ButtonShape.squircle => RoundedSuperellipseBorder(borderRadius: corners),
      _ => RoundedRectangleBorder(borderRadius: corners),
    };
  }

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      label: widget.label,
      onTap: widget.onTap,
      excludeSemantics: true,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTapDown: _press,
        onTapUp: (_) => _release(),
        onTapCancel: _release,
        onTap: widget.onTap,
        child: LayoutBuilder(
          builder: (context, constraints) {
            final side = constraints.biggest.shortestSide;
            final half = side / 2;
            final restRadius = switch (widget.shape) {
              ButtonShape.round => half,
              ButtonShape.rounded => _roundedRadius,
              ButtonShape.squircle => _roundedRadius * _squircleScale,
            };
            final rest = _border(widget.shape, math.min(restRadius, half));
            final pressed = _border(widget.shape, side * _pressedRadiusFactor);

            return AnimatedBuilder(
              animation: _controller,
              child: widget.child,
              builder: (context, child) {
                final t = _controller.value.clamp(0.0, 1.25);
                final scale =
                    1.0 - ((1.0 - _pressDipScale) * t.clamp(0.0, 1.0));
                final currentShape = ShapeBorder.lerp(
                  rest,
                  pressed,
                  t.clamp(0.0, 1.0),
                )!;
                final origin =
                    _tapOrigin ??
                    Offset(
                      constraints.maxWidth.isFinite
                          ? constraints.maxWidth / 2
                          : half,
                      constraints.maxHeight.isFinite
                          ? constraints.maxHeight / 2
                          : half,
                    );

                return Transform.scale(
                  scale: scale,
                  child: DecoratedBox(
                    decoration: ShapeDecoration(
                      color: Color.lerp(
                        widget.color,
                        widget.pressColor,
                        t.clamp(0.0, 1.0),
                      ),
                      shape: currentShape,
                      shadows: widget.shadows,
                    ),
                    child: ClipPath(
                      clipper: _ShapeBorderClipper(currentShape),
                      child: CustomPaint(
                        foregroundPainter: _BubblePainter(
                          origin: origin,
                          progress: t,
                          maxRadius: side * _bubbleMaxScale,
                          color: Colors.white.withValues(
                            alpha: (0.28 * (1.0 - (t.clamp(0.0, 1.0) * 0.65)))
                                .clamp(0.0, 1.0),
                          ),
                        ),
                        child: child,
                      ),
                    ),
                  ),
                );
              },
            );
          },
        ),
      ),
    );
  }
}

class _ShapeBorderClipper extends CustomClipper<Path> {
  const _ShapeBorderClipper(this.shape);

  final ShapeBorder shape;

  @override
  Path getClip(Size size) => shape.getOuterPath(Offset.zero & size);

  @override
  bool shouldReclip(covariant _ShapeBorderClipper oldClipper) =>
      oldClipper.shape != shape;
}

class _BubblePainter extends CustomPainter {
  const _BubblePainter({
    required this.origin,
    required this.progress,
    required this.maxRadius,
    required this.color,
  });

  final Offset origin;
  final double progress;
  final double maxRadius;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    if (progress <= 0.001) return;
    final paint = Paint()
      ..color = color
      ..style = PaintingStyle.fill;
    canvas.drawCircle(origin, maxRadius * progress.clamp(0.0, 1.15), paint);
  }

  @override
  bool shouldRepaint(covariant _BubblePainter oldDelegate) =>
      oldDelegate.origin != origin ||
      oldDelegate.progress != progress ||
      oldDelegate.maxRadius != maxRadius ||
      oldDelegate.color != color;
}
