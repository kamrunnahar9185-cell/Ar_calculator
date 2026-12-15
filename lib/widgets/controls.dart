import 'dart:math' as math;

import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';

import '../theme/app_icons.dart';
import '../theme/app_shapes.dart';
import '../theme/palette.dart';
import '../theme/tokens.dart';

/// Segmented control: capsule track with a smooth gliding thumb. The track is
/// 40 dp tall; each segment's touch area is the full 48 dp row.
class PillSegmented<T> extends StatefulWidget {
  const PillSegmented({
    super.key,
    required this.segments,
    required this.selected,
    required this.onChanged,
  });

  /// Value to label, in display order.
  final Map<T, String> segments;
  final T selected;
  final ValueChanged<T> onChanged;

  @override
  State<PillSegmented<T>> createState() => _PillSegmentedState<T>();
}

class _PillSegmentedState<T> extends State<PillSegmented<T>>
    with SingleTickerProviderStateMixin {
  late final AnimationController _glideController = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 340),
  );

  late int _fromIndex;
  late int _toIndex;

  @override
  void initState() {
    super.initState();
    final keys = widget.segments.keys.toList();
    final idx = keys.indexOf(widget.selected);
    assert(idx >= 0, 'selected must be one of the segments');
    _fromIndex = math.max(0, idx);
    _toIndex = math.max(0, idx);
    _glideController.value = 1.0;
  }

  @override
  void didUpdateWidget(covariant PillSegmented<T> oldWidget) {
    super.didUpdateWidget(oldWidget);
    final keys = widget.segments.keys.toList();
    final nextIndex = keys.indexOf(widget.selected);
    assert(nextIndex >= 0, 'selected must be one of the segments');
    final safeNext = math.max(0, nextIndex);

    if (safeNext != _toIndex) {
      final currentPos = _currentInterpolatedIndex();
      _fromIndex = safeNext;
      _toIndex = safeNext;
      // Start smoothly from wherever the pill currently sits so rapid taps glide seamlessly.
      final span = (_toIndex - currentPos).abs();
      if (span > 0.001) {
        _fromIndex = safeNext;
        _glideController.duration = Duration(
          milliseconds: (280 + (span - 1).clamp(0, 3) * 65).round(),
        );
        _glideController.forward(from: 0);
      }
    }
  }

  double _currentInterpolatedIndex() {
    final t = Curves.easeOutCubic.transform(_glideController.value);
    return _fromIndex + (_toIndex - _fromIndex) * t;
  }

  @override
  void dispose() {
    _glideController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final p = Palette.of(context);
    final keys = widget.segments.keys.toList();
    final selectedIndex = keys.indexOf(widget.selected);
    assert(selectedIndex >= 0, 'selected must be one of the segments');
    final n = keys.length;
    final shapes = AppShapes.of(context);

    return SizedBox(
      height: Tokens.minTapTarget,
      child: Stack(
        alignment: Alignment.center,
        children: [
          Container(
            height: 40,
            padding: const EdgeInsets.all(2),
            decoration: ShapeDecoration(
              color: p.fill,
              shape: shapes.border(20),
            ),
            child: LayoutBuilder(
              builder: (context, constraints) {
                final trackWidth = constraints.maxWidth;
                final thumbWidth = n > 0 ? trackWidth / n : trackWidth;
                final targetOffset = selectedIndex * thumbWidth;

                return TweenAnimationBuilder<double>(
                  tween: Tween<double>(begin: targetOffset, end: targetOffset),
                  duration: const Duration(milliseconds: 340),
                  curve: Curves.easeOutCubic,
                  builder: (context, leftPx, _) {
                    final travelRatio = thumbWidth > 0
                        ? ((leftPx - targetOffset).abs() / thumbWidth).clamp(0.0, 1.0)
                        : 0.0;
                    // Subtle liquid pill stretch while gliding across segments.
                    final stretchX = 1.0 + (math.sin(travelRatio * math.pi) * 0.08);

                    return Align(
                      alignment: Alignment.centerLeft,
                      child: Transform.translate(
                        offset: Offset(leftPx, 0),
                        child: Transform.scale(
                          scaleX: stretchX,
                          scaleY: 1.0 - ((stretchX - 1.0) * 0.25),
                          alignment: Alignment.center,
                          child: SizedBox(
                            width: thumbWidth,
                            height: double.infinity,
                            child: DecoratedBox(
                              decoration: ShapeDecoration(
                                color: p.thumb,
                                shape: shapes.border(18),
                                shadows: [
                                  BoxShadow(
                                    color: p.keyShadow,
                                    blurRadius: 10,
                                    offset: const Offset(0, 3),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ),
                      ),
                    );
                  },
                );
              },
            ),
          ),
          Row(
            children: [
              for (final key in keys)
                Expanded(
                  child: Semantics(
                    button: true,
                    selected: key == widget.selected,
                    child: GestureDetector(
                      behavior: HitTestBehavior.opaque,
                      onTap: () => widget.onChanged(key),
                      child: Center(
                        child: AnimatedDefaultTextStyle(
                          duration: Motion.quick,
                          curve: Motion.enter,
                          style: TextStyle(
                            fontSize: 14,
                            fontWeight: key == widget.selected
                                ? FontWeight.w600
                                : FontWeight.w500,
                            color: p.label,
                          ),
                          child: Text(widget.segments[key]!),
                        ),
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ],
      ),
    );
  }
}

/// iOS-style switch (the Paper design uses it on Android too).
class AppSwitch extends StatelessWidget {
  const AppSwitch({super.key, required this.value, required this.onChanged});

  final bool value;
  final ValueChanged<bool>? onChanged;

  @override
  Widget build(BuildContext context) => CupertinoSwitch(
    value: value,
    onChanged: onChanged,
    activeTrackColor: Palette.of(context).accent,
  );
}

/// Grey capsule search field.
class SearchField extends StatelessWidget {
  const SearchField({
    super.key,
    required this.hint,
    this.controller,
    this.focusNode,
    this.onChanged,
  });

  final String hint;
  final TextEditingController? controller;
  final FocusNode? focusNode;
  final ValueChanged<String>? onChanged;

  @override
  Widget build(BuildContext context) {
    final p = Palette.of(context);
    return DecoratedBox(
      decoration: ShapeDecoration(
        color: p.fill,
        shape: AppShapes.of(context).border(Radii.control),
      ),
      child: TextField(
        controller: controller,
        focusNode: focusNode,
        onChanged: onChanged,
        textInputAction: TextInputAction.search,
        style: AppText.body.copyWith(color: p.label),
        decoration: InputDecoration(
          hintText: hint,
          hintStyle: AppText.body.copyWith(color: p.label2),
          prefixIcon: Icon(AppIcons.search, color: p.label2, size: 20),
          isDense: true,
          contentPadding: const EdgeInsets.symmetric(vertical: 13),
          border: InputBorder.none,
        ),
      ),
    );
  }
}
