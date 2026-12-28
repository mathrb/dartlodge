import 'package:dart_lodge/features/auto_scorer/domain/entities/board_point.dart';

/// A confirmed dart the model stopped detecting when a newer dart of the same
/// visit landed: most likely hidden by it (`DartTracker` holds the rule).
///
/// [x]/[y] are where it was last detected, normalised 0–1 in the same space as
/// `PredictedDart`. The newer dart can have nudged it, so this is a pre-label to
/// review, not a ground truth. It is never a predicted dart of the frame: the
/// model did not see it there.
class OccludedDart {
  final double x;
  final double y;

  /// Canonical segment string the dart was scored as.
  final String segment;

  /// Frames between the confirmation of the dart and its disappearance.
  final int seenFrames;

  /// Consecutive frames it has been missing when reported.
  final int missingFrames;

  const OccludedDart({
    required this.x,
    required this.y,
    required this.segment,
    required this.seenFrames,
    required this.missingFrames,
  });

  OccludedDart.at(
    BoardPoint imagePosition, {
    required this.segment,
    required this.seenFrames,
    required this.missingFrames,
  })  : x = imagePosition.x,
        y = imagePosition.y;

  Map<String, dynamic> toJson() => {
        'x': x,
        'y': y,
        'segment': segment,
        'seen_frames': seenFrames,
        'missing_frames': missingFrames,
      };

  factory OccludedDart.fromJson(Map<String, dynamic> json) => OccludedDart(
        x: (json['x'] as num).toDouble(),
        y: (json['y'] as num).toDouble(),
        segment: json['segment'] as String,
        seenFrames: json['seen_frames'] as int? ?? 0,
        missingFrames: json['missing_frames'] as int? ?? 0,
      );
}
