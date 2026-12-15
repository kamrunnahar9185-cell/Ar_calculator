import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../provider/preferences_provider.dart';
import '../theme/app_icons.dart';
import '../theme/palette.dart';
import '../theme/tokens.dart';
import '../utils/text_editing.dart';
import 'press_morph.dart';

// Inserting one of these after a result continues the calculation; anything
// else starts a fresh expression.
const _continuations = {'+', '-', 'x', '/', '%', '^', '²', '±'};

final _binaryOperators = RegExp(r'^[+\-x/^]$');
final _trailingOperators = RegExp(r'[+\-x/^]+$');
final _signable = RegExp(r'[x/^]$');
final _notNumber = RegExp(r'[^\d.]');

class Keypad extends ConsumerStatefulWidget {
  const Keypad({
    super.key,
    required this.controller,
    required this.onChanged,
    this.onPressed,
    this.isCalculator = false,
    this.compactRows = false,
    this.showScientific = false,
    this.degMode = true,
    this.justEvaluated,
    this.onDegToggle,
    this.onClear,
  });

  final TextEditingController controller;
  final VoidCallback onChanged;
  final VoidCallback? onPressed;
  final bool isCalculator;
  final bool compactRows;
  final bool showScientific;
  final bool degMode;

  /// Asked at press time: true while the expression is a result from `=`, so
  /// a digit or function starts over.
  final bool Function()? justEvaluated;
  final VoidCallback? onDegToggle;

  /// C (clear) was pressed; the expression is already cleared.
  final VoidCallback? onClear;

  @override
  ConsumerState<Keypad> createState() => _KeypadState();
}

class _KeypadState extends ConsumerState<Keypad> {
  static const double _sidePadding = 24;
  static const double _bottomPadding = 12;
  static const double _basicGap = 14;
  static const double _compactGap = 12;
  static const double _compactKeyHeight = 60;
  static const double _stripKeyHeight = 48;
  static const double _stripGap = 8;
  static const double _bandGap = 16;
  static const double _maxKeyWidth = 88;

  bool get _justEvaluated => widget.justEvaluated?.call() ?? false;

  // Medium is the keyboard tap. On Samsung, light, heavy and selection
  // haptics are 1 ms pulses, too short to feel.
  void _haptic() {
    if (ref.read(preferencesProvider).hapticsEnabled) {
      HapticFeedback.mediumImpact();
    }
  }

  void insertText(String text) {
    _haptic();
    final fresh = _justEvaluated && !_continuations.contains(text);
    final current = fresh ? '' : widget.controller.text;
    final cursor = fresh ? 0 : caretOffset(widget.controller);
    final after = current.substring(cursor);
    var before = current.substring(0, cursor);
    if (_binaryOperators.hasMatch(text)) {
      // An operator typed after another replaces it. A minus may follow x / ^
      // as a sign.
      if (text != '-' || !_signable.hasMatch(before)) {
        before = before.replaceFirst(_trailingOperators, '');
      }
    }
    widget.controller.value = TextEditingValue(
      text: '$before$text$after',
      selection: TextSelection.collapsed(offset: before.length + text.length),
    );
    widget.onChanged();
  }

  void _backspace() {
    _haptic();
    final cursor = caretOffset(widget.controller);
    final deleteFrom = cursor > 0 ? cursor - 1 : 0;
    widget.controller.value = TextEditingValue(
      text: widget.controller.text.replaceRange(deleteFrom, cursor, ''),
      selection: TextSelection.collapsed(offset: deleteFrom),
    );
    widget.onChanged();
  }

  /// Closes an open parenthesis once an operand has been typed, else opens one.
  String _parenAction() {
    final text = widget.controller.text;
    final open = '('.allMatches(text).length - ')'.allMatches(text).length;
    final afterOperand = RegExp(r'[\d.)!%πe²]$').hasMatch(text);
    return open > 0 && afterOperand ? ')' : '(';
  }

  void _smartDot() {
    final text = widget.controller.text;
    final lastOperatorIndex = text.lastIndexOf(_notNumber);
    final lastDotIndex = text.lastIndexOf('.');
    if (!_justEvaluated && lastDotIndex > lastOperatorIndex) return;
    insertText('.');
  }

  void _clear() {
    setTextKeepingCaret(widget.controller, '');
    widget.onChanged();
    widget.onClear?.call();
    _haptic();
  }

  void _equals() {
    widget.onPressed?.call();
    _haptic();
  }

  void _toggleDeg() {
    widget.onDegToggle?.call();
    _haptic();
  }

  @override
  Widget build(BuildContext context) {
    final p = Palette.of(context);
    final (:buttonShape, :buttonElevation) = ref.watch(
      preferencesProvider.select(
        (s) => (buttonShape: s.buttonShape, buttonElevation: s.buttonElevation),
      ),
    );
    final scientific = widget.isCalculator && widget.showScientific;
    final numeral = widget.isCalculator && !scientific
        ? Numerals.key
        : Numerals.keyCompact;
    final opGlyph = Numerals.key.copyWith(fontWeight: FontWeight.w300);
    final bigOpGlyph = opGlyph.copyWith(fontSize: 36);
    final stripLabel = Numerals.keyCompact.copyWith(
      fontSize: 16,
      fontWeight: FontWeight.w500,
    );

    // Clearer surface + subtle border rim so every key and shape pops on dark screens.
    final keyBorderColor = p.label.withValues(alpha: 0.16);
    final shadows = [
      if (buttonElevation == ButtonElevation.raised)
        BoxShadow(
          color: p.keyShadow,
          blurRadius: 8,
          offset: const Offset(0, 3),
        ),
      BoxShadow(
        color: keyBorderColor,
        blurRadius: 0,
        spreadRadius: 1,
        offset: Offset.zero,
      ),
    ];

    Widget cell(
      String label,
      Widget content,
      VoidCallback onTap, {
      Color? color,
      Color? pressColor,
      ButtonShape? shape,
    }) {
      final resolvedColor = Color.alphaBlend(
        p.label.withValues(alpha: 0.04),
        color ?? p.key,
      );
      return PressMorph(
        label: label,
        onTap: onTap,
        color: resolvedColor,
        
