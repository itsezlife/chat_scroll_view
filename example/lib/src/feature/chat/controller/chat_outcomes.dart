import 'dart:async';

import 'package:chat_scroll_view/chat_scroll_view.dart'
    show ChatSelectionController, ChatSelectionPolicy;
import 'package:chat_scroll_view_example/src/common/util/chat_copy_feedback.dart';
import 'package:chat_scroll_view_example/src/feature/chat/controller/chat_surfaces.dart';
import 'package:chat_scroll_view_example/src/feature/chat/controller/session/chat_session_feedback.dart';
import 'package:chat_scroll_view_example/src/feature/chat/model/chat_action_outcome.dart';
import 'package:chat_scroll_view_example/src/feature/composer/controller/composer_session.dart';
import 'package:chat_scroll_view_example/src/feature/packs/controller/library_actions.dart';
import 'package:content_model/content_model.dart' show PackId;

/// What a command of a chat came to, shown and carried out.
///
/// It is there before the chat's messages: the composer's commands and the
/// panel's have their outcomes then too.
final class ChatOutcomes {
  /// Outcomes told by [feedback], opened on [surfaces], and written into
  /// [input]; a removal of packs the user agreed to runs in [library].
  ChatOutcomes({
    required ChatSession$Feedback feedback,
    required ChatSurfaces surfaces,
    required ComposerSession Function() input,
    required LibraryActions library,
  }) : _feedback = feedback,
       _surfaces = surfaces,
       _inputOf = input,
       _library = library;

  final ChatSession$Feedback _feedback;
  final ChatSurfaces _surfaces;
  final ComposerSession Function() _inputOf;
  final LibraryActions _library;

  ComposerSession get _input => _inputOf();

  /// The chat's selection, whose policy's platform family says whether a copy
  /// is confirmed; the platform's while there is none.
  ChatSelectionController? selection;

  /// Carries [outcome] out: says what was done, opens what it opens, asks
  /// what it asks. Completes when what it opened has closed.
  Future<void> carryOut(ChatActionOutcome outcome) async {
    switch (outcome) {
      // A denial is told by the capability feedback the command reported it
      // to.
      case ChatActionOutcome$Quiet() || ChatActionOutcome$Denied():
        break;
      case ChatActionOutcome$Done(:final notice):
        _tell(notice);
      case ChatActionOutcome$NotBuilt(:final feature):
        _feedback.showNotBuilt(feature);
      case ChatActionOutcome$Edits(
        :final messageId,
        :final content,
        :final caption,
        :final item,
      ):
        if (_feedback.isClosed) return;
        _input.beginEdit(messageId, content, caption: caption, item: item);
      case ChatActionOutcome$OpensLink(:final url):
        _feedback.showLink(url);
      case ChatActionOutcome$OpensPack():
        if (_feedback.isClosed) return;
        await _openPack(outcome);
      case ChatActionOutcome$OpensEmojiPacks(:final packs):
        if (_feedback.isClosed) return;
        await _openEmojiPacks(packs);
      case ChatActionOutcome$AsksPackRemoval(:final requests):
        if (_feedback.isClosed) return;
        if (await _surfaces.confirmPackRemoval(requests)) {
          await carryOut(_library.applyPackEdits(requests));
        }
    }
  }

  void _tell(ChatActionNotice notice) {
    switch (notice) {
      case ChatActionNotice$Copied(:final kind, :final text):
        showCopied(kind, text);
      case ChatActionNotice$FileNameCopied():
        _feedback.showNotice(_feedback.l10n.noticeFileNameCopied);
      case ChatActionNotice$LibraryEdited(:final applied):
        _feedback.showLibraryEdit(applied);
      case ChatActionNotice$ToneSaving(:final saving):
        _feedback.showToneSaving(saving);
      case ChatActionNotice$PacksEdited(:final edits):
        _feedback.showPackEdits(edits);
    }
  }

  /// Confirms that [text] was copied, where the platform does.
  void showCopied(ChatCopyKind kind, String text) => _feedback.showCopied(
    kind,
    text,
    policy: selection?.selectionPolicy ?? ChatSelectionPolicy.forPlatform(),
  );

  // Shows the sheet [opened] names; completes once it closed. Its stickers
  // are sent, and its emoji inserted, through the input set as a pick from
  // the panel is.
  Future<void> _openPack(ChatActionOutcome$OpensPack opened) => _overChat(
    _surfaces.openPack(
      opened.pack,
      bulletins: _feedback.bulletins,
      kind: opened.kind,
      onPick: opened.canPick
          ? (item) => _input.pickContent(item.key, kind: item.semanticKind)
          : null,
      onCopy: (item) => _input.copyContent(item.key),
      previewEmoji: opened.previewEmoji,
    ),
  );

  // Shows one emoji sheet of all [packs], the menu's "contains emoji from N
  // packs": its emoji insert into the composer as a pick from the panel
  // does.
  Future<void> _openEmojiPacks(List<PackId> packs) => _overChat(
    _surfaces.openEmojiPacks(
      packs,
      bulletins: _feedback.bulletins,
      onPick: (item) => _input.pickContent(item.key, kind: item.semanticKind),
      onCopy: (item) => _input.copyContent(item.key),
    ),
  );

  // Holds the chat's stickers while a pack sheet is over it: what is under
  // the sheets pauses while their own stickers play. The app's
  // route observer leaves the clock running for a pack sheet (it holds it
  // only while the sheet moves), so the chat is held on its own.
  Future<void> _overChat(Future<void> sheet) async {
    final claim = _input.holdChatPlayback();
    try {
      await sheet;
    } finally {
      claim.release();
    }
  }
}
