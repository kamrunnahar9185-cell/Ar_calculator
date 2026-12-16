import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../models/history_entry.dart';
import '../provider/history_provider.dart';
import '../provider/pending_insert_provider.dart';
import '../theme/palette.dart';
import '../theme/tokens.dart';
import '../utils/math_parser.dart';
import '../utils/result_formatter.dart';
import '../utils/text_editing.dart';
import '../widgets/calc_display.dart';
import '../widgets/keypad.dart';
import '../widgets/main_appbar.dart';

// Keeps the expression readable when the keypad grows on tall screens.
const double _minDisplayHeight = 160;
const double _compactDisplayHeight = 112;
const double _minStackedBodyHeight = 280;
const double _wideWindowWidth = 600;

final RegExp _plainNumber = RegExp(r'^[\d.]+$');

enum _ActionGlideKind {
  evaluate,
  scientific,
  angleUnit,
  tape,
  clear,
}

class CalculatorScreen extends ConsumerStatefulWidget {
  const CalculatorScreen({super.key});

  @override
  ConsumerState<CalculatorScreen> createState() => _CalculatorScreenState();
}

class _CalculatorScreenState extends ConsumerState<CalculatorScreen>
    with SingleTickerProviderStateMixin {
  final _expressionController = textEditingController();

  late final AnimationController _actionGlowController = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 780),
  );

  _ActionGlideKind _lastGlideKind = _ActionGlideKind.evaluate;
  Offset _glideAnchor = const Offset(0.5, 0.35);

  String _output = "";
  bool _showScientific = false;
  bool _degMode = true;
  bool _justEvaluated = false;

  /// Equations already evaluated this session, oldest first.
  final List<String> _tape = [];

  /// The stacked equation being edited in place, if any. The front expression
  /// waits in [_draft] meanwhile.
  int? _editing;
  ({String text, bool evaluated}) _draft = (text: '', evaluated: false);

  void _triggerActionGlide(
    _ActionGlideKind kind, {
    Offset anchor = const Offset(0.5, 0.35),
    int durationMs = 780,
  }) {
    _lastGlideKind = kind;
    _glideAnchor = anchor;
    _actionGlowController.duration = Duration(milliseconds: durationMs);
    _actionGlowController.forward(from: 0.0);
  }

  void _insertTextAtCaret(String text) {
    final cursorPosition = caretOffset(_expressionController);
    final updatedText =
        '${_expressionController.text.substring(0, cursorPosition)}$text${_expressionController.text.substring(cursorPosition)}';
    _expressionController.value = TextEditingValue(
      text: updatedText,
      selection: TextSelection.collapsed(offset: cursorPosition + text.length),
    );
    _edited();
  }

  // Edits a stacked equation in its slot; = writes it back there, without
  // touching history or growing the stack.
  void _recall(int index) {
    if (index == _editing) return;
    if (_editing == null) {
      _draft = (text: _expressionController.text, evaluated: _justEvaluated);
    }
    _editing = index;
    setTextKeepingCaret(_expressionController, _tape[index]);
    _edited();
    _triggerActionGlide(
      _ActionGlideKind.tape,
      anchor: const Offset(0.35, 0.22),
      durationMs: 720,
    );
  }

  void _finishEditing() {
    final index = _editing!;
    final expression = _expressionController.text;
    setState(() {
      if (expression.isNotEmpty && _output.isNotEmpty) {
        _tape[index] = expression;
      }
      _editing = null;
      setTextKeepingCaret(_expressionController, _draft.text);
    });
    _edited();
    if (_draft.evaluated) {
      setState(() {
        _output = '';
        _justEvaluated = true;
      });
    }
    _triggerActionGlide(
      _ActionGlideKind.evaluate,
      anchor: const Offset(0.65, 0.35),
      durationMs: 780,
    );
  }

  void _edited() {
    setState(() => _justEvaluated = false);
    _preview(_expressionController.text);
  }

  void _toggleDeg() {
    setState(() => _degMode = !_degMode);
    if (!_justEvaluated) _preview(_expressionController.text);
    _triggerActionGlide(
      _ActionGlideKind.angleUnit,
      anchor: const Offset(0.30, 0.25),
      durationMs: 700,
    );
  }

  void _equals() {
    if (_editing != null) return _finishEditing();
    final expression = _expressionController.text;
    if (expression.isEmpty || _output.isEmpty) return;
    ref
        .read(historyProvider.notifier)
        .add(
          HistoryEntry(
            expression: expression,
            result: _output,
            timestamp: DateTime.now(),
          ),
        );
    _commitResult();
    _triggerActionGlide(
      _ActionGlideKind.evaluate,
      anchor: const Offset(0.75, 0.38),
      durationMs: 820,
    );
  }

  void _commitResult() {
    setState(() {
      _tape.add(_expressionController.text);
      setTextKeepingCaret(_expressionController, _output);
      _output = "";
      _justEvaluated = true;
    });
  }

  void _preview(String expression) {
    final result = _plainNumber.hasMatch(expression)
        ? null
        : MathParser.evaluate(expression, degrees: _degMode);
    setState(() => _output = result == null ? '' : formatResult(result));
  }

  @override
  void dispose() {
    _actionGlowController.dispose();
    _expressionController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    ref.listen<String?>(pendingInsertProvider, (previous, next) {
      if ((next ?? '').isNotEmpty) {
        _insertTextAtCaret(next!);
        ref.read(pendingInsertProvider.notifier).setValue(null);
      }
    });

    final palette = Palette.of(context);

    return Scaffold(
      backgroundColor: Colors.transparent,
      extendBodyBehindAppBar: true,
      appBar: MainAppBar(
        showScientific: _showScientific,
        onScientificToggle: () {
          setState(() => _showScientific = !_showScientific);
          _triggerActionGlide(
            _ActionGlideKind.scientific,
            anchor: const Offset(0.75, 0.14),
            durationMs: 760,
          );
        },
      ),
      body: Stack(
        fit: StackFit.expand,
        children: [
          Positioned.fill(
            child: ColoredBox(color: palette.bg),
          ),
          Positioned.fill(
            child: IgnorePointer(
              child: _ActionGlowGlideOverlay(
                controller: _actionGlowController,
                kind: _lastGlideKind,
                anchor: _glideAnchor,
                topBarInset: Tokens.topBarInset(context),
              ),
            ),
          ),
          SafeArea(
            top: false,
            bottom: false,
            child: Padding(
              padding: EdgeInsets.only(top: Tokens.topBarInset(context)),
              child: LayoutBuilder(
                builder: (context, box) {
                  final horizontal = box.maxWidth > box.maxHeight;
                  final compactStack =
                      !_showScientific &&
                      horizontal &&
                      box.maxWidth < _wideWindowWidth &&
                      box.maxHeight >= _minStackedBodyHeight;
                  final display = CalcDisplay(
                    controller: _expressionController,
                    result: _output,
                    tape: _tape,
                    editing: _editing,
                    onTapeTap: _recall,
                    evaluated: _justEvaluated,
                    compact: compactStack,
                    angleUnit: _showScientific
                        ? (_degMode ? 'DEG' : 'RAD')
                        : null,
                  );
                  final keypad = Keypad(
                    controller: _expressionController,
                    isCalculator: true,
                    compactRows: compactStack,
                    showScientific: _showScientific,
                    degMode: _degMode,
                    justEvaluated: () => _justEvaluated,
                    onDegToggle: _toggleDeg,
                    onChanged: _edited,
                    onPressed: _equals,
                    onClear: () {
                      setState(() {
                        _tape.clear();
                        _editing = null;
                      });
                      _triggerActionGlide(
                        _ActionGlideKind.clear,
                        anchor: const Offset(0.5, 0.45),
                        durationMs: 740,
                      );
                    },
                  );

                  if (horizontal && !compactStack) {
                    return Row(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Expanded(child: display),
                        SizedBox(
                          width: box.maxWidth * (_showScientific ? 0.7 : 0.5),
                          child: keypad,
                        ),
                      ],
                    );
                  }

                  final displayHeight = compactStack
                      ? _compactDisplayHeight
                      : _minDisplayHeight;
                  return Column(
                    children: [
                      Expanded(child: display),
                      ConstrainedBox(
                        constraints: BoxConstraints(
                          maxHeight: math.max(0, box.maxHeight - displayHeight),
                        ),
                        child: keypad,
                      ),
                    ],
                  );
                },
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Renders one unified glow orb spanning ~70% into the calculator screen and
/// ~30% up into the top bar, moving horizontally in lockstep with zero delay.
class _ActionGlowGlideOverlay extends StatelessWidget {
  const _ActionGlowGlideOverlay({
    required this.controller,
    required this.kind,
    required this.anchor,
    required this.topBarInset,
  });

  final AnimationController controller;
  final _ActionGlideKind kind;
  final Offset anchor;
  final double topBarInset;

  @override
  Widget build(BuildContext context) {
    final palette = Palette.of(context);
    final isDark = Theme.of(context).brightness == Brightness.dark;

    final lightAccent = Color.lerp(
      palette.accent,
      Colors.white,
      isDark ? 0.46 : 0.38,
    )!;

    return LayoutBuilder(
      builder: (context, constraints) {
        final width = constraints.maxWidth <= 0 ? 1.0 : constraints.maxWidth;
        final height = constraints.maxHeight <= 0 ? 1.0 : constraints.maxHeight;

        // Anchor the glow center slightly below the top-bar bottom line so
        // ~70% of the orb reaches into the screen and ~30% reaches up into
        // the top bar as a single unbroken shape.
        final boundaryPx = topBarInset.clamp(0.0, height * 0.45);
        final centerYPx = boundaryPx + (height * 0.08);
        final alignY = ((centerYPx / height) * 2.0 - 1.0).clamp(-0.95, 0.25);

        return AnimatedBuilder(
          animation: controller,
          builder: (context, _) {
            final rawT = controller.value.clamp(0.0, 1.0);
            final pulse = (rawT > 0.001 && rawT < 0.999)
                ? Curves.easeInOutCubic.transform(
                    math.sin(rawT * math.pi).clamp(0.0, 1.0),
                  )
                : 0.0;

            final glideT = Curves.easeInOutQuart.transform(rawT);

            final targetAnchor = switch (kind) {
              _ActionGlideKind.evaluate => const Offset(0.72, 0.24),
              _ActionGlideKind.scientific => const Offset(0.68, 0.24),
              _ActionGlideKind.angleUnit => const Offset(0.32, 0.24),
              _ActionGlideKind.tape => const Offset(0.25, 0.24),
              _ActionGlideKind.clear => const Offset(0.50, 0.24),
            };

            final currentCenter = Offset.lerp(anchor, targetAnchor, glideT)!;
            final alignX = (currentCenter.dx * 2.0 - 1.0).clamp(-0.95, 0.95);

            // Radius sized so roughly 70% of the vertical span sits below
            // `centerYPx` (in the screen) and ~30% extends above into the top bar.
            final orbRadiusPx = math.min(width, height) * 0.56;
            final radiusNormalized =
                (orbRadiusPx / math.max(width, height)).clamp(0.35, 1.35);

            final baseAlpha = isDark ? 0.16 : 0.12;
            final burstAlpha = pulse * (isDark ? 0.24 : 0.18);
            final bandPos = (alignX * 1.15).clamp(-1.15, 1.15);
            final bandAlpha = pulse * (isDark ? 0.14 : 0.10);

            return Stack(
              fit: StackFit.expand,
              children: [
                DecoratedBox(
                  decoration: BoxDecoration(
                    gradient: RadialGradient(
                      center: Alignment(alignX, alignY),
                      radius: radiusNormalized,
                      colors: [
                        lightAccent.withValues(alpha: baseAlpha + burstAlpha),
                        lightAccent.withValues(
                          alpha: (baseAlpha + burstAlpha) * 0.52,
                        ),
                        lightAccent.withValues(alpha: baseAlpha * 0.18),
                        Colors.transparent,
                      ],
                      stops: const [0.0, 0.42, 0.72, 1.0],
                    ),
                  ),
                ),
                if (pulse > 0.001)
                  DecoratedBox(
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        begin: Alignment(bandPos - 0.85, -0.85),
                        end: Alignment(bandPos + 0.85, 0.45),
                        colors: [
                          Colors.transparent,
                          lightAccent.withValues(alpha: bandAlpha * 0.45),
                          lightAccent.withValues(alpha: bandAlpha),
                          lightAccent.withValues(alpha: bandAlpha * 0.45),
                          Colors.transparent,
                        ],
                        stops: const [0.0, 0.25, 0.5, 0.75, 1.0],
                      ),
                    ),
                  ),
              ],
            );
          },
        );
      },
    );
  }
}
