import 'package:flutter/material.dart';

import 'package:dart_lodge/l10n/gen/app_localizations.dart';

import '../../../../core/utils/app_spacing.dart';
import '../../../../core/utils/checkout_target.dart';
import '../../../../core/utils/stat_formatter.dart';
import '../../../../core/widgets/post_game_hero_card_widget.dart';
import '../../../../core/widgets/post_game_stats_breakdown_widget.dart';
import '../../../game/domain/models/game_result.dart';

/// Post-game summary for the four practice drills — Around the Clock,
/// Catch 40, Bob's 27, 170 Checkout — switching per variant. Solo drills
/// render only the per-variant hero card (no forced common stats /
/// breakdown table; see #230). Around the Clock allows multiple
/// competitors — it renders the winner up top and
/// a per-player breakdown below so non-winners aren't hidden (#279).
class PracticeSummaryWidget extends StatelessWidget {
  const PracticeSummaryWidget({super.key, required this.result, this.caption});

  final GameResult result;

  /// Names the game in place of the card's own line.
  final Widget? caption;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return switch (result) {
      AroundTheClockResult() => _AtcSummary(
        result: result as AroundTheClockResult,
        caption: caption,
      ),
      Catch40Result(
        :final competitorName,
        :final score,
        :final targetsCleared,
        :final endedEarly,
      ) =>
        PostGameHeroCard(
          // A drill closed from the menu is not a result: badge it and mute
          // the card instead of celebrating a partial score.
          badge: endedEarly ? l10n.summaryEndedEarly : null,
          headline: competitorName,
          caption: caption,
          subline: caption == null ? 'Catch 40' : null,
          muted: endedEarly,
          stats: [
            PostGameHeroStat(label: l10n.summaryScore, value: '$score / 120'),
            PostGameHeroStat(
              label: l10n.summaryTargets,
              value: '$targetsCleared / 40',
            ),
          ],
        ),
      Bobs27Result(
        :final competitorName,
        :final finalScore,
        :final roundReached,
        :final bustedToZero,
        :final endedEarly,
      ) =>
        PostGameHeroCard(
          badge: bustedToZero
              ? l10n.bobs27BustedBadge
              : (endedEarly ? l10n.summaryEndedEarly : null),
          headline: competitorName,
          caption: caption,
          subline: bustedToZero
              ? l10n.bobs27BustedSubline
              : (caption == null ? "Bob's 27" : null),
          // Nothing to celebrate in a score below zero (#339), or in one that
          // is only where the drill stopped.
          muted: bustedToZero || endedEarly || finalScore < 0,
          stats: [
            PostGameHeroStat(
              label: l10n.summaryFinalScore,
              value: StatFormatter.fmtScore(finalScore),
            ),
            PostGameHeroStat(
              label: l10n.summaryRound,
              // 21 rounds incl. the Double-Bull finale (#588).
              value: '$roundReached / 21',
            ),
          ],
        ),
      CheckoutPracticeResult(
        :final competitorName,
        :final attempts,
        :final successes,
        :final dartsThrown,
        :final fromScore,
        :final targetSuccesses,
        :final targetMode,
        :final fixedTarget,
        :final minTarget,
        :final maxTarget,
      ) =>
        _buildCheckoutHero(
          l10n: l10n,
          competitorName: competitorName,
          attempts: attempts,
          successes: successes,
          dartsThrown: dartsThrown,
          fromScore: fromScore,
          targetSuccesses: targetSuccesses,
          targetMode: targetMode,
          fixedTarget: fixedTarget,
          minTarget: minTarget,
          maxTarget: maxTarget,
        ),
      ShanghaiResult() => const SizedBox.shrink(),
    };
  }

  /// Multi-attempt aware checkout-practice hero.
  ///
  /// Single-attempt session (`attempts == 1`) keeps the original chrome —
  /// "Checked out!" / "Not checked out" — so the ∞-mode one-and-done flow
  /// reads the same as before.
  ///
  /// Multi-attempt session shows a success-rate fraction and percentage so
  /// users see all of their attempts, not just the last one (#316).
  Widget _buildCheckoutHero({
    required AppLocalizations l10n,
    required String competitorName,
    required int attempts,
    required int successes,
    required int dartsThrown,
    required int fromScore,
    required int? targetSuccesses,
    required String targetMode,
    required int fixedTarget,
    required int minTarget,
    required int maxTarget,
  }) {
    final isSingleAttempt = attempts <= 1;
    final anySuccess = successes > 0;
    // Completion badge = the configured quota was met (#603). The old
    // `successes == attempts` failed when a quota was met with some busted
    // turns (then successes < attempts), so the badge never showed. ∞ mode
    // (no quota) intentionally shows no completion badge — there is no goal to
    // complete; the headline ("Checked out!" / "N checkouts") conveys the result.
    final quotaMet = targetSuccesses != null && successes >= targetSuccesses;

    // Header denominator is the configured quota, not the attempt count (#603):
    //  - no success            → "Not checked out"
    //  - quota > 1             → "N of <quota> checkouts" (progress toward goal)
    //  - single attempt / q..1 → "Checked out!" (friendly single-checkout)
    //  - ∞ (no quota), multi   → "N checkouts" (plain count)
    final String headline;
    if (!anySuccess) {
      headline = l10n.summaryNotCheckedOut;
    } else if (targetSuccesses != null && targetSuccesses > 1) {
      headline = l10n.summaryCheckoutQuotaProgress(successes, targetSuccesses);
    } else if (isSingleAttempt || targetSuccesses == 1) {
      headline = l10n.summaryCheckedOut;
    } else {
      headline = l10n.summaryCheckoutCount(successes);
    }
    final badge = quotaMet ? l10n.summaryGoalReached : null;
    final rate = attempts == 0
        ? null
        : StatFormatter.fmtPct(successes / attempts, decimals: 0);

    // FROM shows the target (fixed) or the range (random/progressive) (#636).
    final String fromLabel;
    switch (targetMode) {
      case kCheckoutModeRandom:
        fromLabel = '$minTarget–$maxTarget';
      case kCheckoutModeProgressive:
        fromLabel = '$minTarget→$maxTarget';
      case kCheckoutModeFixed:
      default:
        // Fixed mode: prefer the configured value; legacy results without the
        // mode plumbing fall back to the per-run fromScore.
        fromLabel = '${fixedTarget != 0 ? fixedTarget : fromScore}';
    }

    return PostGameHeroCard(
      badge: badge,
      headline: headline,
      caption: caption,
      subline: competitorName,
      muted: !anySuccess,
      stats: [
        PostGameHeroStat(
          label: l10n.summaryDarts,
          value: StatFormatter.fmtInt(dartsThrown),
        ),
        PostGameHeroStat(label: l10n.summaryFrom, value: fromLabel),
        if (!isSingleAttempt)
          PostGameHeroStat(label: l10n.summarySuccessRate, value: rate ?? '—'),
        if (anySuccess)
          PostGameHeroStat(
            label: l10n.summaryDartsPerCheckout,
            value: StatFormatter.fmtDouble(dartsThrown / successes),
          ),
      ],
    );
  }
}

