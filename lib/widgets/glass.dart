import 'dart:ui' as ui;

import 'package:flutter/material.dart';

import '../theme/app_shapes.dart';
import '../theme/palette.dart';
import '../theme/tokens.dart';

// Boosted saturation (~1.95x) under the blur so colors behind the frost glow.
const List<double> _saturate = [
  1.7512, -0.6476, -0.1036, 0, 0, //
  -0.2488, 1.3524, -0.1036, 0, 0, //
  -0.2488, -0.6476, 1.8964, 0, 0, //
  0, 0, 0, 1, 0, //
];

/// Liquid Glass approximation: blur + saturation + tint + edge light-bend + rim + shadow.
class Glass extends StatelessWidget {
  const Glass({super.key, required this.child, this.shape, this.color});

  final Widget child;

  /// Defaults to the control shape of the key style.
  final OutlinedBorder? shape;

  /// Overrides the glass tint, for tinted (accent) glass.
  final Color? color;

  /// Soft lift shadow so glass surfaces separate cleanly from the backdrop.
  static List<BoxShadow> shadow(Palette p) => [
    BoxShadow(
      color: p.glassShadow,
      blurRadius: 16,
      spreadRadius: 0.5,
      offset: const Offset(0, 3),
    ),
  ];

  @override
  Widget build(BuildContext context) {
    final p = Palette.of(context);
    final border = shape ?? AppShapes.of(context).border(Radii.control);
    final baseTint = color ?? p.glass;
    final frostedTint = Color.alphaBlend(
      p.label.withValues(alpha: 0.045),
      baseTint,
    );

    return DecoratedBox(
      decoration: ShapeDecoration(shape: border, shadows: shadow(p)),
      child: ClipPath(
        clipper: ShapeBorderClipper(shape: border),
        // Shares one backdrop read with every other glass surface on screen
        // (BackdropGroup in main.dart).
        child: BackdropFilter.grouped(
          filter: ui.ImageFilter.compose(
            outer: ui.ImageFilter.blur(sigmaX: 34, sigmaY: 34),
            inner: const ColorFilter.matrix(_saturate),
          ),
          child: Stack(
            fit: StackFit.passthrough,
            children: [
              // Subtle light-bending / edge-reflection highlight along the glass border.
              Positioned.fill(
                child: IgnorePointer(
                  child: DecoratedBox(
                    decoration: ShapeDecoration(
                      gradient: LinearGradient(
                        begin: Alignment.topLeft,
                        end: Alignment.bottomRight,
                        colors: [
                          p.accent.withValues(alpha: 0.14),
                          Colors.transparent,
                          p.label2.withValues(alpha: 0.12),
                        ],
                        stops: const [0.0, 0.5, 1.0],
                      ),
                      shape: border.copyWith(
                        side: BorderSide(
                          color: p.glassRim.withValues(alpha: 0.9),
                          width: 1.2,
                        ),
                      ),
                    ),
                  ),
                ),
              ),
              DecoratedBox(
                decoration: ShapeDecoration(
                  color: frostedTint,
                  shape: border.copyWith(
                    side: BorderSide(color: p.glassRim, width: 1.0),
                  ),
                ),
                // Gives ink splashes a surface above the tint.
                child: Material(type: MaterialType.transparency, child: child),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
