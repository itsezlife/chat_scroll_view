import 'dart:async';

import 'package:chat_scroll_view_example/src/feature/audio/controller/chat_recording.dart';
import 'package:chat_ui/chat_ui.dart';

/// A back in a chat's page, before the chat is there and after: it closes the
/// innermost layer, or leaves the chat, a recording asked about first.
final class ChatPageBack {
  /// Backs over the layers [surfaces] says are open, with the chat's
  /// [recording].
  const ChatPageBack({
    required ChatBackSurfaces surfaces,
    required ChatRecording? recording,
  }) : _surfaces = surfaces,
       _recording = recording;

  final ChatBackSurfaces _surfaces;
  final ChatRecording? _recording;

  bool _wouldLeave(ChatBackTrigger trigger) =>
      ChatBackPolicy.resolve(_surfaces.state, trigger) == ChatBackStep.leave;

  /// Whether the system's back would leave the chat now: none of its layers
  /// is open to close first.
  bool get leaves =>
      !(_recording?.holds ?? false) && _wouldLeave(ChatBackTrigger.system);

  /// One back from [trigger]; returns whether it left. [isThere] says whether
  /// the page still is, once the user answered about the recording.
  bool run(ChatBackTrigger trigger, {required bool Function() isThere}) {
    if (_recording case final recording?
        when recording.holds && _wouldLeave(trigger)) {
      unawaited(_leaveRecording(recording, isThere));
      return false;
    }
    return ChatBackLadder(_surfaces).run(trigger);
  }

  Future<void> _leaveRecording(
    ChatRecording recording,
    bool Function() isThere,
  ) async {
    if (await recording.letGo() && isThere()) _surfaces.leave();
  }
}
