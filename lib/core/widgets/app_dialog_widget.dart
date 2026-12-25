import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../utils/app_spacing.dart';
import '../utils/app_theme.dart';
import 'text_measurer.dart';

class DialogAction {
  const DialogAction({
    required this.label,
    required this.onPressed,
    this.isDestructive = false,
    this.isSecondary = false,
    this.autoClose = true,
  });

  final String label;

  /// Null disables the button.
  final VoidCallback? onPressed;
  final bool isDestructive;

  /// Outlines an action that would otherwise be the main one: the only button
  /// of a dialog that just informs.
  final bool isSecondary;

  /// When true, [Navigator.pop] is called before invoking [onPressed].
  final bool autoClose;
}

/// The dialog of the app (DESIGN_SYSTEM.md §7.4).
///
/// The last of [actions] is the main one and is filled; the others are
/// outlined. Two actions share a row, the secondary one first with its own
/// width, as long as both labels fit. Otherwise the buttons are stacked, the
/// main one on top.
class AppDialogWidget extends StatelessWidget {
  const AppDialogWidget({
    required this.actions,
    this.title,
    this.content,
    this.child,
    super.key,
  }) : assert(title != null || content != null);

  final String? title;
  final String? content;

  /// Shown below [content]: a field, a choice.
  final Widget? child;
  final List<DialogAction> actions;

  static const double _margin = 24;
  static const double _padding = 22;
  static const double _maxWidth = 400;

  @override
  Widget build(BuildContext context) {
    // The width is set rather than measured: AlertDialog lays its content out
    // with intrinsics, where a LayoutBuilder cannot go.
    final width =
        math.min(MediaQuery.sizeOf(context).width - 2 * _margin, _maxWidth) -
        2 * _padding;
    final body = [
      if (content != null) Text(content!),
      if (child != null) child!,
    ];
    return AlertDialog(
      insetPadding: const EdgeInsets.all(_margin),
      // Large text scrolls instead of pushing the buttons off the screen.
      scrollable: true,
      titlePadding: const EdgeInsets.fromLTRB(_padding, _padding, _padding, 0),
      title: title == null ? null : Text(title!),
      contentPadding: EdgeInsets.fromLTRB(
        _padding,
        title == null ? _padding : AppSpacing.space3,
        _padding,
        0,
      ),
      content: body.isEmpty
          ? null
          : SizedBox(
              width: width,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  for (final (i, part) in body.indexed) ...[
                    if (i > 0) const SizedBox(height: AppSpacing.space4),
                    part,
                  ],
                ],
              ),
            ),
      actionsPadding: const EdgeInsets.fromLTRB(
        _padding,
        AppSpacing.space5,
        _padding,
        _padding,
      ),
      actions: [
        SizedBox(
          width: width,
          child: _DialogActions(actions: actions, width: width),
        ),
      ],
    );
  }
}

class _DialogActions extends StatelessWidget {
  const _DialogActions({required this.actions, required this.width});

  final List<DialogAction> actions;
  final double width;

  static const double _height = 52;
  static const double _gap = 10;
  static const double _labelPadding = 20;

  bool _isMain(DialogAction action) =>
      action == actions.last && !action.isSecondary;

  @override
  Widget build(BuildContext context) {
    if (actions.length == 1) return _button(context, actions.single);
    if (actions.length == 2 && _fitSideBySide(context)) {
      return Row(
        children: [
          _button(context, actions.first),
          const SizedBox(width: _gap),
          Expanded(child: _button(context, actions.last)),
        ],
      );
    }
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (final (i, action) in actions.reversed.indexed) ...[
          if (i > 0) const SizedBox(height: AppSpacing.space2),
          _button(context, action),
        ],
      ],
    );
  }

  bool _fitSideBySide(BuildContext context) {
    final tt = Theme.of(context).textTheme;
    final measure = TextMeasurer.of(context);
    double buttonWidth(DialogAction action) =>
        measure.width(
          action.label,
          _isMain(action) ? tt.labelLarge : tt.labelMedium,
        ) +
        2 * _labelPadding;
    return buttonWidth(actions.first) + _gap + buttonWidth(actions.last) <=
        width;
  }

  Widget _button(BuildContext context, DialogAction action) {
    final cs = Theme.of(context).colorScheme;
    final onPressed = action.onPressed;
    final handler = onPressed == null
        ? null
        : () {
            if (action.autoClose) Navigator.of(context).pop();
            onPressed();
          };
    final label = Text(action.label, textAlign: TextAlign.center);
    const shape = ButtonStyle(
      minimumSize: WidgetStatePropertyAll(Size(64, _height)),
      padding: WidgetStatePropertyAll(
        EdgeInsets.symmetric(
          horizontal: _labelPadding,
          vertical: AppSpacing.space2,
        ),
      ),
    );
    if (_isMain(action)) {
      return FilledButton(
        style: action.isDestructive
            ? shape.merge(AppTheme.dangerButtonStyle(cs))
            : shape,
        onPressed: handler,
        child: label,
      );
    }
    return OutlinedButton(
      style: action.isDestructive
          ? shape.merge(OutlinedButton.styleFrom(foregroundColor: cs.error))
          : shape,
      onPressed: handler,
      child: label,
    );
  }
}
