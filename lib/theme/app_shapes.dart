import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../provider/preferences_provider.dart';
import '../routes/routes.dart';
import '../screens/history_screen.dart';
import '../theme/app_icons.dart';
import '../theme/app_shapes.dart';
import '../theme/palette.dart';
import '../theme/tokens.dart';
import 'top_bar.dart';

/// The calculator's top bar: History in a left frosted-glass dock, and
/// Convert, Scientific toggle, and More in a right frosted-glass dock.
class MainAppBar extends ConsumerWidget implements PreferredSizeWidget {
  const MainAppBar({
    super.key,
    required this.showScientific,
    required this.onScientificToggle,
  });

  final bool showScientific;
  final VoidCallback onScientificToggle;

  @override
  Size get preferredSize => const Size.fromHeight(Tokens.topBarHeight);

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final p = Palette.of(context);
    final shape = ref.watch(preferencesProvider).buttonShape;

    return TopBar(
      leading: _GlassDock(
        shape: shape,
        child: TopBarAction(
          icon: AppIcons.history,
          tooltip: 'History',
          onPressed: () => Navigator.push(
            context,
            PageRouteBuilder<void>(
              opaque: false,
              barrierColor: Colors.transparent,
              settings: const RouteSettings(name: Routes.historyScreen),
              pageBuilder: (_, _, _) => const HistoryScreen(),
              transitionsBuilder: (_, animation, _, child) => SlideTransition(
                position: Tween(begin: const Offset(-1, 0), end: Offset.zero)
                    .chain(CurveTween(curve: Curves.easeOutCubic))
                    .animate(animation),
                child: child,
              ),
            ),
          ),
        ),
      ),
      trailing: _GlassDock(
        shape: shape,
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            TopBarAction(
              icon: AppIcons.convert,
              tooltip: 'Convert',
              onPressed: () =>
                  Navigator.pushNamed(context, Routes.unitConverterScreen),
            ),
            TopBarAction(
              icon: AppIcons.scientific,
              tooltip: 'Scientific functions',
              selected: showScientific,
              onPressed: onScientificToggle,
            ),
            PopupMenuButton<String>(
              tooltip: 'More options',
              padding: EdgeInsets.zero,
              position: PopupMenuPosition.under,
              onSelected: (route) => Navigator.pushNamed(context, route),
              itemBuilder: (context) => const [
                PopupMenuItem(
                  value: Routes.settingsScreen,
                  child: Text('Settings'),
                ),
                PopupMenuItem(value: Routes.aboutScreen, child: Text('About')),
              ],
              child: SizedBox.square(
                dimension: Tokens.control,
                child: Icon(AppIcons.more, size: 24, color: p.label2),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _GlassDock extends StatelessWidget {
  const _GlassDock({
    required this.shape,
    required this.child,
  });

  final ButtonShape shape;
  final Widget child;

  ShapeBorder _dockShape(double baseRadius) {
    return switch (shape) {
      ButtonShape.round => RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(baseRadius),
      ),
      ButtonShape.rounded => RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(baseRadius * 0.45),
      ),
      ButtonShape.squircle => RoundedSuperellipseBorder(
        borderRadius: BorderRadius.circular(baseRadius * 0.7),
      ),
    };
  }

  Clip _clipForShape(double baseRadius, Widget child) {
    final radius = switch (shape) {
      ButtonShape.round => BorderRadius.circular(baseRadius),
      ButtonShape.rounded => BorderRadius.circular(baseRadius * 0.45),
      ButtonShape.squircle => BorderRadius.circular(baseRadius * 0.7),
    };
    return ClipRRect(borderRadius: radius, child: child);
  }

  @override
  Widget build(BuildContext context) {
    final p = Palette.of(context);
    final isDark = Theme.of(context).brightness == Brightness.dark;
    const baseRadius = (Tokens.control + 4) / 2;
    final dockBorder = _dockShape(baseRadius);
    final rimColor = Colors.white.withValues(alpha: isDark ? 0.18 : 0.55);

    final glassFill = Color.lerp(
      p.cell,
      Colors.white,
      isDark ? 0.10 : 0.24,
    )!.withValues(alpha: isDark ? 0.56 : 0.68);

    // Ensures AppShapes extension stays subscribed for theme/shape updates.
    AppShapes.of(context);

    return _clipForShape(
      baseRadius,
      BackdropFilter(
        filter: ui.ImageFilter.blur(sigmaX: 14, sigmaY: 14),
        child: DecoratedBox(
          decoration: ShapeDecoration(
            color: glassFill,
            shape: dockBorder.copyWith(
              side: BorderSide(color: rimColor, width: 0.8),
            ),
            shadows: [
              BoxShadow(
                color: p.accent.withValues(alpha: isDark ? 0.16 : 0.10),
                blurRadius: 14,
                spreadRadius: -2,
              ),
            ],
          ),
          child: Padding(
            padding: const EdgeInsets.all(2),
            child: child,
          ),
        ),
      ),
    );
  }
}
