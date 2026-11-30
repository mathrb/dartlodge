import 'package:flutter/material.dart';

import '../../../../core/utils/app_theme.dart';

/// A score numeral that counts from its previous value to the new one over
/// 250 ms (instant when the platform asks for reduced motion). Shared by the
/// game-board score cards and the X01 spotlight card.
class AnimatedScoreNumeral extends StatefulWidget {
  const AnimatedScoreNumeral({
    required this.score,
    required this.style,
    super.key,
  });

  final int score;
  final TextStyle style;

  @override
  State<AnimatedScoreNumeral> createState() => _AnimatedScoreNumeralState();
}

class _AnimatedScoreNumeralState extends State<AnimatedScoreNumeral>
    with SingleTickerProviderStateMixin {
  late AnimationController _controller;
  late Tween<double> _tween;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 250),
    );
    _tween = Tween<double>(
      begin: widget.score.toDouble(),
      end: widget.score.toDouble(),
    );
    _controller.value = 1.0;
  }

  @override
  void didUpdateWidget(AnimatedScoreNumeral oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.score != widget.score) {
      _tween = Tween<double>(
        begin: oldWidget.score.toDouble(),
        end: widget.score.toDouble(),
      );
      _controller.forward(from: 0);
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  // Score numerals never scale with the text size nor wrap (DESIGN_SYSTEM §13).
  Widget _numeral(BuildContext context, int value) => Text(
        '$value',
        style: widget.style,
        textScaler: AppTheme.scoreNumeralTextScaler(context),
        maxLines: 1,
        softWrap: false,
      );

  @override
  Widget build(BuildContext context) {
    if (MediaQuery.of(context).disableAnimations) {
      return _numeral(context, widget.score);
    }
    return AnimatedBuilder(
      animation: _controller,
      builder: (context, _) =>
          _numeral(context, _tween.evaluate(_controller).round()),
    );
  }
}
