import 'dart:async';
import 'dart:ui' show FlutterView;

import 'package:chat_composer/chat_composer.dart'
    show DraftOptionsBubbleBuilder;
import 'package:chat_scroll_view/chat_scroll_view.dart'
    show ChatSelectionController;
import 'package:chat_scroll_view_example/src/common/util/mapped_value_listenable.dart';
import 'package:chat_scroll_view_example/src/common/util/soft_keyboard_port.dart';
import 'package:chat_scroll_view_example/src/common/util/teardown_stack.dart';
import 'package:chat_scroll_view_example/src/feature/account/model/account.dart';
import 'package:chat_scroll_view_example/src/feature/chat/controller/chat_actions.dart';
import 'package:chat_scroll_view_example/src/feature/chat/controller/chat_presence_feed.dart';
import 'package:chat_scroll_view_example/src/feature/chat/controller/chat_surfaces.dart';
import 'package:chat_scroll_view_example/src/feature/chat/controller/session/chat_session_feedback.dart';
import 'package:chat_scroll_view_example/src/feature/chat/controller/session/chat_session_media.dart';
import 'package:chat_scroll_view_example/src/feature/chat/controller/session/chat_session_rights.dart';
import 'package:chat_scroll_view_example/src/feature/chat/model/chat_action_outcome.dart';
import 'package:chat_scroll_view_example/src/feature/chat/model/chat_dependencies.dart';
import 'package:chat_scroll_view_example/src/feature/chat/model/opened_chat.dart';
import 'package:chat_scroll_view_example/src/feature/composer/controller/chat_attach.dart';
import 'package:chat_scroll_view_example/src/feature/composer/controller/composer_session.dart';
import 'package:chat_scroll_view_example/src/feature/composer/model/composer_chat.dart';
import 'package:chat_scroll_view_example/src/feature/composer/model/composer_link_previews.dart';
import 'package:chat_scroll_view_example/src/feature/composer/widget/media_panel_pages.dart';
import 'package:content_model/content_model.dart' show PackId;
import 'package:flutter/foundation.dart' show Listenable;
import 'package:flutter/widgets.dart' show EdgeInsets;
import 'package:panel_presentation/panel_presentation.dart'
    show PanelPresentationPolicy;

/// The open chat's composer: its text and panel, what is attached, what the
/// peer sees of the typing, and the packs whose content goes into it.
final class ChatSession$Composer {
  /// The composer of [chat], called [title], on [view]. What it sends,
  /// edits and changes goes through [actions], each outcome to
  /// [onOutcome]; back clears [selection] before it closes the panel.
  /// [draftBubble] draws the draft as this chat draws a message it sent.
  ChatSession$Composer(
    TeardownStack teardowns, {
    required OpenedChat chat,
    required String title,
    required ChatDependencies dependencies,
    required FlutterView view,
    required SoftKeyboardPort softKeyboard,
    required PanelPresentationPolicy? presentationPolicy,
    required AttachPicker? attachPicker,
    required ChatSession$Feedback feedback,
    required ChatSession$Rights rights,
    required ChatActions actions,
    required Future<void> Function(ChatActionOutcome outcome) onOutcome,
    required ChatSession$Media media,
    required ChatSelectionController selection,
    required ChatSurfaces surfaces,
    required DraftOptionsBubbleBuilder draftBubble,
  }) : _feedback = feedback,
       _surfaces = surfaces {
    final host = rights.host;
    input = teardowns.own(
      ComposerSession(
        dependencies: dependencies.composer,
        view: view,
        actions: actions,
        surfaces: surfaces,
        onOutcome: onOutcome,
        keyboard: softKeyboard,
        policy: presentationPolicy,
        chat: ComposerChat(
          id: chat.chatId,
          messages: chat.source,
          // A chat that does not outlive a relaunch keeps no unsent text.
          drafts: chat.outlivesLaunch
              ? ComposerDrafts(
                  store: dependencies.stores.drafts,
                  saved: chat.draft,
                )
              : null,
          selection: selection,
          // The composer's length follows the chat's limits.
          capabilities: host.capabilities,
          feedback: host.feedback,
          panelFeedback: host.panelFeedback,
          accessAction: host.accessAction,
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
    if (dependencies.account case Account$Synced(:final presence?)) {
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
      actions.addSentListener(feed.messageSent);
    }
    attach = teardowns.own(
      ChatAttach(
        dependencies: dependencies.attach,
        composer: input.composer,
        l10n: () => feedback.l10n,
        bulletins: feedback.bulletinSurfaces,
        actions: actions,
        underlay: input,
        chatTitle: title,
        capabilities: host.attach,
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

  final ChatSession$Feedback _feedback;
  final ChatSurfaces _surfaces;

  /// The composer, the panel shell and its presentation.
  late final ComposerSession input;

  /// The attach host: the sheet, the confirm box and the drop zones.
  late final ChatAttach attach;

  /// What covers the chat's bottom for a bulletin: the composer, its safe
  /// inset and the keyboard or panel.
  late final MappedValueListenable<double, EdgeInsets> bulletinObstruction;

  /// Shows the sheet [opened] names; completes once it closed. Its stickers
  /// are sent, and its emoji inserted, through the input set as a pick from
  /// the panel is.
  Future<void> openPack(ChatActionOutcome$OpensPack opened) => _overChat(
    _surfaces.openPack(
      opened.pack,
      bulletins: _feedback.bulletins,
      kind: opened.kind,
      onPick: opened.canPick
          ? (item) => input.pickContent(item.key, kind: item.semanticKind)
          : null,
      onCopy: (item) => input.copyContent(item.key),
      previewEmoji: opened.previewEmoji,
    ),
  );

  /// Shows one emoji sheet of all [packs], the menu's "contains emoji from N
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
}
