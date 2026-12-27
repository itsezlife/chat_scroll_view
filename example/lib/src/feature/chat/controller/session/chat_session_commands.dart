import 'dart:async';

import 'package:chat_scroll_view/chat_scroll_view.dart';
import 'package:chat_scroll_view_example/src/common/model/bundled_item.dart';
import 'package:chat_scroll_view_example/src/common/util/chat_copy_feedback.dart';
import 'package:chat_scroll_view_example/src/common/util/teardown_stack.dart';
import 'package:chat_scroll_view_example/src/feature/audio/model/chat_moments.dart';
import 'package:chat_scroll_view_example/src/feature/chat/controller/chat_actions.dart';
import 'package:chat_scroll_view_example/src/feature/chat/controller/chat_selection_actions.dart';
import 'package:chat_scroll_view_example/src/feature/chat/controller/chat_surfaces.dart';
import 'package:chat_scroll_view_example/src/feature/chat/controller/session/chat_session_bodies.dart';
import 'package:chat_scroll_view_example/src/feature/chat/controller/session/chat_session_composer.dart';
import 'package:chat_scroll_view_example/src/feature/chat/controller/session/chat_session_feedback.dart';
import 'package:chat_scroll_view_example/src/feature/chat/controller/session/chat_session_reactions.dart';
import 'package:chat_scroll_view_example/src/feature/chat/controller/session/chat_session_rights.dart';
import 'package:chat_scroll_view_example/src/feature/chat/model/chat_action_outcome.dart';
import 'package:chat_scroll_view_example/src/feature/chat/model/opened_chat.dart';
import 'package:chat_scroll_view_example/src/feature/diagnostics/model/journal_view.dart'
    show JournalFilter;
import 'package:chat_scroll_view_example/src/feature/message/controller/message_quick_reaction.dart';
import 'package:chat_scroll_view_example/src/feature/message/data/quick_reaction_setting.dart';
import 'package:chat_scroll_view_example/src/feature/message/model/message_delivery.dart';
import 'package:chat_scroll_view_example/src/feature/message_menu/controller/message_menu_session.dart';
import 'package:chat_scroll_view_example/src/feature/message_menu/data/message_menu_lookup.dart';
import 'package:chat_scroll_view_example/src/feature/message_menu/model/message_emoji_packs.dart';
import 'package:chat_scroll_view_example/src/feature/message_menu/model/message_menu_reactions.dart';
import 'package:chat_scroll_view_example/src/feature/packs/data/chat_pack_targets.dart';
import 'package:chat_scroll_view_example/src/feature/packs/model/panel_content.dart';
import 'package:chat_ui/chat_ui.dart' show QuickReactionController;
import 'package:chrome_foundation/chrome_foundation.dart' show ChromeCues;
import 'package:content_assets/content_assets.dart' show ContentAssetScope;
import 'package:content_model/content_model.dart'
    show
        ChatCorrelation,
        ChatDiagnostics,
        ChatEventCategory,
        ChatEventLevel,
        ContentKey,
        PackId,
        Reaction;
import 'package:flutter/widgets.dart' show BuildContext, Rect;
import 'package:message_media/message_media.dart';

/// How the chat's commands ([ChatActions]) reach the user: the menu of a
/// message and the actions on the selected ones, what a tap in a body means,
/// and what each command came to, shown and carried out here ([carryOut]).
final class ChatSession$Commands {
  /// The commands [actions] over the groups they show in. The menu
  /// reads [panel]'s packs; [offersLogs] is whether that of one message opens
  /// its Logs. [isGone] says that what a message had went once it was opened;
  /// [isGroup] is whether the chat is more than one person.
  ChatSession$Commands(
    TeardownStack teardowns, {
    required OpenedChat chat,
    required PanelContent panel,
    required ChatActions actions,
    required ChatSession$Feedback feedback,
    required ChatSession$Rights rights,
    required ChatSession$Composer composer,
    required ChatSession$Bodies bodies,
    required ChatSession$Reactions reactions,
    required ContentAssetScope assets,
    required QuickReactionSetting quickReactionSetting,
    required ChatSelectionController selection,
    required ChatSurfaces surfaces,
    required bool offersLogs,
    required bool Function(int messageId) isGone,
    required bool isGroup,
  }) : _chat = chat,
       _describe = panel.describe,
       _actions = actions,
       _feedback = feedback,
       _rights = rights,
       _composer = composer,
       _bodies = bodies,
       _selection = selection,
       _surfaces = surfaces {
    final lookup = MessageMenuLookup(
      chat.source,
      describe: panel.describe,
      library: panel.packs.library,
    );
    menu = MessageMenuSession(
      dataSource: chat.source,
      selection: selection,
      actions: actions,
      onOutcome: carryOut,
      surfaces: surfaces,
      lookup: lookup,
      emojiPacks: MessageEmojiPacks(
        of: lookup.emojiPacksOf,
        source: panel.packs.source,
      ),
      reactions: MessageMenuReactions(
        binding: reactions.binding,
        recents: () => reactions.choice.recent,
        picker: MessageMenuPickerContent(
          assets: assets,
          packs: panel.reactions.packs,
          search: panel.reactions.search,
          keyboard: reactions.keyboard,
        ),
      ),
      onLogs: offersLogs ? _openLogs : null,
      isGone: isGone,
      isGroup: isGroup,
    );
    quickReaction = MessageQuickReaction(
      setting: quickReactionSetting,
      choice: reactions.choice,
      set: reactions.binding.set,
      isBusy: (id) =>
          composer.input.editing.value != null ||
          chat.outbox.binding.isEditPendingAt(id),
      onReply: (id) => unawaited(carryOut(actions.reply(id))),
    );
    quickReactionControl = teardowns.own(
      QuickReactionController(
        onChosen: (message, reaction, picture) {
          if (message case final int id) {
            quickReaction.pressControl(id, reaction, picture);
          }
        },
      ),
      (control) => control.dispose(),
    );
    // A send moves the rows: what still flies has no chip to land on.
    actions.addSentListener(reactions.flight.cancelAll);
    teardowns.add(() => actions.removeSentListener(reactions.flight.cancelAll));
    selectionActions = teardowns.own(
      ChatSelectionActions(
        l10n: () => feedback.l10n,
        selection: selection,
        actions: actions,
        onOutcome: carryOut,
      ),
      (actions) => actions.dispose(),
    );
  }

