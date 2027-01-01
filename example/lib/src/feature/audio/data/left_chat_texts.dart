import 'dart:async';

import 'package:chat_scroll_view_example/src/common/model/chat_body_markdown.dart';
import 'package:chat_scroll_view_example/src/common/model/chat_id.dart';
import 'package:chat_scroll_view_example/src/feature/composer/data/draft_store.dart';
import 'package:chat_scroll_view_example/src/feature/composer/model/spoken_insertion.dart';
import 'package:content_model/content_model.dart' show RichText;
import 'package:l/l.dart';
import 'package:mpx_core/mpx_core.dart' show RecordTextSink;

/// Spoken words whose chat was closed before the last of them came: kept, they
/// go to the end of the chat's draft; sent, they are a message of their own.
final class LeftChatTexts implements RecordTextSink {
  /// Keeps them in [drafts], null where the chats keep none, and sends them
  /// with [send], which says whether the message was taken. [isOpen] tells a
  /// chat that was opened again meanwhile, whose words [onReopened] gets.
  LeftChatTexts({
    required DraftStore? drafts,
    required bool Function(ChatId chat, String body) send,
    required bool Function(ChatId chat) isOpen,
    required void Function(ChatId chat, String text) onReopened,
  }) : _drafts = drafts,
       _send = send,
       _isOpen = isOpen,
       _onReopened = onReopened;

  final DraftStore? _drafts;
  final bool Function(ChatId chat, String body) _send;
  final bool Function(ChatId chat) _isOpen;
  final void Function(ChatId chat, String text) _onReopened;

  /// One after the other: each goes on from what the one before it left.
  Future<void> _writes = Future<void>.value();

  @override
  void keep(Object ownerKey, String text) {
    if (_drafts case final drafts?) {
      _writes = _writes.then((_) => _keep(drafts, ownerKey as ChatId, text));
    }
  }

  Future<void> _keep(DraftStore drafts, ChatId chat, String text) async {
    try {
      final draft = await drafts.read(chat);
      if (_isOpen(chat)) return _onReopened(chat, text);
      final before = switch (draft) {
        final draft? => ChatBodyMarkdown.decodeDraft(draft.markdown),
        null => RichText.empty,
      };
      final after = SpokenInsertion.at(before.plain, before.length, text);
      final markdown = ChatBodyMarkdown.encodeDraft(
        before.replaceRange(before.length, before.length, after),
      );
      await drafts.write(
        chat,
        ComposerDraft(
          markdown: markdown,
          editing: draft?.editing,
          editingItem: draft?.editingItem,
          beneath: draft?.beneath,
          linkPreview: draft?.linkPreview ?? ChatLinkPreviewDraft.empty,
        ),
      );
    } on Object catch (error, stackTrace) {
      // Not the words: they are the user's.
      l.w('Spoken words are not kept: ${error.runtimeType}', stackTrace);
    }
  }

  @override
  Future<bool> send(Object ownerKey, String text) async => _send(
    ownerKey as ChatId,
    ChatBodyMarkdown.send(RichText.plain(text.trim())),
  );
}