class _AtcSummary extends StatelessWidget {
  const _AtcSummary({required this.result, this.caption});

  final AroundTheClockResult result;
  final Widget? caption;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final competitors = result.competitors;
    final winnerId = result.winnerCompetitorId;
    final winner = winnerId == null
        ? null
        : competitors.where((c) => c.competitorId == winnerId).firstOrNull;
    // Solo drills keep the original hero-only chrome so single-player ATC
    // looks the same as before #279. A completed solo drill has
    // `winnerCompetitorId` set to that lone competitor's id, so checking
    // `winnerId == null` here would render a 1-column breakdown instead of
    // the hero — `competitors.length == 1` is the correct discriminant.
    final isSolo = competitors.length == 1;
    final lead = winner ?? (competitors.isNotEmpty ? competitors.first : null);

    if (lead == null) return const SizedBox.shrink();

    // A natural end always records a winner (the first player to clear the
    // last target), so no winner means the drill was ended from the menu.
    // It used to render the first-listed player as the winner (#335 only
    // covered the zero-dart case). Badge it "ended early" and mute the card.
    final endedEarly = winnerId == null;
    // Nobody to headline: every competitor in a multi-player drill, or a solo
    // drill with no darts. The breakdown below (multi-player path) still
    // surfaces each player's progress.
    final totalDartsAllCompetitors = competitors.fold<int>(
      0,
      (sum, c) => sum + c.totalDarts,
    );
    final noHeadliner =
        endedEarly && (!isSolo || totalDartsAllCompetitors == 0);

    const drill = 'Around the Clock';
    final variant = result.doublesOnly
        ? '$drill (${l10n.summaryDoublesOnly})'
        : drill;
    final hero = PostGameHeroCard(
      badge: endedEarly
          ? l10n.summaryEndedEarly
          : (isSolo ? null : l10n.summaryWinner),
      headline: noHeadliner && !isSolo
          ? l10n.summaryNoWinner
          : lead.competitorName,
      caption: caption,
      subline: caption == null ? variant : null,
      muted: endedEarly,
      stats: noHeadliner
          ? const <PostGameHeroStat>[]
          : [
              PostGameHeroStat(
                label: l10n.summaryTurns,
                value: StatFormatter.fmtInt(lead.turnsCompleted),
              ),
              PostGameHeroStat(
                label: l10n.summaryDarts,
                value: StatFormatter.fmtInt(lead.totalDarts),
              ),
            ],
    );

    if (isSolo) return hero;

    final columns = [
      for (final c in competitors)
        PostGameBreakdownColumn(
          name: c.competitorName,
          emphasize: c.competitorId == winnerId,
        ),
    ];
    PostGameBreakdownRow row(
      String category,
      String Function(AtcCompetitorResult) cell,
    ) {
      return PostGameBreakdownRow(
        category: category,
        values: [for (final c in competitors) cell(c)],
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        hero,
        const SizedBox(height: AppSpacing.space6),
        PostGameStatsBreakdown(
          columns: columns,
          rows: [
            row(l10n.summaryTurns, (c) => '${c.turnsCompleted}'),
            row(l10n.summaryDarts, (c) => '${c.totalDarts}'),
            row(l10n.summaryLastTargetHit, (c) => '${c.lastTargetHit}'),
            row(l10n.summaryFinished, (c) => c.finished ? l10n.commonYes : '—'),
          ],
        ),
      ],
    );
  }
}