  final OpenedChat _chat;
  final DescribeContent _describe;
  final ChatActions _actions;
  final ChatSession$Feedback _feedback;
  final ChatSession$Rights _rights;
  final ChatSession$Composer _composer;
  final ChatSession$Bodies _bodies;
  final ChatSelectionController _selection;
  final ChatSurfaces _surfaces;

  /// The menu of a message.
  late final MessageMenuSession menu;

  /// What a double press on a message does, and what the control beside one
  /// offers.
  late final MessageQuickReaction quickReaction;

  /// The quick reaction's control at a message under the pointer.
  late final QuickReactionController quickReactionControl;

  /// The actions on the selected messages, for the header.
  late final ChatSelectionActions selectionActions;

  // --- What a command came to -------------------------------------------------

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
        _composer.input.beginEdit(
          messageId,
          content,
          caption: caption,
          item: item,
        );
      case ChatActionOutcome$OpensLink(:final url):
        _feedback.showLink(url);
      case ChatActionOutcome$OpensPack():
        if (_feedback.isClosed) return;
        await _composer.openPack(outcome);
      case ChatActionOutcome$OpensEmojiPacks(:final packs):
        if (_feedback.isClosed) return;
        await _composer.openEmojiPacks(packs);
      case ChatActionOutcome$AsksPackRemoval(:final requests):
        if (_feedback.isClosed) return;
        if (await _surfaces.confirmPackRemoval(requests)) {
          await carryOut(_actions.library.applyPackEdits(requests));
        }
    }
  }

  void _tell(ChatActionNotice notice) {
    switch (notice) {
      case ChatActionNotice$Copied(:final kind, :final text):
        _showCopied(kind, text);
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

  // --- The menu of a message -------------------------------------------------

  /// Opens the menu of [request]'s message at [context], for a primary tap
  /// and a secondary click (the request's gesture): the menu's policy says
  /// which of them open it on the running platform
  /// (`MessageMenuPolicy.outcomeOf`).
  Future<void> presentMenu(
    BuildContext context,
    ChatMessageMenuRequest request,
  ) async {
    // One menu at a time: a burst of taps on the error badge opens it once.
    if (_feedback.isClosed || menu.isPresenting) return;
    if (!menu.opensOn(context, request)) return;
    if (request.partId case FailedBadgePart(:final pointerKind)) {
      ChatDiagnostics.current.emit(
        ChatEventLevel.debug,
        ChatEventCategory.outbox,
        OutgoingRowOp.badgeMenuOpened,
        correlation: ChatCorrelation(
          chatId: _chat.chatId,
          clientMessageId: _chat.outbox.binding.clientMessageIdAt(
            request.messageId,
          ),
          scrollId: '${request.messageId}',
        ),
        fields: () => {'pointer': pointerKind.name},
      );
    }
    await menu.present(context, request);
  }

  /// Whether a double press on the message [messageId] does anything now.
  bool hasDoublePress(int messageId) => quickReaction.isPossibleAt(messageId);

  /// The user pressed a message twice.
  void pressTwice(ChatMessageDoublePress press) =>
      quickReaction.pressTwice(press.messageId);

  /// What the control beside the message [messageId] offers; nothing while
  /// messages are selected.
  List<Reaction> offeredAt(int messageId) => _selection.isSelectionMode
      ? const []
      : quickReaction.offeredAt(messageId);

  /// Whether a long press on [request]'s message is the menu's, where the
  /// platform says so (a failed message); false when it is the viewport's
  /// selection.
  bool takesLongPress(BuildContext context, ChatMessageMenuRequest request) {
    if (_feedback.isClosed) return false;
    if (menu.isPresenting) return true;
    return menu.takesLongPress(context, request);
  }

  /// Takes the last message the user may edit to the composer; false when
  /// there is none.
  bool editLast() => switch (_actions.editLast()) {
    final outcome? => () {
      unawaited(carryOut(outcome));
      return true;
    }(),
    null => false,
  };

  /// Goes to the message [messageId].
  void showMessage(int messageId) =>
      unawaited(carryOut(_actions.showMessage(messageId)));

  /// Opens the options of the item [part] names in the message [messageId]:
  /// the per-item rows over the item's [rect].
  void openItemMenu(
    BuildContext context,
    int messageId,
    MediaHitPart part,
    Rect rect,
  ) {
    if (_feedback.isClosed) return;
    unawaited(menu.presentItem(context, messageId, part, rect));
  }

  // Opens the Logs screen on the events of the message [messageId]. An
  // outgoing message's records follow its client message id, which stays the
  // same while its row moves.
  void _openLogs(int messageId) => _surfaces.openLogs(switch (_chat
      .outbox
      .binding
      .clientMessageIdAt(messageId)) {
    final clientMessageId? => JournalFilter.ofOutgoing(clientMessageId),
    null => JournalFilter.ofMessage('$messageId'),
  }, capabilities: _rights.host.capabilities);

  // --- The selected messages -------------------------------------------------

  /// Copies what is selected, the text or the messages, and says so.
  void copySelected() => unawaited(carryOut(_actions.copySelected()));

  // --- A tap in a message ----------------------------------------------------

  /// What the user did in the viewport, and what it means here.
  void onInteraction(ChatSelectionInteraction interaction) {
    final l10n = _feedback.l10n;
    switch (interaction) {
      case ChatCopyRefused():
        _rights.protection.reportRefused(interaction);
      case ChatCopied(:final text, :final origin, :final gesture):
        if (gesture == ChatInlineGesture.longPress) {
          ChromeCues.play(ChatMoments.codeHeld);
        }
        _showCopied(switch (origin) {
          ChatCopyOrigin.textSelection => ChatCopyKind.textSelection,
          ChatCopyOrigin.messageSelection => ChatCopyKind.messages,
          ChatCopyOrigin.codeTap => ChatCopyKind.code,
        }, text);
      case ChatLinkActivated(:final title, :final url, :final gesture):
        switch (gesture) {
          case ChatInlineGesture.tap:
            _feedback.showLink(url);
          case ChatInlineGesture.longPress:
            _onLinkLongPress(title, url);
        }
      // The host decides what a mention means: a resolved one opens the user it
      // names; a username was only typed, so it is looked up by name first.
      case ChatResolvedMentionActivated(:final id, :final name):
        _feedback.showNotice(l10n.noticeUserProfileOf(name, id));
      case ChatUsernameMentionActivated(:final name):
        _feedback.showNotice(l10n.noticeResolvingUsername(name));
      case ChatHashtagActivated(:final tag):
        _feedback.showNotice(l10n.noticeSearchHashtag(tag));
      // A custom emoji in the text opens its pack's emoji sheet. A long press
      // is the message's.
      // The tapped emoji shows above the sheet.
      case ChatEmbedActivated(:final target, gesture: ChatInlineGesture.tap):
        _openPackOf(
          ChatPackTargets.ofEmbed(target, _describe),
          previewEmoji: ContentKey.tryParse(target),
        );
      case ChatEmbedActivated(gesture: ChatInlineGesture.longPress):
        break;
      case ChatStickerActivated(:final content, :final gesture):
        // A tap on an emoji with an effect is a direct interaction, and the
        // body replays it. Otherwise a tap on a sticker or a custom emoji
        // opens its pack; a GIF or a sticker without a pack
        // opens nothing. A long press is message selection and the body's
        // own.
        if (!_bodies.takesInteraction(interaction) &&
            gesture == ChatInlineGesture.tap) {
          _openPackOf(ChatPackTargets.ofContent(content, _describe));
        }
      // A body part's activation is its body's own (the media cell); the demo
      // adds nothing on top.
      case ChatBodyPartActivated():
        break;
      case ChatCodeActivated(:final gesture):
        // Host-owned copy path only when [copyCodeOnClick] is false.
        if (gesture == ChatInlineGesture.longPress) {
          ChromeCues.play(ChatMoments.codeHeld);
        }
    }
  }

  void _onLinkLongPress(String title, String url) {
    if (_feedback.isClosed) return;
    ChromeCues.play(ChatMoments.linkHeld);
    _surfaces.openLinkActions(
      title: title,
      url: url,
      onOpen: () => _feedback.showLink(url),
      onCopied: (text) => _showCopied(ChatCopyKind.link, text),
    );
  }

  /// A tap on the avatar or the name of [sender].
  void openSender(String sender) =>
      _feedback.showNotice(_feedback.l10n.noticeUserProfile(sender));

  // Opens the pack named by what was tapped in the chat, if any.
  void _openPackOf(PackId? id, {ContentKey? previewEmoji}) => unawaited(
    _actions.library.openPack(id, previewEmoji: previewEmoji).then(carryOut),
  );

  void _showCopied(ChatCopyKind kind, String text) =>
      _feedback.showCopied(kind, text, policy: _selection.selectionPolicy);
}
