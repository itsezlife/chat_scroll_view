import 'dart:async';
import 'dart:ui' show FlutterView;

import 'package:chat_composer/chat_composer.dart'
    show DraftOptionsBubbleBuilder;
import 'package:chat_scroll_view/chat_scroll_view.dart'
    show ChatSelectionController;
import 'package:chat_scroll_view_example/src/common/l10n/not_built.dart';
import 'package:chat_scroll_view_example/src/common/util/mapped_value_listenable.dart';
import 'package:chat_scroll_view_example/src/common/util/soft_keyboard_port.dart';
import 'package:chat_scroll_view_example/src/common/util/teardown_stack.dart';
import 'package:chat_scroll_view_example/src/feature/app/model/app_platform_policy.dart';
import 'package:chat_scroll_view_example/src/feature/chat/controller/chat_presence_feed.dart';
import 'package:chat_scroll_view_example/src/feature/chat/controller/chat_surfaces.dart';
import 'package:chat_scroll_view_example/src/feature/chat/controller/session/chat_session_feedback.dart';
import 'package:chat_scroll_view_example/src/feature/chat/controller/session/chat_session_media.dart';
import 'package:chat_scroll_view_example/src/feature/chat/controller/session/chat_session_messages.dart';
import 'package:chat_scroll_view_example/src/feature/chat/controller/session/chat_session_rights.dart';
import 'package:chat_scroll_view_example/src/feature/chat/model/opened_chat.dart';
import 'package:chat_scroll_view_example/src/feature/composer/controller/chat_attach.dart';
import 'package:chat_scroll_view_example/src/feature/composer/controller/composer_session.dart';
import 'package:chat_scroll_view_example/src/feature/composer/model/composer_actions.dart';
import 'package:chat_scroll_view_example/src/feature/composer/model/composer_chat.dart';
import 'package:chat_scroll_view_example/src/feature/composer/model/composer_link_previews.dart';
import 'package:chat_scroll_view_example/src/feature/composer/widget/media_panel_pages.dart';
import 'package:chat_scroll_view_example/src/feature/initialization/model/dependencies.dart';
import 'package:chat_scroll_view_example/src/feature/packs/widget/chat_pack_sheets.dart';
import 'package:content_model/content_model.dart'
    show
        ContentKey,
        LibraryPackEdit,
        PackId,
        PackKind,
        PackLookup$Found,
        PastedMedia;
import 'package:flutter/foundation.dart' show Listenable;
import 'package:flutter/widgets.dart' show EdgeInsets;
import 'package:panel_presentation/panel_presentation.dart'
    show PanelPresentationPolicy;

/// The open chat's composer: its text and panel, what is attached, what the
/// peer sees of the typing, and the packs whose content goes into it.
final class ChatSession$Composer {
  /// The composer of [chat], called [title], on [view]. It sends through
  /// [messages]; back clears [selection] before it closes the panel.
  /// [draftBubble] draws the draft as this chat draws a message it sent.
  ChatSession$Composer(
    TeardownStack teardowns, {
    required OpenedChat chat,
    required String title,
    required Dependencies dependencies,
    required FlutterView view,
    required SoftKeyboardPort softKeyboard,
    required PanelPresentationPolicy? presentationPolicy,
    required AttachPicker? attachPicker,
    required ChatSession$Feedback feedback,
    required ChatSession$Rights rights,
    required ChatSession$Messages messages,
    required ChatSession$Media media,
    required ChatSelectionController selection,
    required ChatSurfaces surfaces,
    required DraftOptionsBubbleBuilder draftBubble,
  }) : _dependencies = dependencies,
       _feedback = feedback,
       _rights = rights,
       _surfaces = surfaces {
    final host = rights.host;
    input = teardowns.own(
      ComposerSession(
        dependencies: dependencies.composer,
        view: view,
        keyboard: softKeyboard,
        policy: presentationPolicy,
        chat: ComposerChat(
          id: chat.chatId,
          messages: chat.source,
          // A chat that does not outlive a relaunch keeps no unsent text.
          drafts: chat.outlivesLaunch
              ? ComposerDrafts(store: dependencies.drafts, saved: chat.draft)
              : null,
          selection: selection,
          // The composer's length follows the chat's limits.
          capabilities: host.capabilities,
          feedback: host.feedback,
          panelFeedback: host.panelFeedback,
          accessAction: host.accessAction,
        ),
        actions: ComposerActions(
          send: messages.sendComposed,
          edit: messages.edit,
          confirmClearRecents: surfaces.confirmClearRecents,
          sendPastedMedia: _onPastedMedia,
          openPack: openPack,
          editPack: _editPack,
          libraryEdited: feedback.showLibraryEdit,
        ),
        // The strip's draft options preview the draft as this chat draws a
        // message it sent, by its media policy.
        linkPreviews: ComposerLinkPreviews(
          resolver: media.linkPreviews,
          mediaPolicy: media.host.policy,
          optionsBubble: draftBubble,
        ),
      ),
      (input) => input.dispose(),
    );
    if (dependencies.presence case final presence?) {
      final feed = teardowns.own(
        ChatPresenceFeed(
          presence: presence,
          chat: chat.chatId,
          text: input.composer.text,
          hasText: () => !input.composer.richText.isEmpty,
          editing: input.editing,
          panel: Listenable.merge([
            input.presentation.state,
            input.shell.selectedPageId,
          ]),
          stickersShown: () =>
              input.presentation.state.value.isVisible &&
              input.shell.selectedPageId.value == MediaPanelPages.stickersId,
        ),
        (feed) => feed.dispose(),
      );
      messages.addSentListener(feed.messageSent);
    }
    attach = teardowns.own(
      ChatAttach(
        dependencies: dependencies.attach,
        composer: input.composer,
        l10n: () => feedback.l10n,
        bulletins: feedback.bulletinSurfaces,
        send: messages.sendText,
        sendPlanned: messages.sendPlanned,
        chatTitle: title,
        capabilities: host.attach,
        yieldKeyboard: input.yieldKeyboardToPanel,
        returnKeyboard: input.handOffToKeyboard,
        holdChatPlayback: () => input.holdChatPlayback().release,
        keyboardUp: () => input.keyboardUp,
        ownKeyboard: (owned) => input.surfaceOwnsKeyboard = owned,
        picker: attachPicker,
      ),
      (attach) => attach.dispose(),
    );
    bulletinObstruction = teardowns.own(
      input.insets.bottomPadding.map(
        (bottom) => EdgeInsets.only(bottom: bottom),
      ),
      (obstruction) => obstruction.dispose(),
    );
  }

