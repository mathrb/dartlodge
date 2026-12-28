import 'package:flutter/material.dart';

import 'package:dart_lodge/l10n/gen/app_localizations.dart';
import '../../../../core/utils/app_text_styles.dart';
import '../../../../core/utils/app_theme.dart';
import 'camera_first_density.dart';

/// Camera-first checkout band (#478, DESIGN_SYSTEM.md §7.1): the route is read
/// from the oche. With no route to show the label stays alone and the band
/// keeps its height, so nothing moves.
class CheckoutBandWidget extends StatelessWidget {
  const CheckoutBandWidget({required this.route, super.key});

  /// The route as the checkout table writes it (`'T20 · D12'`), or null.
  final String? route;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final compact = CameraFirstDensity.compactOf(context);
    return Container(
      margin: EdgeInsets.fromLTRB(16, compact ? 8 : 12, 16, 0),
      constraints: BoxConstraints(minHeight: compact ? 40 : 50),
      padding: const EdgeInsets.symmetric(horizontal: 14),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(AppTheme.radiusMedium),
        border: AppTheme.lines(cs, Border.fromBorderSide(AppTheme.outline(cs))),
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(
            AppLocalizations.of(context).gameCheckoutBandLabel,
            style: AppTextStyles.labelMedium.copyWith(
              color: cs.onSurfaceVariant,
            ),
          ),
          if (route != null) ...[
            const SizedBox(width: 12),
            Flexible(
              child: FittedBox(
                fit: BoxFit.scaleDown,
                child: _Route(route: route!, compact: compact),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _Route extends StatelessWidget {
  const _Route({required this.route, required this.compact});

  final String route;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final light = theme.brightness == Brightness.light;
    final highlight = AppTheme.checkoutHighlight(context);
    final text = Text(
      route.replaceAll(' · ', ' '),
      semanticsLabel: route,
      maxLines: 1,
      softWrap: false,
      textScaler: AppTheme.scoreNumeralTextScaler(context),
      style: AppTextStyles.scoreRoute.copyWith(
        // On a 360 dp screen the longest routes scale down to about 39.
        // Both sizes fit the band's minimum height, so it never grows.
        fontSize: compact ? 36 : null,
        wordSpacing: 9,
        // Yellow is unreadable on paper: there it goes behind the text.
        color: light ? theme.colorScheme.onSurface : highlight,
      ),
    );
    if (!light) return text;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8),
      decoration: BoxDecoration(
        color: highlight,
        borderRadius: BorderRadius.circular(AppTheme.radiusSmall),
      ),
      child: text,
    );
  }
}
