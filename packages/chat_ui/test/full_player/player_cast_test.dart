/// The fake of a host that plays on other devices, held to the seam's
/// contract.
library;

import 'package:chat_ui/chat_ui.dart';
import 'package:chat_ui/testing.dart';

import '../playback/playback_entries.dart';

void main() {
  PlayerCastContract.run(() {
    final cast = FakePlayerCast();
    return PlayerCastHarness(
      cast: cast,
      item: voiceEntry(1).toItem()!,
      chosen: () => cast.chosen.length,
      setDevices: ({required present, used}) =>
          cast.state.value = switch (used) {
            final device? => PlayerCastState.connected(device),
            null when present => const PlayerCastState.available(),
            null => const PlayerCastState.unavailable(),
          },
      close: cast.state.dispose,
    );
  });
}
