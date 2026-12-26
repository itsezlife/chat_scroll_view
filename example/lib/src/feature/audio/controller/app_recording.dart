import 'dart:async';

import 'package:chat_scroll_view_example/src/feature/audio/data/record_hints.dart';
import 'package:chat_scroll_view_example/src/feature/audio/data/sent_recordings.dart';
import 'package:chat_ui/chat_ui.dart' show ChatRecordDesk;
import 'package:flutter/foundation.dart';
import 'package:mpx_core/mpx_core.dart';

/// What an open chat answers the app's recorder.
abstract interface class RecordingChat {
  /// Whether a recording of [kind] may be opened only once here.
  bool offersOnce(RecordKind kind);

  /// Sends [take]; false when the chat did not take it.
  Future<bool> send(RecordedTake take);
}

/// The app's one recorder. Chats record through it, one at a time, and a take
/// that waits is kept under its chat.
final class AppRecording {
  /// The recorder of [platform], which records [kinds]. [make] makes it with
  /// the first chat that opens; [hintsShown] counts the hints of its button.
  AppRecording({
    required this.platform,
    required Set<RecordKind> kinds,
    required RecordSession Function(ChatRecordDesk desk) make,
    required this.sizeOf,
    required this.sent,
    required this.hints,
  }) : kinds = Set.unmodifiable(kinds),
       _make = make;

  /// Whose rules the recorder follows.
  final SoundPlatform platform;

  /// What can be recorded; nothing on a device without a recorder.
  final Set<RecordKind> kinds;

  final RecordSession Function(ChatRecordDesk desk) _make;

  /// How many bytes the recording at a path has; 0 for none.
  final Future<int> Function(String path) sizeOf;

  /// What was recorded here and sent.
  final SentRecordings sent;

  /// How often each hint was shown.
  final RecordHints hints;

  final Map<Object, RecordingChat> _$chats = {};

  /// What the recorder asks, answered by the chat it records for.
  late final ChatRecordDesk desk = ChatRecordDesk(
    onTake: (owner, take) async => await _$chats[owner]?.send(take) ?? false,
    host: RecordRules(
      offersViewOnce: (owner, kind) =>
          _$chats[owner]?.offersOnce(kind) ?? false,
    ),
  );

  RecordSession? _$session;
  bool _$disposed = false;

  /// The recorder.
  RecordSession get session {
    assert(!_$disposed, 'The recorder is disposed.');
    return _$session ??= _make(desk);
  }

  /// [chat] is open and answers for [owner]; the callback returned ends it.
  VoidCallback open(Object owner, RecordingChat chat) {
    _$chats[owner] = chat;
    return () {
      if (identical(_$chats[owner], chat)) _$chats.remove(owner);
    };
  }

  /// Ends the recorder; what it recorded is kept as its rules say. Idempotent.
  Future<void> dispose() async {
    if (_$disposed) return;
    _$disposed = true;
    _$chats.clear();
    sent.dispose();
    await _$session?.dispose();
  }
}
