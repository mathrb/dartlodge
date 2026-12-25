// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'game_scoreboard_provider.dart';

// **************************************************************************
// RiverpodGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// ignore_for_file: type=lint, type=warning
/// The scores of one finished game of the history list, null for a drill
/// that has none to compare.
///
/// Each one replays the events of its game, so the list only asks for the
/// cards it builds. The result is kept: a completed game never changes.

@ProviderFor(gameScoreboard)
final gameScoreboardProvider = GameScoreboardFamily._();

/// The scores of one finished game of the history list, null for a drill
/// that has none to compare.
///
/// Each one replays the events of its game, so the list only asks for the
/// cards it builds. The result is kept: a completed game never changes.

final class GameScoreboardProvider
    extends
        $FunctionalProvider<
          AsyncValue<GameScoreboard?>,
          GameScoreboard?,
          FutureOr<GameScoreboard?>
        >
    with $FutureModifier<GameScoreboard?>, $FutureProvider<GameScoreboard?> {
  /// The scores of one finished game of the history list, null for a drill
  /// that has none to compare.
  ///
  /// Each one replays the events of its game, so the list only asks for the
  /// cards it builds. The result is kept: a completed game never changes.
  GameScoreboardProvider._({
    required GameScoreboardFamily super.from,
    required (String, GameType) super.argument,
  }) : super(
         retry: null,
         name: r'gameScoreboardProvider',
         isAutoDispose: true,
         dependencies: null,
         $allTransitiveDependencies: null,
       );

  @override
  String debugGetCreateSourceHash() => _$gameScoreboardHash();

  @override
  String toString() {
    return r'gameScoreboardProvider'
        ''
        '$argument';
  }

  @$internal
  @override
  $FutureProviderElement<GameScoreboard?> $createElement(
    $ProviderPointer pointer,
  ) => $FutureProviderElement(pointer);

  @override
  FutureOr<GameScoreboard?> create(Ref ref) {
    final argument = this.argument as (String, GameType);
    return gameScoreboard(ref, argument.$1, argument.$2);
  }

  @override
  bool operator ==(Object other) {
    return other is GameScoreboardProvider && other.argument == argument;
  }

  @override
  int get hashCode {
    return argument.hashCode;
  }
}

String _$gameScoreboardHash() => r'370351d1291024bdcc2ce6c682d3b743870abafc';

/// The scores of one finished game of the history list, null for a drill
/// that has none to compare.
///
/// Each one replays the events of its game, so the list only asks for the
/// cards it builds. The result is kept: a completed game never changes.

final class GameScoreboardFamily extends $Family
    with
        $FunctionalFamilyOverride<
          FutureOr<GameScoreboard?>,
          (String, GameType)
        > {
  GameScoreboardFamily._()
    : super(
        retry: null,
        name: r'gameScoreboardProvider',
        dependencies: null,
        $allTransitiveDependencies: null,
        isAutoDispose: true,
      );

  /// The scores of one finished game of the history list, null for a drill
  /// that has none to compare.
  ///
  /// Each one replays the events of its game, so the list only asks for the
  /// cards it builds. The result is kept: a completed game never changes.

  GameScoreboardProvider call(String gameId, GameType gameType) =>
      GameScoreboardProvider._(argument: (gameId, gameType), from: this);

  @override
  String toString() => r'gameScoreboardProvider';
}
