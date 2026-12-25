import 'dart:async';
import 'dart:convert';
import 'dart:math';

import 'package:chat_scroll_view/chat_scroll_view.dart'
    show ChatInlineGesture, ChatStickerActivated;
import 'package:content_model/content_model.dart'
    show ContentKey, ContentKey$Unicode;
import 'package:flutter/foundation.dart';

/// One tap of a batch: the effect it played and when.
@immutable
final class EmojiInteractionTap {
  /// The effect number [effect], [offset] after the batch's first tap.
  const EmojiInteractionTap({required this.effect, required this.offset});

  /// Which of the emoji's effects played, counted from 1.
  final int effect;

  /// How long after the batch's first tap it came.
  final Duration offset;

  @override
  bool operator ==(Object other) =>
      other is EmojiInteractionTap &&
      other.effect == effect &&
      other.offset == offset;

  @override
  int get hashCode => Object.hash(effect, offset);

  @override
  String toString() => 'EmojiInteractionTap($effect at $offset)';
}

/// The taps on the emoji of one message, sent to the other user as one
/// interaction.
@immutable
final class EmojiInteractionBatch {
  /// [taps] on the emoji [emoticon] of [messageId].
  const EmojiInteractionBatch({
    required this.messageId,
    required this.emoticon,
    required this.taps,
  });

  /// The message tapped.
  final int messageId;

  /// The emoji as its sender wrote it, or a custom emoji's key.
  final String emoticon;

  /// The taps, their offsets rising from zero.
  final List<EmojiInteractionTap> taps;

  /// The taps as the wire carries them: `{"v":1,"a":[{"i":2,"t":0.3}]}`,
  /// `i` the effect and `t` the offset in seconds.
  String get interaction => jsonEncode({
    'v': 1,
    'a': [
      for (final tap in taps)
        {'i': tap.effect, 't': tap.offset.inMilliseconds / 1000},
    ],
  });

  @override
  bool operator ==(Object other) =>
      other is EmojiInteractionBatch &&
      other.messageId == messageId &&
      other.emoticon == emoticon &&
      listEquals(other.taps, taps);

  @override
  int get hashCode => Object.hash(messageId, emoticon, Object.hashAll(taps));

  @override
  String toString() =>
      'EmojiInteractionBatch(messageId: $messageId, emoticon: $emoticon, '
      'interaction: $interaction)';
}

/// The chat an [EmojiInteractionBatcher] sends for: the host's seam over
/// its network and its emoji effects.
abstract interface class EmojiInteractionSink {
  /// Whether the chat takes interactions: one with another user, not the
  /// saved messages, a group or a secret chat.
  bool get canInteract;

  /// How many effects [emoji] has; 0 for one with none, which is not an
  /// interaction.
  int effectCountOf(ContentKey emoji);

  /// Sends [batch] to the other user.
  void send(EmojiInteractionBatch batch);
}

/// Gathers the taps on a message's large emoji into batches for the other
/// user.
///
/// A batch goes out [debounce] after its last tap, and no later than
/// [window] after its first: a receiver may drop a tap whose offset is
/// past a second or does not rise. A tap on another message sends the batch
/// at once. Offsets come from the taps' own monotonic times, so they are the
/// taps' and not the handler's.
final class EmojiInteractionBatcher {
  /// A batcher sending to [sink]; [random] picks the effect of each tap.
  EmojiInteractionBatcher(this.sink, {Random? random})
    : _random = random ?? Random();

  /// How long after its last tap a batch goes out.
  static const Duration debounce = Duration(milliseconds: 500);

  /// How long after its first tap a batch goes out at the latest.
  static const Duration window = Duration(seconds: 1);

  /// Where the batches go.
  final EmojiInteractionSink sink;

  final Random _random;
  ({int messageId, String emoticon, Duration first})? _batch;
  final List<EmojiInteractionTap> _taps = [];
  Timer? _debounceTimer;
  Timer? _windowTimer;
  bool _$disposed = false;

  /// Whether [dispose] ran.
  bool get isDisposed => _$disposed;

  /// A gesture landed on a message's large emoji; returns whether it is an
  /// interaction: a tap, not a long press, on an emoji with an effect, in a
  /// chat that takes them.
  bool onActivated(ChatStickerActivated activation) {
    if (_$disposed ||
        activation.gesture != ChatInlineGesture.tap ||
        !sink.canInteract) {
      return false;
    }
    final effects = sink.effectCountOf(activation.content);
    if (effects <= 0) return false;

    if (_batch case final batch?
        when batch.messageId != activation.messageId ||
            activation.tapTime - batch.first >= window) {
      _send();
    }
    final batch = _batch ??= _start(activation);
    final offset = activation.tapTime - batch.first;
    // A tap at the instant of the last one is the same tap to the receiver.
    if (_taps.isEmpty || offset > _taps.last.offset) {
      _taps.add(
        EmojiInteractionTap(
          effect: _random.nextInt(effects) + 1,
          offset: offset,
        ),
      );
    }
    _debounceTimer?.cancel();
    _debounceTimer = Timer(debounce, _send);
    return true;
  }

  ({int messageId, String emoticon, Duration first}) _start(
    ChatStickerActivated activation,
  ) {
    _windowTimer = Timer(window, _send);
    return (
      messageId: activation.messageId,
      emoticon: switch (activation.content) {
        ContentKey$Unicode(:final sequence) => sequence,
        final custom => custom.encoded,
      },
      first: activation.tapTime,
    );
  }

  void _send() {
    final batch = _batch;
    final taps = List<EmojiInteractionTap>.unmodifiable(_taps);
    _clear();
    if (batch == null) return;
    sink.send(
      EmojiInteractionBatch(
        messageId: batch.messageId,
        emoticon: batch.emoticon,
        taps: taps,
      ),
    );
  }

  void _clear() {
    _debounceTimer?.cancel();
    _windowTimer?.cancel();
    _debounceTimer = _windowTimer = null;
    _batch = null;
    _taps.clear();
  }

  /// Drops the batch not sent yet; nothing is sent after this.
  void dispose() {
    _$disposed = true;
    _clear();
  }
}
