import 'package:chat_scroll_view_example/src/feature/app/model/app_platform_policy.dart';
import 'package:chat_scroll_view_example/src/feature/chat/model/chat_action_outcome.dart';
import 'package:chat_scroll_view_example/src/feature/packs/controller/pack_edits.dart';
import 'package:chat_scroll_view_example/src/feature/packs/data/deferred_library_view.dart';
import 'package:content_model/content_model.dart'
    show
        ContentKey,
        ContentLibrary,
        LibraryEdit,
        LibraryPackEdit,
        PackId,
        PackKind,
        PackLookup$Found,
        PackSource;
import 'package:panel_pages/panel_pages.dart' show PackEditRequest;

/// The user's commands on their packs and lists, from the panel, a menu or a
/// message, each answering a [ChatActionOutcome] its caller carries out on
/// its own surface.
///
/// | Commands | Come to |
/// | --- | --- |
/// | open a pack, or several of emoji | the sheet opens |
/// | edit a pack | done with Undo; a removal under a pointer is asked first |
/// | edit a list (a favourite, a GIF, a recent) | done, shown at once |
///
/// The library is the account's; a chat's surface has commands of its own on
/// it, disposed with the surface: after that they are quiet and do nothing.
interface class LibraryActions {
  /// Commands on [library] and the packs [packs] describes.
  ///
  /// [shown] is the panel's view of [library], which an edit the user asked
  /// for goes through; [canPickStickers] says whether stickers may be sent
  /// from where a sheet opens, asked as it opens.
  LibraryActions({
    required PackSource packs,
    required ContentLibrary library,
    required DeferredLibraryView shown,
    required bool Function() canPickStickers,
  }) : _packs = packs,
       _library = library,
       _shown = shown,
       _canPickStickers = canPickStickers;

  final PackSource _packs;
  final ContentLibrary _library;
  final DeferredLibraryView _shown;
  final bool Function() _canPickStickers;

  bool _closed = false;

  static const ChatActionOutcome _quiet = ChatActionOutcome.quiet();

  /// Opens the sheet of the pack [id]: "View pack" of a menu or a preview, a
  /// pack's title in the panel, a custom emoji tapped in a message
  /// ([previewEmoji]). Null, content of no pack, opens nothing.
  ///
  /// A sticker sheet or an emoji sheet by what the pack holds; stickers may
  /// be picked only where the chat allows them.
  Future<ChatActionOutcome> openPack(
    PackId? id, {
    ContentKey? previewEmoji,
  }) async {
    if (id == null || _closed) return _quiet;
    final lookup = await _packs.lookup(id);
    if (_closed) return _quiet;
    final kind = switch (lookup) {
      PackLookup$Found(:final pack) => pack.kind,
      // The sheet says the pack is not there.
      _ => PackKind.stickers,
    };
    return ChatActionOutcome.opensPack(
      id,
      kind: kind,
      canPick: kind == PackKind.emoji || _canPickStickers(),
      previewEmoji: previewEmoji,
    );
  }

  /// Opens one emoji sheet of all [packs], the packs of a message's custom
  /// emoji.
  ChatActionOutcome openEmojiPacks(List<PackId> packs) =>
      _closed || packs.isEmpty
      ? _quiet
      : ChatActionOutcome.opensEmojiPacks(packs);

  /// Edits a pack, asked by the panel. Under a pointer a removal asks first;
  /// a pack nothing describes is edited in silence.
  ChatActionOutcome editPack(LibraryPackEdit edit) {
    if (_closed) return _quiet;
    if (_packs.peek(edit.id) case PackLookup$Found(:final pack)) {
      final requests = [(edit: edit, pack: pack)];
      return AppPlatformPolicy.current().confirmsPackRemovals &&
              PackEdits.takesAway(requests)
          ? ChatActionOutcome.asksPackRemoval(requests)
          : applyPackEdits(requests);
    }
    PackEdits.applyAlone(_library, edit);
    return _quiet;
  }

  /// Makes [requests], agreed to where they were asked. Where the platform
  /// says library edits, a removal waits for its Undo; elsewhere it is done.
  ChatActionOutcome applyPackEdits(List<PackEditRequest> requests) {
    if (_closed || requests.isEmpty) return _quiet;
    final says = AppPlatformPolicy.current().saysLibraryEdits;
    final edits = PackEdits.apply(_library, requests, undoable: says);
    return says
        ? ChatActionOutcome.done(ChatActionNotice.packsEdited(edits))
        : _quiet;
  }

  /// Makes [edit] of the user's lists (a favourite, a saved GIF, a recent
  /// forgotten), which the panel shows at once.
  ChatActionOutcome edit(LibraryEdit edit) => _closed
      ? _quiet
      : ChatActionOutcome.done(
          ChatActionNotice.libraryEdited(_shown.apply(edit)),
        );

  /// The surface closed: no command does anything from now on. Idempotent.
  void dispose() => _closed = true;
}
