import 'dart:async';

import 'package:chat_scroll_view/chat_scroll_view.dart';
import 'package:chat_scroll_view_example/src/common/model/chat_id.dart';
import 'package:chat_scroll_view_example/src/common/model/chat_message.dart';
import 'package:chat_scroll_view_example/src/feature/audio/controller/app_playback.dart';
import 'package:chat_ui/chat_ui.dart';
import 'package:collection/collection.dart';
import 'package:content_model/content_model.dart';
import 'package:flutter/foundation.dart';
import 'package:mpx_player/mpx_player.dart';

/// What an open chat gives the app's player: its voices, round videos and
/// music, each going on to the next in the chat.
///
/// It lives with the chat's screen, and what plays goes on without it.
/// [AppPlayback.open] makes it.
final class ChatPlayback {
  /// The playback of [chat], whose messages are [source]'s.
  ChatPlayback({
    required this.chat,
    required ChatDataSource source,
    required AppPlayback app,
    required VoidCallback onClose,
  }) : _source = source,
       _app = app,
       _onClose = onClose;

  /// The chat.
  final ChatId chat;

  final ChatDataSource _source;
  final AppPlayback _app;
  final VoidCallback _onClose;
  final Map<MediaItemId, int> _$messages = {};

  /// Brings a message of the chat into view and marks it, for the bar's text;
  /// null while no list shows.
  ValueChanged<int>? reveal;

  /// Whether the chat may be left, or what plays be closed: asked before the
  /// bar does either. Null lets it.
  FutureOr<bool> Function()? mayLeave;

  /// What the chat's rows play through.
  late final ChatItemPlayback items = ChatItemPlayback(
    player: _app.player,
    owner: chat,
    entryOf: _entryOf,
    startOf: (entry) => _app.memory.positionOf(entry.key),
    queueOf: _queueOf,
  );

  /// Whether the content of the message [id] was opened in this run.
  bool isOpened(int id) => _app.openedContent.has(chat, id);

  /// A row shows [message]: its items may be asked for from now on.
  void shows(IChatMessage message) {
    if (message case ChatMessage$User(:final id, :final media)) {
      for (final item in media) {
        _$messages[item.id] = id;
      }
    }
  }

  /// The message [item] is in; null for one no row showed, or that is gone.
  int? messageOf(MediaItemId item) => switch (_$messages[item]) {
    final id? when _holds(id, item) => id,
    _ => null,
  };

  bool _holds(int message, MediaItemId item) =>
      switch (_source.getMessage(message)) {
        ChatMessage$User(:final media) => media.any((held) => held.id == item),
        _ => false,
      };

  ChatPlaybackEntry? _entryOf(MediaItemId item) => switch (messageOf(item)) {
    final id? => _entriesOf(
      _source.getMessage(id)!,
    ).firstWhereOrNull((entry) => entry.item.id == item),
    null => null,
  };

  List<ChatPlaybackEntry> _entriesOf(IChatMessage message) =>
      _app.entriesOf(chat, message);

  // The outbox keeps the source for the app's run, so what plays reads on in
  // it when the chat is left.
  PlaybackQueue _queueOf(ChatPlaybackEntry entry) => PlaybackSourceQueue(
    ChatHistoryQueueSource(
      start: entry,
      open: () => ChatPlaybackHistory(source: _source, onClose: () {}),
      entriesOf: _entriesOf,
    ),
    policy: PlaybackQueuePolicy.of(_app.platform),
  );

  /// The chat's screen is gone. Idempotent.
  void close() {
    _onClose();
    reveal = null;
    mayLeave = null;
    items.dispose();
  }
}
