import 'package:flutter/material.dart';

/// A horizontal run of small multiplier dots. Used to distinguish singles,
/// doubles and triples on the scoring keypads: the full grid ([DartInputGridWidget])
/// draws a fixed count per row, while the simplified keypad
/// ([SimplifiedDartInputGridWidget]) varies the count live with the armed
/// multiplier.
class DotRow extends StatelessWidget {
  const DotRow({
    required this.count,
    required this.color,
    this.size = 4,
    this.gap = 2,
    super.key,
  });

  final int count;
  final Color color;

  /// Diameter of a dot, and space between two.
  final double size;
  final double gap;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: List.generate(
        count,
        (_) => Padding(
          padding: EdgeInsets.symmetric(horizontal: gap / 2),
          child: Container(
            width: size,
            height: size,
            decoration: BoxDecoration(shape: BoxShape.circle, color: color),
          ),
        ),
      ),
    );
  }
}
