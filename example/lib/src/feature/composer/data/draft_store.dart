import 'dart:convert';

import 'package:chat_composer/chat_composer.dart'
    show LinkPreviewDismissalState;
import 'package:chat_scroll_view_example/src/common/model/chat_id.dart';
import 'package:chat_scroll_view_example/src/common/storage/chat_records.dart';
import 'package:content_model/content_model.dart';
import 'package:meta/meta.dart';

/// The operation of the `linkPreview` diagnostics event [ChatDraftStore]
/// emits.
enum ChatDraftOp implements DiagnosticOp {
  /// A stored record could not be read (warning): `errorType`, the kind of
  /// problem (`noBody`). The record is ignored.
  draftDecodeFailed,
}

/// The unsent state of one chat's composer: the markdown the wire would
/// carry, the message being edited when the composer was in edit mode, and
/// the link preview fields.
@immutable
final class ComposerDraft {
  /// A draft of [markdown], for editing message [editing] when it is not
  /// null, with the link preview fields of [linkPreview].
  const ComposerDraft({
    required this.markdown,
    this.editing,
    this.linkPreview = ChatLinkPreviewDraft.empty,
  });

  /// The composer's text as markdown, with the blanks the user left in it.
  final String markdown;

  /// The id of the message the draft edits, or null for a new message.
  final int? editing;

  /// The link preview's options, the message's `invertMedia` and the
  /// dismissal state.
  final ChatLinkPreviewDraft linkPreview;

  @override
  bool operator ==(Object other) =>
      other is ComposerDraft &&
      other.markdown == markdown &&
      other.editing == editing &&
      other.linkPreview == linkPreview;

  @override
  int get hashCode => Object.hash(markdown, editing, linkPreview);

  @override
  String toString() =>
      'ComposerDraft(editing: $editing, ${markdown.length} chars)';
}

/// The link preview fields of a draft: the options, the message's
/// [invertMedia] and the dismissal state, which is never sent.
@immutable
final class ChatLinkPreviewDraft {
  /// The fields of a draft.
  const ChatLinkPreviewDraft({
    this.options,
    this.invertMedia = false,
    this.dismissal,
  });

  /// Nothing to keep.
  static const ChatLinkPreviewDraft empty = ChatLinkPreviewDraft();

  /// The options of the preview the draft showed, if any.
  final LinkPreviewOptions? options;

  /// Whether the message puts its media above its text.
  final bool invertMedia;

  /// What the dismissal had turned off; null when nothing.
  final LinkPreviewDismissalState? dismissal;

  /// Whether there is nothing to keep.
  bool get isEmpty => options == null && !invertMedia && dismissal == null;

  @override
  bool operator ==(Object other) =>
      other is ChatLinkPreviewDraft &&
      other.options == options &&
      other.invertMedia == invertMedia &&
      other.dismissal == dismissal;

  @override
  int get hashCode => Object.hash(options, invertMedia, dismissal);
}

/// Hears a chat's draft as it is written: null when it was removed.
typedef ChatDraftListener = void Function(ChatId chatId, ComposerDraft? draft);

/// Drafts of the chats, one [ComposerDraft] per chat id, kept on the device
/// across launches ([ChatRecords]).
///
/// One record per chat, so a crash cannot leave the text of one edit beside
/// the id of another; [ComposerDraftCodec] describes it. A record of version 1
/// (the edited message's id on the first line, the markdown after it) reads
/// as a draft of that text alone; there is no migration.
final class ChatDraftStore {
  /// A store over [storage].
  ChatDraftStore(KeyValueStore storage)
    : _records = ChatRecords(storage, namespace: namespace);

  /// The key-value namespace of every record.
  static const String namespace = 'chat_draft';

  /// The schema version of a record written now; a record of a version
  /// other than this and [legacyVersion] is ignored.
  static const int version = 2;

  /// The version of the records written before the link preview fields.
  static const int legacyVersion = 1;

  final ChatRecords _records;

  final List<ChatDraftListener> _$listeners = [];

  /// Calls [listener] at each [write], at once: the host's way to tell its
  /// chat list (a draft update of the account).
  void addWriteListener(ChatDraftListener listener) =>
      _$listeners.add(listener);

  /// Stops [listener] hearing the writes.
  void removeWriteListener(ChatDraftListener listener) =>
      _$listeners.remove(listener);

  /// The draft saved for [chatId], or null when none is saved or the record
  /// cannot be read.
  ///
  /// Throws an [ArgumentError] for a [chatId] outside the key-value name
  /// alphabet.
  Future<ComposerDraft?> read(ChatId chatId) async {
    final stored = await _records.read(chatId);
    try {
      return switch (stored) {
        StoredValue(version: legacyVersion, :final value) =>
          const _LegacyDecoder().convert(value),
        StoredValue(version: version, :final value) =>
          const ComposerDraftCodec().decode(value),
        _ => null,
      };
    } on FormatException {
      ChatDiagnostics.current.emit(
        ChatEventLevel.warning,
        ChatEventCategory.linkPreview,
        ChatDraftOp.draftDecodeFailed,
        correlation: ChatCorrelation(chatId: chatId),
        fields: () => {'errorType': 'noBody'},
      );
      return null;
    }
  }

