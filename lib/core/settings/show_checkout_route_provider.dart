import 'package:dart_lodge/core/persistence/database_provider.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

part 'show_checkout_route_provider.g.dart';

const _kShowCheckoutRouteKey = 'practice_show_checkout_route';

/// Whether the checkout drills (Catch 40, Checkout Practice) show the suggested
/// checkout route, default **on**. A player who practises from memory turns it
/// off from the drill's menu. It only changes the display, so it is a
/// preference and not part of the game config.
@Riverpod(keepAlive: true)
class ShowCheckoutRoute extends _$ShowCheckoutRoute {
  @override
  Future<bool> build() async {
    final prefs = await ref.watch(sharedPreferencesProvider.future);
    return prefs.getBool(_kShowCheckoutRouteKey) ?? true;
  }

  Future<void> setEnabled(bool enabled) async {
    final prefs = await ref.read(sharedPreferencesProvider.future);
    await prefs.setBool(_kShowCheckoutRouteKey, enabled);
    state = AsyncData(enabled);
  }
}
