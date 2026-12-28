import 'package:flutter/material.dart';
import 'package:dart_lodge/l10n/gen/app_localizations.dart';

import '../../../../core/utils/app_text_styles.dart';
import '../../../../core/utils/constants.dart';
import '../../domain/engines/stateless_catch_40_engine.dart';
import 'camera_first_density.dart';
import 'hero_metric_widget.dart';

/// The practice boards' hero: whose turn it is, what to aim at, and the round or
/// the score under it (DESIGN_SYSTEM.md §7.1). Same block on the manual and the
/// camera-first layouts.
class PracticeTargetDisplayWidget extends StatelessWidget {
  const PracticeTargetDisplayWidget({
    required this.gameType,
    required this.currentTarget,
    required this.practiceRound,
    required this.totalRounds,
    required this.score,
    required this.practiceAttempts,
    required this.practiceSuccesses,
    this.roundScore = 0,
    this.catch40DartsOnTarget = 0,
    this.catch40TargetRemaining = 0,
    this.currentPlayerName,
    this.showBust = false,
    super.key,
  });

  final GameType gameType;
  final int? currentTarget;
  final int practiceRound;
  final int? totalRounds;
  final int score;
  final int practiceAttempts;
  final int practiceSuccesses;
  final int roundScore;

  /// Number of darts already thrown at the current Catch 40 target across
  /// both visits (0–6). Drives the "Visit 1/2" / "Visit 2/2" caption so the
  /// player knows whether they're still on their first 3 darts or their
  /// final 3 (#324). Engine resets this to 0 when the target advances; the
  /// provider's `_advanceTurn` between visits preserves it.
  final int catch40DartsOnTarget;

  /// Remaining score needed to finish the current Catch 40 target. Shown
  /// as the large central number so the player sees exactly how much is
  /// left without mental arithmetic (#326). Equals the round's starting
  /// target at the beginning of the round and after a bust reset.
  final int catch40TargetRemaining;

  /// Whose turn it is, in multi-player ATC/Shanghai games; null in a solo
  /// drill (#276).
  final String? currentPlayerName;

  /// Catch 40 / Checkout Practice: the dart just thrown busted. The caption
  /// under the target reads BUST, in the error colour, for as long as this is
  /// set (the board clears it after 2 s). The caption keeps its size, so the
  /// layout does not move and nothing covers Undo, NEXT or the keypad.
  final bool showBust;

  /// Catch 40 / Checkout Practice: the target is checked out and the board
  /// waits for NEXT. The caption says so, where BUST shows after a miss.
  bool get _checkedOut => switch (gameType) {
    GameType.catch40 => catch40DartsOnTarget > 0 && catch40TargetRemaining == 0,
    GameType.checkoutPractice => practiceAttempts > 0 && currentTarget == 0,
    _ => false,
  };

  String get _targetLabel {
    // Catch 40: show how much is LEFT to finish the current target. This
    // updates as darts reduce remaining, so players see exactly what they
    // need to check out — no mental arithmetic (#326). After a bust the
    // engine resets remaining to the round's starting target, so the
    // display naturally reflects the reset too.
    if (gameType == GameType.catch40) return '$catch40TargetRemaining';
    final n = currentTarget;
    if (n == null) return '—';
    return switch (gameType) {
      // Round 21 is the Double-Bull finale (#588); rounds 1–20 are D{n}.
      GameType.bobs27 => n > 20 ? 'DB' : 'D$n',
      _ => '$n',
    };
  }

  String _secondaryMetric(AppLocalizations l10n) {
    if (_checkedOut) {
      if (gameType == GameType.checkoutPractice) {
        return '${l10n.summaryCheckedOut} '
            '${l10n.summaryCheckoutCount(practiceSuccesses)}';
      }
      // The engine credits the points on NEXT TARGET; show them now.
      final points = catch40CheckoutPoints(
        catch40DartsOnTarget,
        catch40TargetFor(practiceRound),
      );
      return l10n.gameCatch40CheckedOut(points, score + points);
    }
    return switch (gameType) {
      GameType.aroundTheClock =>
        // The big number above already IS the target — labelling this
        // counter "Number" looked like a stale duplicate of the target.
        // It's actually the round (full rotation of all competitors), so
        // say that (#288).
        l10n.gamePracticeRound(practiceRound),
      GameType.bobs27 => l10n.gamePracticeScore(score),
      GameType.shanghai => l10n.gameShanghaiProgress(
        score,
        practiceRound,
        totalRounds ?? 0,
      ),
      GameType.catch40 => l10n.gameCatch40Progress(
        catch40TargetFor(practiceRound),
        _catch40Visit(),
        score,
      ),
      GameType.checkoutPractice => _checkoutDartsThrown(l10n),
      _ => '',
    };
  }

  String _checkoutDartsThrown(AppLocalizations l10n) {
    // `practiceAttempts` here is the per-round dart count (#328). When a
    // target-successes quota is configured, surface success progress
    // alongside it ("Success 1/3 · 2 darts thrown") so the player can see
    // how close they are to completing the drill (#327). In ∞ mode
    // (totalRounds == null) there is no goal, only the checkouts so far.
    final dartsLine = l10n.gameDartsThrown(practiceAttempts);
    final target = totalRounds;
    if (target == null) {
      return '${l10n.summaryCheckoutCount(practiceSuccesses)}, $dartsLine';
    }
    return l10n.gameCheckoutSuccess(practiceSuccesses, target, dartsLine);
  }

  /// Catch 40 visit number (1 or 2). `catch40DartsOnTarget` runs 0..6 across
  /// a target; the second visit begins at dart 4 (index 3). After the 3rd
  /// dart of visit 1, the provider auto-advances to visit 2 keeping
  /// `dartsOnTarget` at 3 — so 3 is the first index of visit 2.
  int _catch40Visit() => catch40DartsOnTarget >= 3 ? 2 : 1;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final l10n = AppLocalizations.of(context);
    // Bob's 27 and Shanghai: the line under the target carries the score that
    // decides the game, so it is read from the oche like the target. The other
    // drills show a round or a progress counter there.
    final scoreDecides =
        gameType == GameType.bobs27 || gameType == GameType.shanghai;
    final compact = CameraFirstDensity.compactOf(context);
    final style = scoreDecides
        ? AppTextStyles.headlineMedium.copyWith(
            fontSize: compact ? 20 : 26,
            height: 1.1,
          )
        : AppTextStyles.labelLarge.copyWith(fontSize: 18, height: 1.1);
    final color = showBust || (gameType == GameType.bobs27 && score < 0)
        ? cs.error
        : scoreDecides || _checkedOut
        ? cs.onSurface
        : cs.onSurfaceVariant;

    return HeroMetricWidget(
      value: _targetLabel,
      playerName: currentPlayerName,
      secondary: showBust ? l10n.gameTurnBust : _secondaryMetric(l10n),
      secondaryStyle: style.copyWith(
        color: color,
        fontWeight: showBust || _checkedOut
            ? FontWeight.w700
            : FontWeight.w600,
      ),
    );
  }
}
