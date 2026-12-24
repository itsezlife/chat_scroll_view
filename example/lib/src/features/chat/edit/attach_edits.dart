import 'dart:async';
import 'dart:convert';

import 'package:attach_model/attach_model.dart' hide EditFiles;
import 'package:attach_sheet/attach_sheet.dart';
import 'package:content_model/content_model.dart';
import 'package:mpx_editor/mpx_editor.dart';

/// What the app keeps of the edits of picked photos: their files, each
/// chat's attach draft, and the tools the user last had in hand.
///
/// One per app, over one folder that outlives the process. Where there is
/// none (the web, whose sends are not prepared either) photos are not edited
/// and picks are not kept: [isAvailable] is false.
final class AttachEdits {
  /// The edits in [directory], their records in [storage]. [sent] answers
  /// the files that were sent and are still read ([AttachEditFiles.sent]);
  /// it is asked only before a delete.
  AttachEdits({
    required KeyValueStore storage,
    required EditFiles directory,
    required Future<Set<EditFile>> Function() sent,
    this.isAvailable = true,
  }) : _storage = storage,
       files = AttachEditFiles(directory, sent: sent);

  /// The key-value namespace of the records made here.
  static const String namespace = 'attach_edits';

  static const String _chatsKey = 'chats';
  static const int _version = 1;

  final KeyValueStore _storage;

  /// Whether photos can be edited here.
  final bool isAvailable;

  /// The files of the edits.
  final AttachEditFiles files;

  /// The attach drafts of the chats.
  late final AttachDraftStore drafts = AttachDraftStore(
    _storage,
    files: files.drafts,
  );

  /// The editor's remembered tools.
  late final EditorMemory memory = _StoredMemory(_storage);

  Future<void> _$tail = Future.value();

  /// The draft of [chatKey] for one open of the picker.
  ///
  /// The chat is noted first: a store lists no keys, and [sweep] has to ask
  /// every chat that may keep a draft. Fails when it cannot be, and then
  /// nothing may be kept for the chat.
  Future<AttachDraftSession> openDraft(String chatKey) async {
    await _note(chatKey);
    return AttachDraftSession(store: drafts, files: files, chatKey: chatKey);
  }

  /// Deletes the files nothing names any more: no draft, nothing sent and no
  /// open editor. Once per start.
  Future<void> sweep() => files.sweep(
    () async => {
      for (final chatKey in await _chats()) ...await drafts.filesOf(chatKey),
    },
  );

  /// The paths of the files the drafts' items were picked as. Fails when a
  /// draft cannot be read.
  Future<Set<String>> draftedPaths() async => {
    for (final chatKey in await _chats()) ...?await drafts.pathsOf(chatKey),
  };

  Future<void> _note(String chatKey) {
    final noted = _$tail.then((_) async {
      final chats = await _chats();
      if (chats.contains(chatKey)) return;
      await _storage.write(
        namespace,
        _chatsKey,
        StoredValue(jsonEncode([...chats, chatKey]), version: _version),
      );
    });
    _$tail = noted.then<void>((_) {}, onError: (Object _, StackTrace _) {});
    return noted;
  }

  // Fails when the list cannot be read: a sweep that knew no chat would take
  // their drafts' files.
  Future<List<String>> _chats() async => switch (await _storage.read(
    namespace,
    _chatsKey,
  )) {
    null => const [],
    StoredValue(version: _version, :final value) => switch (jsonDecode(value)) {
      final List<Object?> keys => [
        for (final key in keys)
          if (key case final String key)
            key
          else
            throw const FormatException('"chats" holds a key of no text'),
      ],
      _ => throw const FormatException('"chats" is not a list'),
    },
    StoredValue(:final version) => throw FormatException(
      '"chats" is of version $version',
    ),
  };
}

final class _StoredMemory implements EditorMemory {
  const _StoredMemory(this._storage);

  static const String _namespace = 'media_editor';
  static const int _version = 1;

  final KeyValueStore _storage;

  @override
  Future<String?> read(String key) async =>
      switch (await _storage.read(_namespace, key)) {
        StoredValue(version: _version, :final value) => value,
        _ => null,
      };

  @override
  Future<void> write(String key, String value) =>
      _storage.write(_namespace, key, StoredValue(value, version: _version));
}
