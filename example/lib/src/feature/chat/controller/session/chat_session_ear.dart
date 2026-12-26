import 'package:chat_scroll_view_example/src/common/util/teardown_stack.dart';
import 'package:chat_scroll_view_example/src/feature/audio/controller/app_audio.dart';
import 'package:chat_scroll_view_example/src/feature/audio/controller/app_playback.dart';
import 'package:chat_scroll_view_example/src/feature/chat/controller/session/chat_session_commands.dart';
import 'package:chat_scroll_view_example/src/feature/chat/controller/session/chat_session_composer.dart';
import 'package:chat_scroll_view_example/src/feature/chat/controller/session/chat_session_header.dart';
import 'package:chat_scroll_view_example/src/feature/chat/controller/session/chat_session_media.dart';
import 'package:chat_scroll_view_example/src/feature/chat/controller/session/chat_session_search.dart';
import 'package:chat_ui/chat_ui.dart';
import 'package:flutter/foundation.dart';

/// What the phone at the ear and its volume keys start in the open chat, while
/// it is what the user looks at.
final class ChatSession$Ear {
  /// Hears the ear and the keys of [audio] while [isRead] says the chat is
  /// seen and nothing played once by [playback] covers it.
  ///
  /// The rows of [media] play, the control of [composer] records. The input,
  /// the panel, the open menus of [commands] and [header], and [search] say
  /// what may start.
  ChatSession$Ear(
    TeardownStack teardowns, {
    required AppAudio audio,
    required AppPlayback playback,
    required ValueListenable<bool> isRead,
    required ChatSession$Media media,
    required ChatSession$Composer composer,
    required ChatSession$Commands commands,
    required ChatSession$Search search,
    required ChatSession$Header header,
  }) : _isRead = isRead,
       _once = playback.once {
    final record = composer.recording?.control;
    _raise = switch (audio.ear) {
      final detector? => teardowns.own<ChatRaiseCoordinator>(
        ChatRaiseCoordinator(
          detector: detector,
          policy: ChatRaisePolicy.of(audio.platform),
          playback: media.sounds.items,
          record: record,
          entries: () => media.sounds.entries,
          facts: () => ChatRaiseFacts(
            isCovered: commands.menu.isPresenting || header.isMenuOpen,
            hasText: !composer.input.composer.richText.isEmpty,
            isEditing: composer.input.editing.value != null,
            isSearching: search.controller.isOpen,
            panel: _panelOf(composer),
          ),
        ),
        (raise) => raise.dispose(),
      ),
      null => null,
    };
    _keys = switch (audio.volumeKeys) {
      final keys? => teardowns.own<ChatVolumeKeyStart>(
        ChatVolumeKeyStart(
          keys: keys,
          playback: media.sounds.items,
          candidates: media.state.startCandidates,
          record: record,
        ),
        (keys) => keys.dispose(),
      ),
      null => null,
    };
    if (_raise == null && _keys == null) return;
    for (final source in <Listenable>[_isRead, ?_once]) {
      source.addListener(_update);
      teardowns.add(() => source.removeListener(_update));
    }
    _update();
  }

  final ValueListenable<bool> _isRead;
  final ViewOnceController? _once;
  late final ChatRaiseCoordinator? _raise;
  late final ChatVolumeKeyStart? _keys;

  // The panel searched is pulled up over the chat.
  static ChatRaisePanel _panelOf(ChatSession$Composer composer) {
    final input = composer.input;
    if (!input.presentation.state.value.isVisible) return ChatRaisePanel.closed;
    return input.shell.search.value.isOpen
        ? ChatRaisePanel.expanded
        : ChatRaisePanel.open;
  }

  void _update() {
    final isInFront =
        _isRead.value &&
        switch (_once?.value) {
          null || ViewOnceState$Closed() => true,
          ViewOnceState$Shown() || ViewOnceState$Leaving() => false,
        };
    _raise?.isInFront = isInFront;
    _keys?.isInFront = isInFront;
  }
}
