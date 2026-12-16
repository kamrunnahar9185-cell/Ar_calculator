import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/physics.dart';

import '../provider/preferences_provider.dart';
import '../theme/palette.dart';
import '../theme/tokens.dart';

/// A key surface that morphs, lights up from the touch point with a lighter
/// accent glow, and pops with a noticeable spring bounce on release.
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

  // Noticeable dip on press, and a springy rebound past 1.0 on release.
  static const double _pressDipScale = 0.91;
  static const double _releaseBounceAmount = 0.11;
  static const double _bubbleMaxScale = 1.25;

  // Bouncier spring curve for the release rebound.
  static const SpringDescription _bouncySpring = SpringDescription(
    mass: 0.85,
    stiffness: 260,
    damping: 11.5,
  );

  late final AnimationController _controller;
  Offset? _tapOrigin;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController.unbounded(vsync: this, value: 0.0);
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
    final startValue = _controller.value.clamp(-0.4, 1.4);
    _controller.animateWith(
      SpringSimulation(_bouncySpring, startValue, 0.0, -2.4),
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
    final palette = Palette.of(context);
    final isDark = Theme.of(context).brightness == Brightness.dark;

    // Lighter accent tint: lifted toward light so it glows softly rather than
    // looking like a heavy/solid accent block or plain white/gray.
    final lightAccent = Color.lerp(
      palette.accent,
      Colors.white,
      isDark ? 0.45 : 0.36,
    )!;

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
                final raw = _controller.value;
                final pressProgress = raw.clamp(0.0, 1.0);

                // When `raw` dips below 0 during the spring rebound, the key
                // visibly bounces slightly larger than 1.0 before settling back.
                final reboundOvershoot = raw < 0.0
                    ? ((-raw).clamp(0.0, 0.6) * _releaseBounceAmount)
                    : 0.0;
                final scale =
                    1.0 -
                    ((1.0 - _pressDipScale) * pressProgress) +
                    reboundOvershoot;

                // Light-up intensity stays strong through press and lingers
                // softly during the bounce-back.
                final lightStrength = (pressProgress + (reboundOvershoot * 4.5))
                    .clamp(0.0, 1.0);

                final currentShape = ShapeBorder.lerp(
                  rest,
                  pressed,
                  pressProgress,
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

                final baseSurface = Color.lerp(
                  widget.color,
                  widget.pressColor,
                  pressProgress,
                )!;

                final surfaceColor = Color.lerp(
                  baseSurface,
                  lightAccent,
                  lightStrength * (isDark ? 0.24 : 0.18),
                )!;

                final combinedShadows = <BoxShadow>[
                  ...widget.shadows,
                  if (lightStrength > 0.01)
                    BoxShadow(
                      color: lightAccent.withValues(
                        alpha: lightStrength * (isDark ? 0.34 : 0.24),
                      ),
                      blurRadius: 14 * lightStrength,
                      spreadRadius: 1.2 * lightStrength,
                      offset: const Offset(0, 2),
                    ),
                ];

                final glowBorderSide = lightStrength > 0.02
                    ? BorderSide(
                        color: lightAccent.withValues(
                          alpha: lightStrength * (isDark ? 0.52 : 0.40),
                        ),
                        width: 1.2,
                      )
                    : BorderSide.none;

                return Transform.scale(
                  scale: scale,
                  child: DecoratedBox(
                    decoration: ShapeDecoration(
                      color: surfaceColor,
                      shape: _withSide(currentShape, glowBorderSide),
                      shadows: combinedShadows,
                    ),
                    child: ClipPath(
                      clipper: _ShapeBorderClipper(currentShape),
                      child: CustomPaint(
                        foregroundPainter: _BubblePainter(
                          origin: origin,
                          progress: lightStrength,
                          maxRadius: side * _bubbleMaxScale,
                          innerColor: lightAccent.withValues(
                            alpha: lightStrength * (isDark ? 0.36 : 0.28),
                          ),
                          outerColor: lightAccent.withValues(
                            alpha: lightStrength * (isDark ? 0.12 : 0.08),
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

  static ShapeBorder _withSide(ShapeBorder shape, BorderSide side) {
    if (side == BorderSide.none) return shape;
    if (shape is RoundedSuperellipseBorder) {
      return shape.copyWith(side: side);
    }
    if (shape is RoundedRectangleBorder) {
      return shape.copyWith(side: side);
    }
    return shape;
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
    required this.innerColor,
    required this.outerColor,
  });

  final Offset origin;
  final double progress;
  final double maxRadius;
  final Color innerColor;
  final Color outerColor;

  @override
  void paint(Canvas canvas, Size size) {
    if (progress <= 0.001) return;
    final radius = (maxRadius * progress.clamp(0.0, 1.2)).clamp(1.0, double.infinity);
    final rect = Rect.fromCircle(center: origin, radius: radius);
    final paint = Paint()
      ..shader = RadialGradient(
        colors: [
          innerColor,
          outerColor,
          Colors.transparent,
        ],
        stops: const [0.0, 0.55, 1.0],
      ).createShader(rect);
    canvas.drawCircle(origin, radius, paint);
  }

  @override
  bool shouldRepaint(covariant _BubblePainter oldDelegate) =>
      oldDelegate.origin != origin ||
      oldDelegate.progress != progress ||
      oldDelegate.maxRadius != maxRadius ||
      oldDelegate.innerColor != innerColor ||
      oldDelegate.outerColor != outerColor;
}
