import 'dart:async';
import 'dart:ui' show FlutterView;

import 'package:bulletins/bulletins.dart' show BulletinSurfaces;
import 'package:chat_composer/chat_composer.dart'
    show DraftOptionsBubbleBuilder;
import 'package:chat_scroll_view/chat_scroll_view.dart'
    show ChatSelectionController;
import 'package:chat_scroll_view_example/src/common/model/chat_delivery_kind.dart';
import 'package:chat_scroll_view_example/src/common/util/mapped_value_listenable.dart';
import 'package:chat_scroll_view_example/src/common/util/soft_keyboard_port.dart';
import 'package:chat_scroll_view_example/src/common/util/teardown_stack.dart';
import 'package:chat_scroll_view_example/src/feature/account/model/account.dart';
import 'package:chat_scroll_view_example/src/feature/app/model/app_platform_policy.dart';
import 'package:chat_scroll_view_example/src/feature/audio/controller/chat_recording.dart';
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
import 'package:chat_scroll_view_example/src/feature/composer/controller/composer_media.dart';
import 'package:chat_scroll_view_example/src/feature/composer/controller/composer_session.dart';
import 'package:chat_scroll_view_example/src/feature/composer/data/media_panel_pages.dart';
import 'package:chat_scroll_view_example/src/feature/composer/model/chat_drop_bulletins.dart';
import 'package:chat_scroll_view_example/src/feature/composer/model/composer_chat.dart';
import 'package:chat_scroll_view_example/src/feature/composer/model/composer_link_previews.dart';
import 'package:chat_scroll_view_example/src/feature/media_editor/controller/chat_media_edit.dart';
import 'package:content_model/content_model.dart'
    show MediaItem, MediaItemId, PackId, PastedMedia;
import 'package:flutter/foundation.dart' show Listenable;
import 'package:flutter/widgets.dart' show BuildContext, EdgeInsets;
import 'package:mpx_library/mpx_library.dart' show DropRefusal, IntakeFile;
import 'package:panel_presentation/panel_presentation.dart'
    show PanelPresentationPolicy;

/// The open chat's composer: its text and panel, what is attached, what the
/// peer sees of the typing, and the packs whose content goes into it.
final class ChatSession$Composer implements ComposerMedia {
  /// The composer of [chat], called [title], on [view]. What it sends,
  /// edits and changes goes through [actions], each outcome to
  /// [onOutcome]; back clears [selection] before it closes the panel.
  /// [draftBubble] draws the draft as this chat draws a message it sent.
  ChatSession$Composer(
    TeardownStack teardowns, {
    required OpenedChat chat,
    required String title,
    required ChatDeliveryKind kind,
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
       _surfaces = surfaces,
       _bulletins = feedback.bulletinSurfaces {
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
        media: this,
        // A created sticker is on this device alone, so it is offered where
        // the messages are too: not in a chat of a server, whose people
        // would get a sticker they cannot see.
        createsStickers: chat.outbox.takesMedia,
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
        surfaces: surfaces.attach,
        allowsCover: kind.takesCovers,
        offersViewOnce: kind == ChatDeliveryKind.privateChat,
        media: media.host.policy,
        chatKey: () => chat.outlivesLaunch ? '${chat.chatId}' : null,
      ),
      (attach) => attach.dispose(),
    );
    mediaEdit = teardowns.own(
      ChatMediaEdit(
        input: input,
        attach: attach,
        rights: host,
        policy: AppPlatformPolicy.current().messageEditPolicy,
        outbox: chat.outbox,
        factsOf: (message, item) => actions.editFactsOf(message, item: item),
        transfers: dependencies.files.localContent,
        bulletins: feedback.bulletinSurfaces,
        l10n: () => feedback.l10n,
      )..bindMessages(chat.source),
      (edit) => edit.dispose(),
    );
    if (dependencies.recording case final app when app.kinds.isNotEmpty) {
      final presence = switch (dependencies.account) {
        Account$Synced(:final presence) => presence,
        Account$Unsynced() => null,
      };
      final chatRecording = teardowns.own(
        ChatRecording(
          chatId: chat.chatId,
          app: app,
          outbox: chat.outbox,
          media: dependencies.account.outbox.media,
          sender: () => dependencies.account.backend.session.user?.name ?? '',
          offersViewOnce: kind == ChatDeliveryKind.privateChat,
          capabilities: host.capabilities,
          feedback: host.feedback,
          recordsRound: dependencies.playback.recordingRound,
          notice: feedback.showNotice,
          l10n: () => feedback.l10n,
          onActivity: presence == null
              ? null
              : (activity) => activity == null
                    ? presence.presence.userStopped(chat.chatId)
                    : presence.userActed(chat.chatId, activity),
        ),
        (recording) => recording.dispose(),
      );
      // What plays is not closed, and the chat not left for another one,
      // over a recording the user wants to keep.
      media.sounds.mayLeave = chatRecording.letGo;
      recording = chatRecording;
    } else {
      recording = null;
    }
    bulletinObstruction = teardowns.own(
      input.insets.bottomPadding.map(
        (bottom) => EdgeInsets.only(bottom: bottom),
      ),
      (obstruction) => obstruction.dispose(),
    );
  }

  final ChatSession$Feedback _feedback;
  final ChatSurfaces _surfaces;
  final BulletinSurfaces _bulletins;

  /// The composer, the panel shell and its presentation.
  late final ComposerSession input;

  /// The attach host: the sheet, the confirm box and the drop zones.
  late final ChatAttach attach;

  /// The media of the message being edited: the bar's buttons, what is pasted
  /// or dropped meanwhile, the viewer's Edit.
  late final ChatMediaEdit mediaEdit;

  /// The voices and round videos recorded here; null on a device that records
  /// nothing.
  late final ChatRecording? recording;

  @override
  bool maySaveText(int id) => mediaEdit.maySaveText(id);

  @override
  Map<MediaItemId, bool> spoilersOf(int id) => mediaEdit.spoilersOf(id);

  // Where files go through the send box, pasted media opens it.
  @override
  Future<bool?> takePasted(List<PastedMedia> media) =>
      _surfaces.overChat((context) async {
        // While a message is edited the media goes into it.
        if (await mediaEdit.takePasted(context, media)) return true;
        if (attach.policy.confirmBox == null) return null;
        final files = await attach.filesOfPasted(media);
        if (!context.mounted || files.isEmpty) return files.isNotEmpty;
        unawaited(attach.openBox(context, files));
        return true;
      });

  /// Takes [files] dropped on the chat at [context]: into the message being
  /// edited, or else into the box, [asFiles] as files (null as the user last
  /// sent).
  Future<void> takeDropped(
    BuildContext context,
    List<IntakeFile> files, {
    required bool? asFiles,
  }) async {
    if (await mediaEdit.take(context, files, asFile: asFiles)) return;
    if (!context.mounted) return;
    await attach.openBox(context, files, asFiles: asFiles);
  }

  /// Says why what was dropped on the chat gave no file.
  void refuseDropped(DropRefusal reason) => _bulletins.show(
    ChatDropBulletins.refused(
      reason,
      ChatDropStrings.of(_feedback.l10n),
      isEditing: input.editing.value != null,
    ),
  );

  /// How the viewer edits [item] of the message [messageId]; null where it may
  /// not be edited there.
  ChatViewerItemEdit? viewerEditOf(int messageId, MediaItem item) =>
      mediaEdit.offersViewerEdit(messageId, item)
      ? (item, request) => _surfaces.overChat<void>(
          (context) => mediaEdit.editFromViewer(
            context,
            messageId,
            item,
            close: request.closeViewer,
          ),
        )
      : null;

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
