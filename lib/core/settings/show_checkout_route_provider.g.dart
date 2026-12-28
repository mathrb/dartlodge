// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'show_checkout_route_provider.dart';

// **************************************************************************
// RiverpodGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// ignore_for_file: type=lint, type=warning
/// Whether the checkout drills (Catch 40, Checkout Practice) show the suggested
/// checkout route, default **on**. A player who practises from memory turns it
/// off from the drill's menu. It only changes the display, so it is a
/// preference and not part of the game config.

@ProviderFor(ShowCheckoutRoute)
final showCheckoutRouteProvider = ShowCheckoutRouteProvider._();

/// Whether the checkout drills (Catch 40, Checkout Practice) show the suggested
/// checkout route, default **on**. A player who practises from memory turns it
/// off from the drill's menu. It only changes the display, so it is a
/// preference and not part of the game config.
final class ShowCheckoutRouteProvider
    extends $AsyncNotifierProvider<ShowCheckoutRoute, bool> {
  /// Whether the checkout drills (Catch 40, Checkout Practice) show the suggested
  /// checkout route, default **on**. A player who practises from memory turns it
  /// off from the drill's menu. It only changes the display, so it is a
  /// preference and not part of the game config.
  ShowCheckoutRouteProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'showCheckoutRouteProvider',
        isAutoDispose: false,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$showCheckoutRouteHash();

  @$internal
  @override
  ShowCheckoutRoute create() => ShowCheckoutRoute();
}

String _$showCheckoutRouteHash() => r'cf7a6944ab01f9a2a9fcef8e890fe3c60433a685';

/// Whether the checkout drills (Catch 40, Checkout Practice) show the suggested
/// checkout route, default **on**. A player who practises from memory turns it
/// off from the drill's menu. It only changes the display, so it is a
/// preference and not part of the game config.

abstract class _$ShowCheckoutRoute extends $AsyncNotifier<bool> {
  FutureOr<bool> build();
  @$mustCallSuper
  @override
  WhenComplete runBuild() {
    final ref = this.ref as $Ref<AsyncValue<bool>, bool>;
    final element =
        ref.element
            as $ClassProviderElement<
              AnyNotifier<AsyncValue<bool>, bool>,
              AsyncValue<bool>,
              Object?,
              Object?
            >;
    return element.handleCreate(ref, build);
  }
}
