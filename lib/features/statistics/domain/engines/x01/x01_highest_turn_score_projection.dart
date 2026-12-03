import 'dart:math';

import 'package:dart_lodge/core/utils/constants.dart';
import 'package:dart_lodge/features/game/domain/entities/game_event.dart';
import 'package:dart_lodge/features/statistics/domain/engines/projection_engine.dart';

/// Highest X01 visit: the max of `TurnEnded.turn_score` over non-bust visits
/// (x01.projections.md §7.4). A Double-In visit thrown before the player gets
/// in scores 0 (§5.2). Legacy events without `turn_score` fall back to the
/// dart sum.
class X01HighestTurnScoreProjection extends ProjectionEngine {
  static const _kDescriptor = ProjectionDescriptor(
    id: 'x01_highest_turn_score',
    supportedGameTypes: {GameType.x01},
    consumedEventTypes: {'DartThrown', 'TurnEnded'},
    scope: ProjectionScope.turn,
  );

  @override
  ProjectionDescriptor get descriptor => _kDescriptor;

  ProjectionContext? _context;
  int _highestTurnScore = 0;
  int _currentTurnScore = 0;

  @override
  void init(ProjectionContext context) {
    _context = context;
    _highestTurnScore = 0;
    _currentTurnScore = 0;
  }

  @override
  void apply(GameEvent event) {
    switch (event.eventType) {
      case 'DartThrown':
        final playerId = event.payload['player_id'] as String?;
        if (playerId != _context?.playerId) return;
        final seg = (event.payload['segment'] as num?)?.toInt();
        final mult = (event.payload['multiplier'] as num?)?.toInt();
        final score = (seg != null && mult != null)
            ? seg * mult
            : (event.payload['score'] as num?)?.toInt() ?? 0;
        _currentTurnScore += score;
      case 'TurnEnded':
        final playerId = event.payload['player_id'] as String?;
        if (playerId != _context?.playerId) return;
        final reason = event.payload['reason'] as String?;
        if (reason != 'bust') {
          // Prefer the scored delta (0 for a Double-In not-in visit); fall
          // back to the dart sum for legacy events that predate the field.
          final scored = (event.payload['turn_score'] as num?)?.toInt() ??
              _currentTurnScore;
          _highestTurnScore = max(_highestTurnScore, scored);
        }
        _currentTurnScore = 0;
    }
  }

  @override
  void reset(ProjectionScope scope) {
    if (scope == ProjectionScope.turn) {
      _currentTurnScore = 0;
    }
  }

  @override
  Map<String, dynamic> snapshot() {
    return {
      'highestTurnScore': _highestTurnScore,
      'currentTurnScore': _currentTurnScore,
    };
  }
}
