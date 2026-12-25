import 'package:flutter/material.dart';

/// A shared loading widget for `AsyncValue.when()` loading branches: a centred
/// spinner in the text colour, on a tone track (DESIGN_SYSTEM.md §10.7).
///
/// When [height] is provided the widget is constrained to that height (useful
/// inside sections/charts).
class LoadingSpinnerWidget extends StatelessWidget {
  final double? height;

  const LoadingSpinnerWidget({super.key, this.height});

  static const double _strokeWidth = 5;
  static const BoxConstraints _size = BoxConstraints.tightFor(
    width: 44,
    height: 44,
  );

  @override
  Widget build(BuildContext context) {
    const spinner = Center(
      child: CircularProgressIndicator(
        strokeWidth: _strokeWidth,
        strokeCap: StrokeCap.round,
        constraints: _size,
      ),
    );
    if (height != null) {
      return SizedBox(height: height, child: spinner);
    }
    return spinner;
  }
}
