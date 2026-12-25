import 'dart:async';
import 'dart:developer' as dev;

import 'package:chat_scroll_view/chat_scroll_view.dart';
import 'package:flutter/foundation.dart';

/// What the saved reading position of a chat becomes after the viewport
/// moved: the band to save, the record to clear, or no change.
@immutable
sealed class ChatReadingPositionUpdate {
  const ChatReadingPositionUpdate();

  /// Saves [centerBand] for the next open.
  const factory ChatReadingPositionUpdate.save(ChatCenterBand centerBand) =
      ChatReadingPositionUpdate$Save;

  /// Clears the record: the next open goes to the unread boundary or the
  /// tail.
  const factory ChatReadingPositionUpdate.clear() =
      ChatReadingPositionUpdate$Clear;

  /// Keeps whatever is saved.
  const factory ChatReadingPositionUpdate.none() =
      ChatReadingPositionUpdate$None;
}

/// Saves [centerBand].
final class ChatReadingPositionUpdate$Save extends ChatReadingPositionUpdate {
  /// Saves [centerBand].
  const ChatReadingPositionUpdate$Save(this.centerBand);

  /// The band the next open restores.
  final ChatCenterBand centerBand;

  @override
  bool operator ==(Object other) =>
      other is ChatReadingPositionUpdate$Save && other.centerBand == centerBand;

  @override
  int get hashCode => centerBand.hashCode;

  @override
  String toString() => 'ChatReadingPositionUpdate.save($centerBand)';
}

/// Clears the saved band.
final class ChatReadingPositionUpdate$Clear extends ChatReadingPositionUpdate {
  /// Clears the saved band.
  const ChatReadingPositionUpdate$Clear();

  @override
  bool operator ==(Object other) => other is ChatReadingPositionUpdate$Clear;

  @override
  int get hashCode => (ChatReadingPositionUpdate$Clear).hashCode;

  @override
  String toString() => 'ChatReadingPositionUpdate.clear()';
}

/// Leaves the saved band as it is.
final class ChatReadingPositionUpdate$None extends ChatReadingPositionUpdate {
  /// Leaves the saved band as it is.
  const ChatReadingPositionUpdate$None();

  @override
  bool operator ==(Object other) => other is ChatReadingPositionUpdate$None;

  @override
  int get hashCode => (ChatReadingPositionUpdate$None).hashCode;

  @override
  String toString() => 'ChatReadingPositionUpdate.none()';
}

/// When a chat's reading position is saved and when a saved one is
/// restored.
///
/// | viewport                                   | record          |
/// | ------------------------------------------ | --------------- |
/// | no message under the center-band ray       | unchanged       |
/// | at the tail                                | cleared         |
/// | band message past the read mark (unread)   | cleared         |
/// | band message at or before the read mark    | saved           |
/// | no read mark                               | saved           |
///
/// A band with no message under it is what a detached viewport reports
/// while the screen is torn down; it is not the tail and must not wipe the
/// position the reader left. A cleared record makes the next open go to
/// the unread boundary, or to the tail when nothing is unread.
///
/// At open a saved band wins over the unread boundary, unless it lies past
/// the last read message ([restores]).
abstract final class ChatReadingPositionPolicy {
  /// What the record becomes for the viewport's [centerBand], whether it is
  /// [atTail], and the highest message counted as read, [readMark] (`null`
  /// counts nothing as unread).
  static ChatReadingPositionUpdate onViewport({
    required ChatCenterBand? centerBand,
    required bool atTail,
    required int? readMark,
  }) => switch ((centerBand, atTail, readMark)) {
    (null, _, _) => const ChatReadingPositionUpdate.none(),
    (_, true, _) => const ChatReadingPositionUpdate.clear(),
    (final band?, false, final mark?) when band.messageId > mark =>
      const ChatReadingPositionUpdate.clear(),
    (final band?, false, _) => ChatReadingPositionUpdate.save(band),
  };

  /// Whether an open restores [centerBand], given the stored [lastRead]
  /// (`null` when the chat keeps none).
  static bool restores(ChatCenterBand centerBand, {required int? lastRead}) =>
      switch (lastRead) {
        final mark? => centerBand.messageId <= mark,
        null => true,
      };
}

