import 'package:chat_capabilities/chat_capabilities.dart' show ProtectionFlags;
import 'package:chat_scroll_view_example/src/feature/audio/controller/chat_playback.dart';
import 'package:chat_scroll_view_example/src/feature/chat/controller/chat_actions.dart';
import 'package:chat_scroll_view_example/src/feature/chat/model/chat_action_outcome.dart';
import 'package:chat_scroll_view_example/src/feature/media_save/controller/chat_media_saves.dart';
import 'package:chat_ui/chat_ui.dart' show FullPlayerAction;
import 'package:content_model/content_model.dart' show MediaItem;
import 'package:flutter/foundation.dart';
import 'package:message_media/message_media.dart' show MediaItemAction;

/// What the open chat does with a track of the full player: the actions its
/// messages have elsewhere, by the same rights.
final class ChatTrackActions$Session implements ChatTrackActions {
  /// Runs [actions], saving through [saves]; [onOutcome] hears what came of
  /// one, and [changes] tells that a right is another.
  ChatTrackActions$Session({
    required this.changes,
    required ChatActions actions,
    required ChatMediaSaves saves,
    required ValueChanged<ChatActionOutcome> onOutcome,
  }) : _actions = actions,
       _saves = saves,
       _onOutcome = onOutcome;

  @override
  final Listenable changes;

  final ChatActions _actions;
  final ChatMediaSaves _saves;
  final ValueChanged<ChatActionOutcome> _onOutcome;

  // The saves of the track the player has.
  ChatViewerSaves? _$saves;

  ChatViewerSaves _savesOf(int message) => switch (_$saves) {
    final saves? when saves.messageId == message => saves,
    _ => _$saves = _saves.forViewer(message, source: ChatSaveSource.player),
  };

  @override
  Set<FullPlayerAction> of(int message, MediaItem item) => {
    if (!_actions.protectionOf([message]).contains(ProtectionFlags.forward))
      FullPlayerAction.forward,
    if (_actions.canShareFiles &&
        _actions.itemActionsOf(message, item).contains(MediaItemAction.share))
      FullPlayerAction.share,
    if (_savesOf(message).entryOf(item) != null) FullPlayerAction.save,
  };

  @override
  void act(FullPlayerAction action, int message, MediaItem item) =>
      _onOutcome(switch (action) {
        FullPlayerAction.forward => _actions.forward([message]),
        FullPlayerAction.share => _actions.actOn(
          message,
          item,
          MediaItemAction.share,
        ),
        FullPlayerAction.save => _actions.saveViewed(_savesOf(message), item),
        FullPlayerAction.showInChat => _actions.showMessage(message),
      });
}
