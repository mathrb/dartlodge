// Player routes: the Player Statistics page is the only player page, so
// /players/:id has no page of its own; Edit Player is a flat child at
// /players/:id/edit, and /players/add is never taken for a player id.

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';

import 'package:dart_lodge/app/app_router.dart';

void main() {
  late ProviderContainer container;
  late GoRouter router;

  setUp(() {
    container = ProviderContainer();
    router = container.read(routerProvider);
  });
  tearDown(() => container.dispose());

  RouteMatchList match(String location) =>
      router.configuration.findMatch(Uri.parse(location));

  String lastPath(RouteMatchList m) => m.last.route.path;

  test('editPlayer builds the flat edit location', () {
    expect(GameRoutes.editPlayer('p1'), '/players/p1/edit');
  });

  test('/players/<id>/edit matches the edit route', () {
    final m = match(GameRoutes.editPlayer('p1'));
    expect(m.isError, isFalse);
    expect(lastPath(m), ':playerId/edit');
    expect(m.pathParameters['playerId'], 'p1');
  });

  test('/players/add still matches the create route', () {
    final m = match(GameRoutes.addPlayer);
    expect(m.isError, isFalse);
    expect(lastPath(m), 'add');
  });

  test('/players/<id> has no page (falls through to the error page)', () {
    expect(match('/players/p1').isError, isTrue);
  });
}
