import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:dart_lodge/app/app_router.dart';
import 'package:dart_lodge/core/utils/app_theme.dart';
import 'package:dart_lodge/core/widgets/app_header.dart';
import 'package:dart_lodge/features/game/presentation/providers/game_setup_provider.dart';
import 'package:dart_lodge/features/game/presentation/widgets/game_category_icon_widget.dart';
import 'package:dart_lodge/l10n/gen/app_localizations.dart';

class HomePage extends ConsumerWidget {
  const HomePage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final cs = Theme.of(context).colorScheme;
    final l10n = AppLocalizations.of(context);
    return Scaffold(
      body: SafeArea(
        child: SingleChildScrollView(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // 12 at the end: the icon, inside its 48 dp button, lines up with
              // the cards.
              Padding(
                padding: const EdgeInsetsDirectional.only(start: 24, end: 12),
                child: AppHeader(
                  trailing: IconButton(
                    icon: Icon(Icons.tune,
                        color: cs.onSurface, semanticLabel: l10n.settingsTitle),
                    tooltip: l10n.settingsTitle,
                    onPressed: () => context.push(GameRoutes.settings),
                  ),
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(24, 8, 24, 0),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    _GameCard(
                      label: 'X01',
                      subtitle: '301, 501, 701',
                      glyph: GameCategoryGlyph.x01,
                      onTap: () {
                        ref.read(gameSetupProvider.notifier).reset();
                        context.push('${GameRoutes.variantSelection}/x01');
                      },
                    ),
                    const SizedBox(height: 12),
                    _GameCard(
                      label: 'Cricket',
                      subtitle: l10n.homeSubtitleCricket,
                      glyph: GameCategoryGlyph.cricket,
                      onTap: () {
                        ref.read(gameSetupProvider.notifier).reset();
                        context.push('${GameRoutes.variantSelection}/cricket');
                      },
                    ),
                    const SizedBox(height: 12),
                    _GameCard(
                      label: l10n.homeCategoryCasual,
                      subtitle: l10n.homeSubtitleCasual,
                      glyph: GameCategoryGlyph.casual,
                      onTap: () {
                        ref.read(gameSetupProvider.notifier).reset();
                        context.push('${GameRoutes.variantSelection}/casual');
                      },
                    ),
                    const SizedBox(height: 12),
                    _GameCard(
                      label: l10n.homeCategoryPractice,
                      subtitle: l10n.homeSubtitlePractice,
                      glyph: GameCategoryGlyph.practice,
                      onTap: () {
                        ref.read(gameSetupProvider.notifier).reset();
                        context.push('${GameRoutes.variantSelection}/practice');
                      },
                    ),
                    const SizedBox(height: 12),
                    _NavRow(
                      label: l10n.statsTitle,
                      descriptor: l10n.homeNavStatistics,
                      icon: Icons.bar_chart,
                      onTap: () => context.push(GameRoutes.stats),
                    ),
                    _NavRow(
                      label: l10n.historyTitle,
                      descriptor: l10n.homeNavHistory,
                      icon: Icons.schedule,
                      onTap: () => context.push(GameRoutes.history),
                    ),
                    _NavRow(
                      label: l10n.playersTitle,
                      descriptor: l10n.homeNavPlayers,
                      icon: Icons.person_outline,
                      onTap: () => context.push(GameRoutes.players),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

// ── Private widgets ────────────────────────────────────────────────────────────

class _GameCard extends StatelessWidget {
  const _GameCard({
    required this.label,
    required this.subtitle,
    required this.glyph,
    required this.onTap,
  });

  final String label;
  final String subtitle;
  final GameCategoryGlyph glyph;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final tt = Theme.of(context).textTheme;
    return Container(
      clipBehavior: Clip.antiAlias,
      decoration: AppTheme.outlinedCardDecoration(cs),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: onTap,
          child: ConstrainedBox(
            // The outline is part of the 76 dp.
            constraints: const BoxConstraints(
              minHeight: 76 - 2 * AppTheme.outlineWidth,
            ),
            child: Padding(
              padding: const EdgeInsetsDirectional.fromSTEB(16, 8, 12, 8),
              child: Row(
                children: [
                  GameCategoryIcon(glyph),
                  const SizedBox(width: 18),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          label,
                          style: tt.titleLarge?.copyWith(color: cs.onSurface),
                        ),
                        Text(
                          subtitle,
                          style: tt.bodyMedium
                              ?.copyWith(color: cs.onSurfaceVariant),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 8),
                  Icon(Icons.chevron_right, color: cs.onSurface),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _NavRow extends StatelessWidget {
  const _NavRow({
    required this.label,
    required this.descriptor,
    required this.icon,
    required this.onTap,
  });

  final String label;
  final String descriptor;
  final IconData icon;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final tt = Theme.of(context).textTheme;
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(AppTheme.radiusMedium),
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 50),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 4),
            child: Row(
              children: [
                Icon(icon, color: cs.onSurface, size: 20),
                const SizedBox(width: 16),
                Expanded(
                  // At large system text the descriptor goes under the label.
                  child: Wrap(
                    alignment: WrapAlignment.spaceBetween,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    spacing: 12,
                    children: [
                      Text(
                        label,
                        style: tt.titleSmall?.copyWith(color: cs.onSurface),
                      ),
                      Text(
                        descriptor,
                        style: tt.bodyMedium
                            ?.copyWith(color: cs.onSurfaceVariant),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
