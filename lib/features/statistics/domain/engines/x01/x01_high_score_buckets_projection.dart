import 'package:dart_lodge/core/utils/constants.dart';
import 'package:dart_lodge/features/game/domain/entities/game_event.dart';
import 'package:dart_lodge/features/statistics/domain/engines/projection_engine.dart';

/// Counts X01 visits per high-score band (60-99, 100-139, 140-179, 180).
///
/// A visit is bucketed by what it scored: `TurnEnded.turn_score`, so a
/// Double-In visit thrown before the player gets in scores 0 and lands in no
/// band (x01.projections.md §5.2, §7.5). Legacy events without `turn_score`
/// fall back to the dart sum. Busts never count.
class X01HighScoreBucketsProjection extends ProjectionEngine {
  static const _kDescriptor = ProjectionDescriptor(
    id: 'x01.highScoreBuckets',
    supportedGameTypes: {GameType.x01},
    consumedEventTypes: {'DartThrown', 'TurnEnded'},
    scope: ProjectionScope.turn,
  );

  @override
  ProjectionDescriptor get descriptor => _kDescriptor;

  ProjectionContext? _context;
  int _currentTurnScore = 0;
  int _sixtyPlus = 0;
  int _oneHundredPlus = 0;
  int _oneFortyPlus = 0;
  int _onEighty = 0;

  @override
  void init(ProjectionContext context) {
    _context = context;
    _currentTurnScore = 0;
    _sixtyPlus = 0;
    _oneHundredPlus = 0;
    _oneFortyPlus = 0;
    _onEighty = 0;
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
          // The bust guard stays for legacy busts, which carry no turn_score.
          final s = (event.payload['turn_score'] as num?)?.toInt() ??
              _currentTurnScore;
          if (s == 180) {
            _onEighty++;
          } else if (s >= 140) {
            _oneFortyPlus++;
          } else if (s >= 100) {
            _oneHundredPlus++;
          } else if (s >= 60) {
            _sixtyPlus++;
          }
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
      'sixtyPlusTurns': _sixtyPlus,
      'oneHundredPlusTurns': _oneHundredPlus,
      'oneFortyPlusTurns': _oneFortyPlus,
      'oneEightyTurns': _onEighty,
    };
  }
}