  /// Saves [draft] for [chatId], or removes the saved one when [draft] is
  /// null.
  ///
  /// [read] sees the write as soon as this is called, and the write
  /// listeners hear it; the returned future completes when it reaches the
  /// platform store.
  Future<void> write(ChatId chatId, ComposerDraft? draft) {
    final written = _records.write(chatId, switch (draft) {
      final draft? => StoredValue(
        const ComposerDraftCodec().encode(draft),
        version: version,
      ),
      null => null,
    });
    for (final listener in [..._$listeners]) {
      listener(chatId, draft);
    }
    return written;
  }
}

/// A [ComposerDraft] ↔ the text a [ChatDraftStore] keeps.
///
/// ## Format
///
/// A JSON object:
///
/// ```text
/// { body: markdown, editing?: id, linkPreview?: { url, media, removed },
///   invertMedia?: true, dismissal?: { policy, dismissed?, urls? } }
/// ```
///
/// The body is the markdown the wire carries, not `RichText.toJson`, so a
/// draft and a sent body decode through one codec. `linkPreview` and
/// `invertMedia` are `LinkPreviewWire`'s fields, without a page (a restored
/// draft looks its link up again); `dismissal` is the composer-only
/// `LinkPreviewDismissalState`, never sent.
///
/// Decoding takes a text that is no object (a plain or JSON string, a
/// number) as a draft of that text alone, and throws a [FormatException]
/// for an object without a body.
final class ComposerDraftCodec extends Codec<ComposerDraft, String> {
  /// The codec.
  const ComposerDraftCodec();

  @override
  Converter<ComposerDraft, String> get encoder => const _Encoder();

  @override
  Converter<String, ComposerDraft> get decoder => const _Decoder();
}

abstract final class _Key {
  static const String body = 'body';
  static const String editing = 'editing';
  static const String dismissal = 'dismissal';
}

final class _Encoder extends Converter<ComposerDraft, String> {
  const _Encoder();

  @override
  String convert(ComposerDraft input) {
    final ComposerDraft(:markdown, :editing, :linkPreview) = input;
    final record = <String, Object?>{
      _Key.body: markdown,
      _Key.editing: ?editing,
    };
    LinkPreviewWire.write(
      record,
      linkPreview: switch (linkPreview.options) {
        final options? => MessageLinkPreview(options: options),
        null => null,
      },
      invertMedia: linkPreview.invertMedia,
    );
    if (linkPreview.dismissal case final dismissal?) {
      record[_Key.dismissal] = dismissal.toJson();
    }
    return jsonEncode(record);
  }
}

final class _Decoder extends Converter<String, ComposerDraft> {
  const _Decoder();

  @override
  ComposerDraft convert(String input) {
    final Object? json;
    try {
      json = jsonDecode(input);
    } on FormatException {
      // A plain string is a draft of that text.
      return ComposerDraft(markdown: input);
    }
    return switch (json) {
      final Map<String, Object?> record => _draftOf(record),
      final String body => ComposerDraft(markdown: body),
      // JSON that is no record (a number, a list) is still text.
      _ => ComposerDraft(markdown: input),
    };
  }

  static ComposerDraft _draftOf(Map<String, Object?> record) => ComposerDraft(
    markdown: switch (record[_Key.body]) {
      final String body => body,
      // The record holds what the user typed: never quoted in the error.
      _ => throw const FormatException('draft: no "${_Key.body}" text'),
    },
    editing: switch (record[_Key.editing]) {
      final int id => id,
      _ => null,
    },
    linkPreview: ChatLinkPreviewDraft(
      options: LinkPreviewWire.readLinkPreview(record)?.options,
      invertMedia: LinkPreviewWire.readInvertMedia(record),
      dismissal: LinkPreviewDismissalState.fromJson(record[_Key.dismissal]),
    ),
  );
}

// A record of [ChatDraftStore.legacyVersion]; null for one that is not.
final class _LegacyDecoder extends Converter<String, ComposerDraft?> {
  const _LegacyDecoder();

  @override
  ComposerDraft? convert(String input) {
    final split = input.indexOf('\n');
    if (split < 0) return null;
    final header = input.substring(0, split);
    final editing = header.isEmpty ? null : int.tryParse(header);
    if (header.isNotEmpty && editing == null) return null;
    return ComposerDraft(
      markdown: input.substring(split + 1),
      editing: editing,
    );
  }
}
