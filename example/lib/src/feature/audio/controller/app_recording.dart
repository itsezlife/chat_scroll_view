import 'dart:async';

import 'package:chat_capabilities/chat_capabilities.dart'
    show ChatCapabilitiesSource;
import 'package:chat_scroll_view_example/src/feature/audio/controller/recording_speech.dart';
import 'package:chat_scroll_view_example/src/feature/audio/data/hint_counts.dart';
import 'package:chat_scroll_view_example/src/feature/audio/data/page_recordings.dart';
import 'package:chat_scroll_view_example/src/feature/capabilities/controller/closed_chat_rights.dart';
import 'package:chat_ui/chat_ui.dart' show ChatRecordDesk;
import 'package:flutter/foundation.dart';
import 'package:mpx_core/mpx_core.dart';

/// What an open chat answers the app's recorder.
abstract interface class RecordingChat {
  /// Whether a recording of [kind] may be opened only once here.
  bool offersOnce(RecordKind kind);

  /// Sends [take]; false when the chat did not take it.
  Future<bool> send(RecordedTake take);

  /// What may be sent here, which decides what becomes of speech.
  ChatCapabilitiesSource get capabilities;

  /// What may be sent here after the chat was closed. Asked for as it closes.
  ClosedChatRights closedRights();

  /// Puts [text], which was spoken, into the field.
  void keepText(String text);

  /// Sends [text], which was spoken, as a message; false when the chat did not
  /// take it.
  Future<bool> sendText(String text);
}

/// The app's one recorder. Chats record through it, one at a time, and a take
/// that waits is kept under its chat.
final class AppRecording {
  /// The recorder of [platform], which records [kinds]. [make] makes it with
  /// the first chat that opens, and [onMade] is given it; [hints] counts the
  /// hints of its button. With [speech] what is said is written down.
  AppRecording({
    required this.platform,
    required Set<RecordKind> kinds,
    required RecordSession Function(ChatRecordDesk desk, RecordSpeech? speech)
    make,
    required this.sizeOf,
    required this.pages,
    required this.hints,
    RecordingSpeech? speech,
    ValueChanged<RecordSession>? onMade,
  }) : kinds = Set.unmodifiable(kinds),
       _make = make,
       _speech = speech,
       _onMade = onMade;

  /// Whose rules the recorder follows.
  final SoundPlatform platform;

  /// What can be recorded; nothing on a device without a recorder.
  final Set<RecordKind> kinds;

  final RecordSession Function(ChatRecordDesk desk, RecordSpeech? speech) _make;
  final RecordingSpeech? _speech;
  final ValueChanged<RecordSession>? _onMade;

  /// How many bytes the recording at a path has; 0 for none.
  final Future<int> Function(String path) sizeOf;

  /// Those a web page holds.
  final PageRecordings pages;

  /// How often each hint was shown.
  final HintCounts hints;

  final Map<Object, RecordingChat> _$chats = {};
  final Map<Object, ClosedChatRights> _$closed = {};

  /// Tells when an open chat may answer something else about speech.
  final _Rights _rights = _Rights();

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
    if (_$session case final session?) return session;
    final session = _$session = _make(
      desk,
      _speech?.bind(chatOf: chatOf, rights: _rights),
    );
    _onMade?.call(session);
    return session;
  }

  /// [chat] is open and answers for [owner]; the callback returned ends it.
  VoidCallback open(Object owner, RecordingChat chat) {
    _$chats[owner] = chat;
    _$closed.remove(owner);
    chat.capabilities.addListener(_rights.tell);
    return () {
      chat.capabilities.removeListener(_rights.tell);
      if (!identical(_$chats[owner], chat)) return;
      _$chats.remove(owner);
      _$closed[owner] = chat.closedRights();
    };
  }

  /// The chat that answers for [owner]; null while it is closed.
  RecordingChat? chatOf(Object owner) => _$chats[owner];

  /// What may be sent in the chat of [owner] now that it is closed; null while
  /// it is open, and for one that was not opened in this run.
  ClosedChatRights? closedRightsOf(Object owner) => _$closed[owner];

  /// Takes [text], spoken words the chat of [owner] had not put into its field
  /// when it closed.
  void keepClosed(Object owner, String text) => _speech?.left.keep(owner, text);

  /// Ends the recorder; what it recorded is kept as its rules say. Idempotent.
  Future<void> dispose() async {
    if (_$disposed) return;
    _$disposed = true;
    _$chats.clear();
    _$closed.clear();
    await _$session?.dispose();
    _rights.dispose();
  }
}

final class _Rights extends ChangeNotifier {
  void tell() => notifyListeners();
}