  final Dependencies _dependencies;
  final ChatSession$Feedback _feedback;
  final ChatSession$Rights _rights;
  final ChatSurfaces _surfaces;

  /// The composer, the panel shell and its presentation.
  late final ComposerSession input;

  /// The attach host: the sheet, the confirm box and the drop zones.
  late final ChatAttach attach;

  /// What covers the chat's bottom for a bulletin: the composer, its safe
  /// inset and the keyboard or panel.
  late final MappedValueListenable<double, EdgeInsets> bulletinObstruction;

  /// Opens the sheet of the pack [id]: a pack title in the panel, "View pack"
  /// in a preview or a menu, a custom emoji tapped in a message
  /// ([previewEmoji], shown above the sheet).
  ///
  /// A sticker sheet or an emoji sheet by what the pack holds. Its stickers
  /// are sent, and its emoji inserted, through the input set as a pick from
  /// the panel is; stickers only where the chat allows them.
  Future<void> openPack(PackId id, {ContentKey? previewEmoji}) async {
    final lookup = await _dependencies.packs.lookup(id);
    if (_feedback.isClosed) return;
    final kind = switch (lookup) {
      PackLookup$Found(:final pack) => pack.kind,
      // The sheet says the pack is not there.
      _ => PackKind.stickers,
    };
    final canPick = kind == PackKind.emoji || _rights.stickers.value.isAllowed;
    await _overChat(
      _surfaces.openPack(
        id,
        bulletins: _feedback.bulletins,
        kind: kind,
        onPick: canPick
            ? (item) => input.pickContent(item.key, kind: item.semanticKind)
            : null,
        onCopy: (item) => input.copyContent(item.key),
        previewEmoji: previewEmoji,
      ),
    );
  }

  /// Opens one emoji sheet of all [packs], the menu's "contains emoji from N
  /// packs": its emoji insert into the composer as a pick from the panel
  /// does.
  Future<void> openEmojiPacks(List<PackId> packs) => _overChat(
    _surfaces.openEmojiPacks(
      packs,
      bulletins: _feedback.bulletins,
      onPick: (item) => input.pickContent(item.key, kind: item.semanticKind),
      onCopy: (item) => input.copyContent(item.key),
    ),
  );

  // Holds the chat's stickers while a pack sheet is over it: what is under
  // the sheets pauses while their own stickers play. The app's
  // route observer leaves the clock running for a pack sheet (it holds it
  // only while the sheet moves), so the chat is held on its own.
  Future<void> _overChat(Future<void> sheet) async {
    final claim = input.holdChatPlayback();
    try {
      await sheet;
    } finally {
      claim.release();
    }
  }

  // A pack's edit asked by the panel: applied with its bulletin, a removal
  // or an archiving behind Undo.
  void _editPack(LibraryPackEdit edit) {
    final strings = _surfaces.packStrings;
    if (_feedback.isClosed || strings == null) return;
    final library = _dependencies.library;
    final pack = switch (_dependencies.packs.peek(edit.id)) {
      PackLookup$Found(:final pack) => pack,
      _ => null,
    };
    if (pack == null) {
      ChatPackSheets.applyAlone(library, edit);
      return;
    }
    final requests = [(edit: edit, pack: pack)];
    void apply() =>
        ChatPackSheets.apply(library, requests, strings, _feedback.bulletins);
    // Under a pointer a removal asks first; the panel it came from stays up
    // while it is asked.
    if (AppPlatformPolicy.current().confirmsPackRemovals &&
        ChatPackSheets.takesAway(requests)) {
      final hold = input.presentation.holdAutoHide();
      unawaited(
        _surfaces
            .confirmPackRemoval(requests)
            .then((confirmed) {
              if (confirmed && !_feedback.isClosed) apply();
            })
            .whenComplete(hold.release),
      );
      return;
    }
    apply();
  }

  // The demo sends no media: it shows what it would send, as a composer
  // shows pasted media before sending it. Cancelling pastes the text
  // that came with the media, if any.
  Future<bool> _onPastedMedia(List<PastedMedia> media) async {
    final send = await _surfaces.confirmPastedMedia(media);
    if (send) _feedback.showNotBuilt(NotBuilt.pastedMedia);
    return send;
  }
}
