import 'dart:async';

import 'package:chat_ui/src/full_player/full_player_seams.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mpx_player/mpx_player.dart' show PlaybackItem;

/// What a [PlayerCastContract] run needs: the seam and the devices behind it.
final class PlayerCastHarness {
  /// A harness over [cast], with no device yet.
  const PlayerCastHarness({
    required this.cast,
    required this.item,
    required this.chosen,
    required this.setDevices,
    this.close,
  });

  /// The seam under test.
  final PlayerCast cast;

  /// An item that plays.
  final PlaybackItem item;

  /// How often the host has shown its devices.
  final int Function() chosen;

  /// Whether there are devices now, and which one is [used].
  final FutureOr<void> Function({required bool present, String? used})
  setDevices;

  /// Releases the seam after the test.
  final FutureOr<void> Function()? close;
}

/// The behaviour every [PlayerCast] must have, as a test suite to run against
/// an implementation.
abstract final class PlayerCastContract {
  /// Runs the [PlayerCast] contract against the harnesses [create] returns;
  /// [create] is called once per test.
  static void run(FutureOr<PlayerCastHarness> Function() create) {
    group('PlayerCast contract', () {
      late PlayerCastHarness h;
      setUp(() async => h = await create());
      tearDown(() async => h.close?.call());

      test('tells of the devices, and of the one used, as they change, each '
          'once', () async {
        final told = <PlayerCastState>[];
        void listen() => told.add(h.cast.state.value);
        expect(h.cast.state.value, isA<PlayerCastState$Unavailable>());
        h.cast.state.addListener(listen);
        await h.setDevices(present: true);
        await h.setDevices(present: true);
        await h.setDevices(present: true, used: 'Kitchen');
        await h.setDevices(present: false);
        await pumpEventQueue();
        h.cast.state.removeListener(listen);
        await h.setDevices(present: true);
        await pumpEventQueue();
        expect(told, const [
          PlayerCastState.available(),
          PlayerCastState.connected('Kitchen'),
          PlayerCastState.unavailable(),
        ]);
      });

      test('shows the devices when one is to be chosen, and connects to '
          'nothing by itself', () async {
        await h.setDevices(present: true);
        h.cast.choose(h.item);
        await pumpEventQueue();
        expect(h.chosen(), 1);
        expect(h.cast.state.value, isA<PlayerCastState$Available>());
      });
    });
  }
}
