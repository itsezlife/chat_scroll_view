import 'package:chat_scroll_view_example/src/common/model/chat_id.dart';
import 'package:chat_scroll_view_example/src/feature/composer/data/draft_store.dart';

/// A [DraftStore] in memory, with every write it took.
final class DraftStore$Fake implements DraftStore {
  /// The drafts now, by chat.
  final Map<ChatId, ComposerDraft> drafts = {};

  /// What was written, in order; null for a removal.
  final List<ComposerDraft?> writes = [];

  @override
  Future<ComposerDraft?> read(ChatId chatId) async => drafts[chatId];

  @override
  Future<void> write(ChatId chatId, ComposerDraft? draft) async {
    writes.add(draft);
    switch (draft) {
      case final draft?:
        drafts[chatId] = draft;
      case null:
        drafts.remove(chatId);
    }
  }
}