/// Where the reading positions of chats are kept, one [ChatCenterBand] per
/// chat key.
///
/// A chat key names one conversation and stays the same across launches;
/// chats that do not share history do not share a key.
abstract interface class ChatReadingPositionStore {
  /// Saves [centerBand] for [chatKey], or removes the saved one when it is
  /// null; completes once it is stored.
  Future<void> write(String chatKey, ChatCenterBand? centerBand);
}

/// Keeps one open chat's reading position in a [ChatReadingPositionStore] as
/// the reader moves, per [ChatReadingPositionPolicy].
///
/// Each change of [centerBand], [isAtTail] or [readMark] takes a decision;
/// the latest one is written once the viewport has rested for [idle], at
/// [flush] (the app hides), or at [dispose] (the reader leaves). A record
/// that already holds the band is not written again.
///
/// The decision is taken while the viewport is attached: by the time a
/// leaving screen is disposed its viewport has detached and reports no
/// band, which the policy ignores, so the leave writes where the reader
/// was. Writing on every scroll frame would send each frame to the platform
/// store; the idle wait coalesces a scroll into one write, and the hide
/// flush covers a process the system kills in the background.
final class ChatReadingPositionKeeper {
  /// Keeps the position of [chatKey] in [store], which holds [saved] now.
  ChatReadingPositionKeeper({
    required ChatReadingPositionStore store,
    required String chatKey,
    required ChatCenterBand? saved,
    required ValueListenable<ChatCenterBand?> centerBand,
    required ValueListenable<bool> isAtTail,
    required ValueListenable<int?> readMark,
  }) : _store = store,
       _chatKey = chatKey,
       _stored = saved,
       _centerBand = centerBand,
       _isAtTail = isAtTail,
       _readMark = readMark {
    _centerBand.addListener(_onChanged);
    _isAtTail.addListener(_onChanged);
    _readMark.addListener(_onChanged);
  }

  /// How long the viewport rests before its position is written.
  static const Duration idle = Duration(milliseconds: 300);

  final ChatReadingPositionStore _store;
  final String _chatKey;
  final ValueListenable<ChatCenterBand?> _centerBand;
  final ValueListenable<bool> _isAtTail;
  final ValueListenable<int?> _readMark;

  /// What the store holds for the chat, as far as this keeper knows.
  ChatCenterBand? _stored;

  /// The record to write — a band, or `null` to clear — when it differs
  /// from [_stored]; `null` when nothing is pending.
  ({ChatCenterBand? band})? _pending;
  Timer? _timer;
  bool _disposed = false;

  void _onChanged() {
    final ({ChatCenterBand? band}) next;
    switch (ChatReadingPositionPolicy.onViewport(
      centerBand: _centerBand.value,
      atTail: _isAtTail.value,
      readMark: _readMark.value,
    )) {
      case ChatReadingPositionUpdate$None():
        return;
      case ChatReadingPositionUpdate$Clear():
        next = (band: null);
      case ChatReadingPositionUpdate$Save(:final centerBand):
        next = (band: centerBand);
    }
    _timer?.cancel();
    if (next.band == _stored) {
      _pending = null;
      return;
    }
    _pending = next;
    _timer = Timer(idle, flush);
  }

  /// Writes the pending position now.
  void flush() {
    if (_disposed) return;
    _timer?.cancel();
    _timer = null;
    if (_pending case final pending?) {
      _pending = null;
      _stored = pending.band;
      unawaited(_write(pending.band));
    }
  }

  Future<void> _write(ChatCenterBand? band) async {
    try {
      await _store.write(_chatKey, band);
    } on Object catch (error, stackTrace) {
      dev.log(
        'Saving the reading position failed',
        name: 'chat_open',
        error: error,
        stackTrace: stackTrace,
      );
    }
  }

  /// Writes the pending position and stops following the viewport.
  void dispose() {
    if (_disposed) return;
    flush();
    _disposed = true;
    _centerBand.removeListener(_onChanged);
    _isAtTail.removeListener(_onChanged);
    _readMark.removeListener(_onChanged);
  }
}
