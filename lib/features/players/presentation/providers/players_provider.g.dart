// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'players_provider.dart';

// **************************************************************************
// RiverpodGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// ignore_for_file: type=lint, type=warning
/// Whether [playerId] has any game history, so it cannot be deleted
/// (`PlayerRepository.hasGameHistory`). Read before offering the delete
/// confirmation, and watched by the edit page to disable its delete button.
/// `EditPlayerNotifier.deletePlayer` still handles the race where a game
/// starts between this check and the delete.

@ProviderFor(playerHasGameHistory)
final playerHasGameHistoryProvider = PlayerHasGameHistoryFamily._();

/// Whether [playerId] has any game history, so it cannot be deleted
/// (`PlayerRepository.hasGameHistory`). Read before offering the delete
/// confirmation, and watched by the edit page to disable its delete button.
/// `EditPlayerNotifier.deletePlayer` still handles the race where a game
/// starts between this check and the delete.

final class PlayerHasGameHistoryProvider
    extends $FunctionalProvider<AsyncValue<bool>, bool, FutureOr<bool>>
    with $FutureModifier<bool>, $FutureProvider<bool> {
  /// Whether [playerId] has any game history, so it cannot be deleted
  /// (`PlayerRepository.hasGameHistory`). Read before offering the delete
  /// confirmation, and watched by the edit page to disable its delete button.
  /// `EditPlayerNotifier.deletePlayer` still handles the race where a game
  /// starts between this check and the delete.
  PlayerHasGameHistoryProvider._({
    required PlayerHasGameHistoryFamily super.from,
    required String super.argument,
  }) : super(
         retry: null,
         name: r'playerHasGameHistoryProvider',
         isAutoDispose: true,
         dependencies: null,
         $allTransitiveDependencies: null,
       );

  @override
  String debugGetCreateSourceHash() => _$playerHasGameHistoryHash();

  @override
  String toString() {
    return r'playerHasGameHistoryProvider'
        ''
        '($argument)';
  }

  @$internal
  @override
  $FutureProviderElement<bool> $createElement($ProviderPointer pointer) =>
      $FutureProviderElement(pointer);

  @override
  FutureOr<bool> create(Ref ref) {
    final argument = this.argument as String;
    return playerHasGameHistory(ref, argument);
  }

  @override
  bool operator ==(Object other) {
    return other is PlayerHasGameHistoryProvider && other.argument == argument;
  }

  @override
  int get hashCode {
    return argument.hashCode;
  }
}

String _$playerHasGameHistoryHash() =>
    r'73963dd92b91fdd074de1e35af703c814ec92d3f';

/// Whether [playerId] has any game history, so it cannot be deleted
/// (`PlayerRepository.hasGameHistory`). Read before offering the delete
/// confirmation, and watched by the edit page to disable its delete button.
/// `EditPlayerNotifier.deletePlayer` still handles the race where a game
/// starts between this check and the delete.

final class PlayerHasGameHistoryFamily extends $Family
    with $FunctionalFamilyOverride<FutureOr<bool>, String> {
  PlayerHasGameHistoryFamily._()
    : super(
        retry: null,
        name: r'playerHasGameHistoryProvider',
        dependencies: null,
        $allTransitiveDependencies: null,
        isAutoDispose: true,
      );

  /// Whether [playerId] has any game history, so it cannot be deleted
  /// (`PlayerRepository.hasGameHistory`). Read before offering the delete
  /// confirmation, and watched by the edit page to disable its delete button.
  /// `EditPlayerNotifier.deletePlayer` still handles the race where a game
  /// starts between this check and the delete.

  PlayerHasGameHistoryProvider call(String playerId) =>
      PlayerHasGameHistoryProvider._(argument: playerId, from: this);

  @override
  String toString() => r'playerHasGameHistoryProvider';
}

@ProviderFor(EditPlayerNotifier)
final editPlayerProvider = EditPlayerNotifierProvider._();

final class EditPlayerNotifierProvider
    extends $NotifierProvider<EditPlayerNotifier, PlayerFormState> {
  EditPlayerNotifierProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'editPlayerProvider',
        isAutoDispose: true,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$editPlayerNotifierHash();

  @$internal
  @override
  EditPlayerNotifier create() => EditPlayerNotifier();

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(PlayerFormState value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<PlayerFormState>(value),
    );
  }
}

String _$editPlayerNotifierHash() =>
    r'2850562bcbdffe87805f9709260f3beb278fa5c4';

abstract class _$EditPlayerNotifier extends $Notifier<PlayerFormState> {
  PlayerFormState build();
  @$mustCallSuper
  @override
  WhenComplete runBuild() {
    final ref = this.ref as $Ref<PlayerFormState, PlayerFormState>;
    final element =
        ref.element
            as $ClassProviderElement<
              AnyNotifier<PlayerFormState, PlayerFormState>,
              PlayerFormState,
              Object?,
              Object?
            >;
    return element.handleCreate(ref, build);
  }
}

@ProviderFor(CreatePlayerNotifier)
final createPlayerProvider = CreatePlayerNotifierProvider._();

final class CreatePlayerNotifierProvider
    extends $NotifierProvider<CreatePlayerNotifier, PlayerFormState> {
  CreatePlayerNotifierProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'createPlayerProvider',
        isAutoDispose: true,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$createPlayerNotifierHash();

  @$internal
  @override
  CreatePlayerNotifier create() => CreatePlayerNotifier();

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(PlayerFormState value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<PlayerFormState>(value),
    );
  }
}

String _$createPlayerNotifierHash() =>
    r'be619545cdaae5137910acd0008fad925a53e022';

abstract class _$CreatePlayerNotifier extends $Notifier<PlayerFormState> {
  PlayerFormState build();
  @$mustCallSuper
  @override
  WhenComplete runBuild() {
    final ref = this.ref as $Ref<PlayerFormState, PlayerFormState>;
    final element =
        ref.element
            as $ClassProviderElement<
              AnyNotifier<PlayerFormState, PlayerFormState>,
              PlayerFormState,
              Object?,
              Object?
            >;
    return element.handleCreate(ref, build);
  }
}
