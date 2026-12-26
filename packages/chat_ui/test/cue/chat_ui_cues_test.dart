/// The viewport's cues through the chrome's door, once a host joins them.
library;

import 'package:chat_scroll_view/chat_scroll_view.dart';
import 'package:chat_ui/chat_ui.dart';
import 'package:chrome_foundation/chrome_foundation.dart';
import 'package:chrome_foundation/testing.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('each cue of the viewport is a moment of the door bound now', () {
    ChatUiCues.bindViewport();
    // Bound after: the join looks the door up as it plays.
    final sink = RecordingChromeCueSink();
    ChromeCues.bind(ChromeCues(table: ChromeCueTable.android, sink: sink));
    addTearDown(() {
      ChatUiCues.unbindViewport();
      ChromeCues.unbind();
    });
    ChatViewportCue.values.forEach(ChatViewportCues.play);
    expect(sink.moments, [
      ChromeMoment.messageHeld,
      ChromeMoment.reactionStripTurned,
    ]);
    ChatUiCues.unbindViewport();
    expect(ChatViewportCues.play, ChatViewportCues.system);
  });
}
