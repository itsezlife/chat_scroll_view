import 'dart:async';

import 'package:chat_scroll_view/chat_scroll_view.dart';
import 'package:chat_scroll_view_example/src/common/model/chat_delivery_kind.dart';
import 'package:chat_scroll_view_example/src/common/model/chat_id.dart';
import 'package:chat_scroll_view_example/src/common/model/chat_message.dart';
import 'package:chat_scroll_view_example/src/feature/audio/controller/app_playback.dart';
import 'package:chat_scroll_view_example/src/feature/message/model/message_sounds.dart';
import 'package:chat_scroll_view_example/src/feature/message/model/message_time.dart';
import 'package:chat_ui/chat_ui.dart';
import 'package:collection/collection.dart';
import 'package:content_model/content_model.dart';
import 'package:flutter/foundation.dart';
import 'package:message_media/message_media.dart'
    show MediaPlaybackRefusal, MediaRunningCountdown;
import 'package:mpx_core/mpx_core.dart' show SoundPlatform;
import 'package:mpx_player/mpx_player.dart';

/// What an open chat can do with a track of the full player, by its own
/// rights.
abstract interface class ChatTrackActions {
  /// Tells that [of] may answer otherwise.
  Listenable get changes;

  /// What may be done with [item] of [message] now.
  Set<FullPlayerAction> of(int message, MediaItem item);

  /// Does [action] with [item] of [message]; the chat says what came of it.
  void act(FullPlayerAction action, int message, MediaItem item);
}

/// What an open chat gives the app's player: its voices, round videos and
/// music, each going on to the next in the chat.
///
/// It lives with the chat's screen, and what plays goes on without it.
/// [AppPlayback.open] makes it.
final class ChatPlayback implements MessageSounds {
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

  /// The chat shows its list: goes to the message the bar led here for.
  void arrived() {
    if (_app.takeReveal(chat) case final message?) reveal?.call(message);
  }

  /// Says why a press did not play; null while the chat has no notices.
  ValueChanged<MediaPlaybackRefusal>? onRefused;

  /// Says why an item played once did not play; null while the chat has no
  /// notices.
  void Function(ViewOnceRequest request, ViewOnceRefusal refusal)?
  onOnceRefused;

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

  // In the chat with oneself there is nobody to open the user's own.
  @override
  bool isOpened(int id) =>
      peer.kind == ChatDeliveryKind.savedMessages ||
      switch (_source.getMessage(id)) {
        final ChatMessage$User message => _app.isOpened(chat, message),
        _ => _app.openedContent.has(chat, id),
      };

  // Its items may be asked for from now on.
  @override
  void shows(int messageId, List<MediaItem> items) {
    for (final item in items) {
      _$messages[item.id] = messageId;
    }
  }

  @override
  Listenable get openedChanges => _app.goneChanges;

  @override
  bool isSpent(int messageId) => switch (_source.getMessage(messageId)) {
    final ChatMessage$User message => _app.isGone(chat, message),
    _ => false,
  };

  @override
  MediaRunningCountdown? countdownOf(int messageId) => switch (_source
      .getMessage(messageId)) {
    final ChatMessage$User message => switch (_app.countdownOf(chat, message)) {
      final countdown? => (countdown: countdown, now: _app.now),
      null => null,
    },
    _ => null,
  };

  /// Whether [message] is a line that its content is gone, which stands alone.
  bool isLine(IChatMessage message) => isSpent(message.id);

  @override
  SoundPlatform get platform => _app.platform;

  @override
  ViewOnceController? get once => _app.once;

  /// What the player and the surface of an item played once say of the chat;
  /// the chat sets it as it opens.
  ({String name, ChatDeliveryKind kind}) peer = (
    name: '',
    kind: ChatDeliveryKind.privateChat,
  );

  /// The name of the group the chat is; null for any other chat.
  String? get group => switch (peer) {
    (:final name, kind: ChatDeliveryKind.group) when name.isNotEmpty => name,
    _ => null,
  };

  /// What the loaded messages have to play, the oldest first.
  Iterable<ChatPlaybackEntry> get entries => [
    for (final message in loaded)
      if (message case ChatMessage$User(media: [_, ...])) message,
  ].sorted((a, b) => a.id.compareTo(b.id)).expand(_entriesOf);

  /// The chat's messages that are loaded.
  Iterable<IChatMessage> get loaded => _source.loadedMessages;

  /// What the chat offers to do with a track beside playing it; null while it
  /// offers nothing.
  ChatTrackActions? get actions => _$actions;
  ChatTrackActions? _$actions;
  set actions(ChatTrackActions? value) {
    if (identical(value, _$actions)) return;
    _$actions?.changes.removeListener(_app.trackActionsChanged);
    _$actions = value?..changes.addListener(_app.trackActionsChanged);
    _app.trackActionsChanged();
  }

  @override
  ViewOnceRequest? onceOf(MediaItemId item) =>
      switch (_entryOf(item) ?? _pictureOf(item)) {
        final entry? => ViewOnceRequest(
          entry: entry,
          peerName: peer.name,
          isPersonal: peer.kind == ChatDeliveryKind.privateChat,
          isOwnChat: peer.kind == ChatDeliveryKind.savedMessages,
          timeLabel: switch (_source.getMessage(entry.messageId)) {
            ChatMessage$User(:final createdAt) => MessageTime.clock(createdAt),
            _ => '',
          },
          countdown: countdownOf(entry.messageId)?.countdown,
        ),
        null => null,
      };

  @override
  void onceRefused(ViewOnceRequest request, ViewOnceRefusal refusal) =>
      onOnceRefused?.call(request, refusal);

  @override
  void refused(MediaItemId item, MediaPlaybackRefusal refusal) {
    // What is opened once has words of its own, that name who sent it.
    if (refusal == MediaPlaybackRefusal.elsewhereOnly) {
      if (onceOf(item) case final request?) {
        return onceRefused(request, ViewOnceRefusal.elsewhereOnly);
      }
    }
    onRefused?.call(refusal);
  }

  /// Whether the account says that the message [id] was opened, and it was not
  /// by this device.
  bool wasOpenedElsewhere(int id) => switch (_source.getMessage(id)) {
    ChatMessage$User(contentOpened: true) => !_app.openedContent.has(chat, id),
    _ => false,
  };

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

  ChatPlaybackEntry? _pictureOf(MediaItemId item) => switch (messageOf(item)) {
    final id? => switch (_source.getMessage(id)) {
      final ChatMessage$User message => switch (message.media.firstWhereOrNull(
        (held) => held.id == item,
      )) {
        final held? when held.isVeiled => _app.onceEntryOf(chat, message, held),
        _ => null,
      },
      _ => null,
    },
    null => null,
  };

  List<ChatPlaybackEntry> _entriesOf(IChatMessage message) =>
      _app.entriesOf(chat, message);

  // The outbox keeps the source for the app's run, so what plays reads on in
  // it when the chat is left.
  PlaybackQueue _queueOf(ChatPlaybackEntry entry, PlaybackStart start) =>
      PlaybackSourceQueue(
        ChatHistoryQueueSource(
          start: entry,
          open: () => ChatPlaybackHistory(source: _source, onClose: () {}),
          entriesOf: _entriesOf,
        ),
        policy: PlaybackQueuePolicy.of(_app.platform),
        start: start,
      );

  /// The chat's screen is gone. Idempotent.
  void close() {
    _onClose();
    actions = null;
    reveal = null;
    mayLeave = null;
    onRefused = null;
    onOnceRefused = null;
    items.dispose();
  }
}
