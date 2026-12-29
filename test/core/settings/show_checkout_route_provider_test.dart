import 'package:flutter_test/flutter_test.dart';
import 'package:riverpod/riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:dart_lodge/core/settings/show_checkout_route_provider.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  ProviderContainer makeContainer() {
    final container = ProviderContainer();
    addTearDown(container.dispose);
    return container;
  }

  test('the route is shown when nothing is stored', () async {
    SharedPreferences.setMockInitialValues({});
    expect(
      await makeContainer().read(showCheckoutRouteProvider.future),
      isTrue,
    );
  });

  test('hiding it survives a restart', () async {
    SharedPreferences.setMockInitialValues({});
    final container = makeContainer();
    await container.read(showCheckoutRouteProvider.future);
    await container.read(showCheckoutRouteProvider.notifier).setEnabled(false);
    expect(container.read(showCheckoutRouteProvider).value, isFalse);

    expect(
      await makeContainer().read(showCheckoutRouteProvider.future),
      isFalse,
    );
  });
}
