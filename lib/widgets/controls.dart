import 'dart:math' as math;

import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';

import '../theme/app_icons.dart';
import '../theme/app_shapes.dart';
import '../theme/palette.dart';
import '../theme/tokens.dart';

/// Segmented control: capsule/shaped track with a smooth gliding thumb.
/// The track is 40 dp tall; each segment's touch area is the full 48 dp row.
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
    duration: const Duration(milliseconds: 300),
  );

  late Animation<double> _indexCurve;
  double _fromIndexPos = 0.0;
  double _toIndexPos = 0.0;
  bool _isDragging = false;
  double? _dragFractionPos;
  double _dragStartLocalX = 0.0;
  double _dragStartFraction = 0.0;
  double _lastTrackWidth = 0.0;

  List<T> get _keys => widget.segments.keys.toList();

  int _indexFor(T value) {
    final idx = _keys.indexOf(value);
    assert(idx >= 0, 'selected must be one of the segments');
    return math.max(0, idx);
  }

  double _currentIndexPos() {
    if (_isDragging && _dragFractionPos != null) {
      return _dragFractionPos!;
    }
    if (!_glideController.isAnimating) {
      return _toIndexPos;
    }
    return _indexCurve.value;
  }

  void _animateToIndex(int targetIndex, {int extraMillis = 0}) {
    final startPos = _currentIndexPos();
    final endPos = targetIndex.toDouble();
    _fromIndexPos = startPos;
    _toIndexPos = endPos;

    final distance = (endPos - startPos).abs();
    if (distance < 0.0001) {
      _glideController.stop();
      _glideController.value = 1.0;
      setState(() {});
      return;
    }

    final durationMs = (240 + (distance - 1).clamp(0.0, 3.0) * 60 + extraMillis)
        .round();
    _glideController.duration = Duration(milliseconds: durationMs);
    _indexCurve = CurvedAnimation(
      parent: _glideController,
      curve: Curves.easeOutCubic,
    );
    _glideController.forward(from: 0.0);
  }

  @override
  void initState() {
    super.initState();
    final initialIdx = _indexFor(widget.selected).toDouble();
    _fromIndexPos = initialIdx;
    _toIndexPos = initialIdx;
    _indexCurve = AlwaysStoppedAnimation<double>(initialIdx);
    _glideController.value = 1.0;
    _glideController.addListener(() {
      if (mounted) {
        setState(() {});
      }
    });
  }

  @override
  void didUpdateWidget(covariant PillSegmented<T> oldWidget) {
    super.didUpdateWidget(oldWidget);
    final nextIdx = _indexFor(widget.selected);
    if (!_isDragging && nextIdx.toDouble() != _toIndexPos) {
      _animateToIndex(nextIdx);
    }
  }

  @override
  void dispose() {
    _glideController.dispose();
    super.dispose();
  }

  void _commitSelection(int index) {
    final keys = _keys;
    if (index < 0 || index >= keys.length) return;
    final chosen = keys[index];
    _animateToIndex(index);
    if (chosen != widget.selected) {
      widget.onChanged(chosen);
    }
  }

  @override
  Widget build(BuildContext context) {
    final p = Palette.of(context);
    final keys = _keys;
    final count = keys.length;
    if (count == 0) return const SizedBox.shrink();

    _indexFor(widget.selected);
    final shapes = AppShapes.of(context);
    final activePos = _currentIndexPos().clamp(0.0, (count - 1).toDouble());
    final highlightedIndex = activePos.round().clamp(0, count - 1);

    return SizedBox(
      height: Tokens.minTapTarget,
      child: LayoutBuilder(
        builder: (context, constraints) {
          final outerWidth = constraints.maxWidth.isFinite
              ? constraints.maxWidth
              : 300.0;
          const double trackPadding = 2.0;
          final innerWidth = math.max(0.0, outerWidth - trackPadding * 2);
          _lastTrackWidth = innerWidth;
          final thumbWidth = count > 0 ? innerWidth / count : innerWidth;
          final maxThumbLeft = math.max(0.0, innerWidth - thumbWidth);

          final normalizedFraction = count > 1
              ? (activePos / (count - 1)).clamp(0.0, 1.0)
              : 0.0;
          final leftPx = normalizedFraction * maxThumbLeft;

          final velocityFactor = _glideController.isAnimating
              ? (math.sin(_glideController.value * math.pi) * 0.07)
              : (_isDragging ? 0.03 : 0.0);
          final stretchX = 1.0 + velocityFactor;
          final stretchY = 1.0 - (velocityFactor * 0.28);

          return GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTapUp: (details) {
              if (thumbWidth <= 0) return;
              final localX = (details.localPosition.dx - trackPadding)
                  .clamp(0.0, math.max(0.0, innerWidth - 0.001));
              final tappedIdx = (localX / thumbWidth).floor().clamp(0, count - 1);
              _commitSelection(tappedIdx);
            },
            onHorizontalDragStart: (details) {
              if (maxThumbLeft <= 0 || count <= 1) return;
              _glideController.stop();
              _isDragging = true;
              _dragStartLocalX = details.localPosition.dx;
              _dragStartFraction = _currentIndexPos().clamp(0.0, (count - 1).toDouble());
              _dragFractionPos = _dragStartFraction;
              setState(() {});
            },
            onHorizontalDragUpdate: (details) {
              if (!_isDragging || maxThumbLeft <= 0 || count <= 1) return;
              final dx = details.localPosition.dx - _dragStartLocalX;
              final deltaIndex = (dx / maxThumbLeft) * (count - 1);
              _dragFractionPos = (_dragStartFraction + deltaIndex)
                  .clamp(0.0, (count - 1).toDouble());
              setState(() {});
            },
            onHorizontalDragEnd: (details) {
              if (!_isDragging || count <= 1) return;
              final currentPos = _dragFractionPos ?? _toIndexPos;
              final vx = details.primaryVelocity ?? 0.0;
              final flingBias = _lastTrackWidth > 0
                  ? (vx / _lastTrackWidth) * 0.22
                  : 0.0;
              final projectedPos = (currentPos + flingBias)
                  .clamp(0.0, (count - 1).toDouble());
              final targetIdx = projectedPos.round().clamp(0, count - 1);

              _isDragging = false;
              _dragFractionPos = null;
              _fromIndexPos = currentPos;
              _commitSelection(targetIdx);
            },
            onHorizontalDragCancel: () {
              if (!_isDragging) return;
              final currentPos = _dragFractionPos ?? _toIndexPos;
              _isDragging = false;
              _dragFractionPos = null;
              _fromIndexPos = currentPos;
              _animateToIndex(_toIndexPos.round().clamp(0, count - 1));
            },
            child: Center(
              child: Container(
                height: 40,
                width: outerWidth,
                padding: const EdgeInsets.all(trackPadding),
                decoration: ShapeDecoration(
                  color: p.fill,
                  shape: shapes.border(20),
                ),
                child: Stack(
                  alignment: Alignment.centerLeft,
                  children: [
                    Align(
                      alignment: Alignment.centerLeft,
                      child: Transform.translate(
                        offset: Offset(leftPx, 0),
                        child: Transform.scale(
                          scaleX: stretchX,
                          scaleY: stretchY,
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
                    ),
                    Row(
                      children: [
                        for (int i = 0; i < count; i++)
                          Expanded(
                            child: Center(
                              child: AnimatedDefaultTextStyle(
                                duration: Motion.quick,
                                curve: Motion.enter,
                                style: TextStyle(
                                  fontSize: 14,
                                  fontWeight: i == highlightedIndex
                                      ? FontWeight.w600
                                      : FontWeight.w500,
                                  color: p.label,
                                ),
                                child: Text(
                                  widget.segments[keys[i]]!,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ),
                            ),
                          ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          );
        },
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
