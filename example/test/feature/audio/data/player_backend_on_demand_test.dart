/// A backend made with the first thing it plays, and not before.
///
/// **Seam:** `PlayerBackend$OnDemand` over a counted `FakePlayerBackend`.
library;

import 'package:chat_scroll_view_example/src/feature/audio/data/player_backend_on_demand.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mpx_core/mpx_core.dart' show MediaKey;
import 'package:mpx_core/testing.dart' show FakeSoundArbiter;
import 'package:mpx_player/testing.dart';

void main() {
  test('it is made with the first engine, once', () {
    final made = <FakePlayerBackend>[];
    final arbiter = FakeSoundArbiter();
    final backend = PlayerBackend$OnDemand(
      arbiter: arbiter,
      make: () {
        made.add(FakePlayerBackend());
        return made.last;
      },
    );

    expect(backend.arbiter, same(arbiter));
    expect(made, isEmpty);

    backend
      ..create(const MediaKey.remote('a'))
      ..create(const MediaKey.remote('b'));

    expect(made, hasLength(1));
    expect(made.single.created, hasLength(2));
  });
}
