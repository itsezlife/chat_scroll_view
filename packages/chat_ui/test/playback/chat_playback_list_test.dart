/// The fake list a queue goes through, held to the seam's contract.
library;

import 'package:chat_ui/testing.dart';

import 'playback_entries.dart';

void main() {
  ChatPlaybackListContract.run(() {
    final list = FakeChatPlaybackList(
      [voiceEntry(3), voiceEntry(4)],
      older: [
        [voiceEntry(1), voiceEntry(2)],
      ],
      newer: [
        [voiceEntry(5)],
        [voiceEntry(6)],
      ],
    );
    return ChatPlaybackListHarness(
      list: list,
      all: [for (var id = 1; id <= 6; id++) voiceEntry(id)],
      failNext: () => list.failNext = Exception('no net'),
      close: list.dispose,
    );
  });
}
