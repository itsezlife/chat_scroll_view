import 'dart:async';

import 'package:attach_model/attach_model.dart';
import 'package:chat_capabilities/chat_capabilities.dart';
import 'package:chat_scroll_view/chat_scroll_view.dart';
import 'package:chat_scroll_view_example/src/common/l10n/not_built.dart';
import 'package:chat_scroll_view_example/src/common/model/bundled_item.dart';
import 'package:chat_scroll_view_example/src/common/model/chat_message.dart';
import 'package:chat_scroll_view_example/src/common/util/chat_copy_feedback.dart';
import 'package:chat_scroll_view_example/src/feature/capabilities/controller/chat_capabilities_binding.dart';
import 'package:chat_scroll_view_example/src/feature/capabilities/controller/chat_protection.dart';
import 'package:chat_scroll_view_example/src/feature/chat/controller/chat_file_actions.dart';
import 'package:chat_scroll_view_example/src/feature/chat/model/chat_action_outcome.dart';
import 'package:chat_scroll_view_example/src/feature/chat/model/chat_copy.dart';
import 'package:chat_scroll_view_example/src/feature/chat/model/chat_messages_copy_format.dart';
import 'package:chat_scroll_view_example/src/feature/composer/model/chat_outgoing_message.dart';
import 'package:chat_scroll_view_example/src/feature/media_save/controller/chat_media_saves.dart';
import 'package:chat_scroll_view_example/src/feature/media_save/model/chat_save_entries.dart';
import 'package:chat_scroll_view_example/src/feature/message/controller/message_reaction_choice.dart';
import 'package:chat_scroll_view_example/src/feature/message/model/message_delivery.dart';
import 'package:chat_scroll_view_example/src/feature/message/model/message_editability.dart';
import 'package:chat_scroll_view_example/src/feature/message_menu/model/message_menu_delivery.dart';
import 'package:chat_scroll_view_example/src/feature/notifications/controller/message_tones.dart';
import 'package:chat_scroll_view_example/src/feature/outbox/controller/outbox_chat.dart';
import 'package:chat_scroll_view_example/src/feature/outbox/model/outbox_notice.dart';
import 'package:chat_scroll_view_example/src/feature/packs/controller/library_actions.dart';
import 'package:content_model/content_model.dart'
    show
        ContentKey,
        LibraryEdit,
        LinkPreview,
        MediaItem,
        MediaItemId,
        PastedMedia,
        PickSource,
        Reaction,
        ReactionTrigger,
        RichClipboard,
        RichText;
import 'package:flutter/foundation.dart' show VoidCallback;
import 'package:flutter/widgets.dart' show Rect;
import 'package:message_media/message_media.dart'
    show LinkPreviewZone, MediaItemAction;
import 'package:mpx_core/mpx_core.dart' show PreparedMedia;
import 'package:mpx_transfer/mpx_transfer.dart' show PublishSource;

/// The user's commands on an open chat: from the menu of a message, the
/// selection's bar, the media viewer, the composer and the attach sheet, each
/// answering a [ChatActionOutcome] its caller carries out on its own surface.
///
/// The search steps itself (`ChatSearchController`).
///
/// | Commands | Come to |
/// | --- | --- |
/// | send, edit, retry, cancel, delete | quiet (the rows show it), or denied |
/// | begin an edit | the message goes into the composer; quiet when it may not be edited |
/// | copy | done, with what was copied; denied while protection refuses it |
/// | save, share, show in folder | quiet (the save and the share sheet tell their own), or denied |
/// | react | the reaction set or taken off, by the chat's rules |
/// | forward, reply, pin | not built; a protected message's forward is denied |
/// | open a link preview | its page opens; its button's action is not built |
///
/// The rights are read as a command runs, not as its row was shown: a menu or
/// a viewer left open while protection turned on is denied here. A denied
/// attempt is reported once, to the chat's capability feedback.
///
/// It shows nothing and takes no context. One per open chat, disposed with
/// it; a command of a closed chat is quiet and does nothing.
interface class ChatActions {
  /// The commands on the chat whose messages [source] holds and [outbox]
  /// sends.
  ///
  /// [rights] and [protection] say what the user may do; [saves] and [files]
  /// take its media to the device; [selection] and [scroll] are its list's.
  /// [reactions] is how a reaction is chosen.
  /// [library] are the commands on the user's packs and lists as this chat
  /// runs them; [describe] tells a sticker from text. [isSelf] says which
  /// messages are the user's own, and [editPolicy] which may be edited.
  /// [tones] saves a message's sound for notifications; null offers none.
  ChatActions({
    required ChatDataSource source,
    required OutboxChat outbox,
    required this.delivery,
    required ChatCapabilitiesBinding rights,
    required ChatProtectionBinding protection,
    required ChatMediaSaves saves,
    required ChatFileActions files,
    required ChatSelectionController selection,
    required ChatScrollController scroll,
    required RichClipboard clipboard,
    required MessageReactionChoice reactions,
    required this.library,
    required DescribeContent describe,
    required bool Function(IChatMessage message) isSelf,
    required MessageEditPolicy editPolicy,
    MessageTones? tones,
    String? Function(int messageId)? wordsOf,
  }) : _source = source,
       _outbox = outbox,
       _rights = rights,
       _protection = protection,
       _saves = saves,
       _files = files,
       _selection = selection,
       _scroll = scroll,
       _clipboard = clipboard,
       _reactions = reactions,
       _describe = describe,
       _isSelf = isSelf,
       _editPolicy = editPolicy,
       _tones = tones,
       _wordsOf = wordsOf;

  final ChatDataSource _source;
  final OutboxChat _outbox;
  final ChatCapabilitiesBinding _rights;
  final ChatProtectionBinding _protection;
  final ChatMediaSaves _saves;
  final ChatFileActions _files;
  final ChatSelectionController _selection;
  final ChatScrollController _scroll;
  final RichClipboard _clipboard;
  final MessageReactionChoice _reactions;
  final DescribeContent _describe;
  final bool Function(IChatMessage message) _isSelf;
  final MessageEditPolicy _editPolicy;
  final MessageTones? _tones;
  // The words open under a voice of a message.
  final String? Function(int messageId)? _wordsOf;

  /// The commands on the user's packs and lists.
  final LibraryActions library;

  bool _closed = false;

  static const ChatActionOutcome _quiet = ChatActionOutcome.quiet();

  // --- What may be done now --------------------------------------------------

  /// How the user's own messages are on their way.
  final MessageDelivery delivery;

  /// Whether the user may write in the chat.
  WriteAccess get writeAccess => _rights.value.writeAccess;

  /// What protection denies for any of [messageIds].
  ProtectionFlags protectionOf(Iterable<int> messageIds) =>
      _protection.flagsOfAll(messageIds);

  /// Whether every one of [messageIds] may be copied.
  bool canCopy(Iterable<int> messageIds) =>
      messageIds.every(_protection.canCopy);

  /// Whether the text of the message [messageId] may be edited, by the chat's
  /// capabilities and the platform's policy; never that of a sticker or a GIF.
  bool canEdit(int messageId) => switch (_source.getMessage(messageId)) {
    final message? => MessageEditability.canEdit(
      message,
      chat: _rights.value,
      policy: _editPolicy,
      now: DateTime.now(),
      isOwn: _isSelf(message),
      describe: _describe,
      delivery: delivery.menuDeliveryOf(messageId),
    ),
    null => false,
  };

  /// What the edit policy needs to know of [message], for its [item] where
  /// one is named.
  EditableMessage editFactsOf(IChatMessage message, {MediaItem? item}) =>
      MessageEditability.factsOf(
        message,
        isOwn: _isSelf(message),
        describe: _describe,
        delivery: delivery.menuDeliveryOf(message.id),
        item: item,
      );

  /// The per-item actions protection allows on [item] of the message
  /// [messageId].
  Set<MediaItemAction> itemActionsOf(int messageId, MediaItem item) =>
      _protection.itemActionsOf(messageId, item);

  /// Whether a file can be shared out of the app at all.
  bool get canShareFiles => _files.canShare;

  /// Whether [item] was saved where a file manager can show it.
  bool canReveal(MediaItem item) => _files.canReveal(item);

  /// The save entry offered over [targets] of the message [messageId], the
  /// press on [part]; null for none.
  ChatSaveEntry? saveEntryOf(
    int messageId,
    List<MediaItem> targets, {
    Object? part,
  }) => _saves.entryFor(messageId, targets, part: part);

  /// The save entry offered over the selected [messageIds]; null for none.
  ChatSaveEntry? selectionSaveEntryOf(Iterable<int> messageIds) =>
      _saves.selectionEntryOf(messageIds);

  // --- Send ------------------------------------------------------------------

  final List<VoidCallback> _$sentListeners = [];

  /// Hears each send the outbox accepted, until the chat closes. Adding one
  /// [listener] twice adds it once.
  void addSentListener(VoidCallback listener) {
    if (_closed || _$sentListeners.contains(listener)) return;
    _$sentListeners.add(listener);
  }

  /// Stops [listener] hearing the sends.
  void removeSentListener(VoidCallback listener) =>
      _$sentListeners.remove(listener);

  /// Sends what the composer produced: its body, and its link preview and
  /// `invertMedia` as the message's payload, which the bubbles read as a
  /// received message's.
  Future<ChatActionOutcome> sendComposed(ChatOutgoingMessage message) async =>
      sendText(message.body, payload: message.toJson()..remove('body'));

  /// Sends [text] as one send of the chat, its row shown at once: in slow
  /// mode the next send waits an interval. [payload] is the rest of the
  /// message (its link preview, `invertMedia`).
  ChatActionOutcome sendText(
    String text, {
    Map<String, Object?> payload = const {},
  }) {
    if (_closed) return _quiet;
    final (sent, denied) = _hearingDenial(
      () => _outbox.sendText(
        text,
        extras: payload,
        atBottom: _scroll.isAtTail.value,
      ),
    );
    if (sent != null) _onSent();
    return denied ?? _quiet;
  }

  /// Sends the attach sheet's plan, [sends], each message at the platform's
  /// pace once its previews are read; completes once the last one is in.
  ///
  /// The items not in [prepared] are prepared from [sources] in their own
  /// jobs; [origins] are where the picker showed each item. A message shows
  /// its items as media, and its text is the caption. The first accepted
  /// starts slow mode's wait; a refused one denies the outcome.
  Future<ChatActionOutcome> sendPlanned(
    List<PlannedSend> sends, {
    required Map<AttachItemId, PreparedMedia> prepared,
    required Map<AttachItemId, PublishSource> sources,
    required List<List<Rect?>> origins,
  }) async {
    if (_closed) return _quiet;
    ChatActionOutcome? denied;
    void hear(OutboxNotice notice) => denied ??= _deniedOf(notice);
    var started = false;
    _outbox.addNoticeListener(hear);
    try {
      await _outbox.sendPlannedInTurn(
        sends,
        bodies: [for (final send in sends) _captionOf(send)],
        prepared: prepared,
        sources: sources,
        origins: origins,
        atBottom: () => _closed ? null : _scroll.isAtTail.value,
        onAccepted: (_) {
          if (started || _closed) return;
          started = true;
          _onSent();
        },
      );
    } finally {
      _outbox.removeNoticeListener(hear);
    }
    return denied ?? _quiet;
  }

  /// Sends [media] pasted into the composer.
  ChatActionOutcome sendPasted(List<PastedMedia> media) =>
      _closed ? _quiet : const ChatActionOutcome.notBuilt(NotBuilt.pastedMedia);

  // The text a message of [send] shows beside its items: its caption (an
  // album's on the item the plan put it on), empty without one.
  static String _captionOf(PlannedSend send) => switch (send) {
    PlannedSend$Single(:final caption) => caption?.plain ?? '',
    final PlannedSend$Group group => [
      for (var i = 0; i < group.items.length; i++) ?group.captionOf(i)?.plain,
    ].join('\n'),
    PlannedSend$Text(:final caption) => caption.plain,
  };

  // Runs [send], with the denial the outbox tells while it runs: a refused
  // send answers nothing but that.
  (T, ChatActionOutcome?) _hearingDenial<T>(T Function() send) {
    ChatActionOutcome? denied;
    void hear(OutboxNotice notice) => denied ??= _deniedOf(notice);
    _outbox.addNoticeListener(hear);
    try {
      return (send(), denied);
    } finally {
      _outbox.removeNoticeListener(hear);
    }
  }

  static ChatActionOutcome? _deniedOf(OutboxNotice notice) => switch (notice) {
    OutboxNotice$Denied(:final action, :final reason) =>
      ChatActionOutcome.denied(action, reason),
    _ => null,
  };

  void _onSent() {
    _rights.startInterval();
    for (final listener in List.of(_$sentListeners, growable: false)) {
      listener();
    }
  }

  // --- On its way ------------------------------------------------------------

  /// Sends the failed message [messageId] again.
  ChatActionOutcome retry(int messageId) {
    if (!_closed) unawaited(delivery.retry(messageId));
    return _quiet;
  }

  /// Deletes the message [messageId] the server does not have: a failed one,
  /// or one on its way, whose send is cancelled.
  ChatActionOutcome deleteUnsent(int messageId) {
    if (!_closed) _outbox.binding.deleteOutgoingAt(messageId);
    return _quiet;
  }

  /// Cancels the sending of [item] of the message [messageId].
  ChatActionOutcome cancelSending(int messageId, MediaItem item) {
    if (!_closed) _outbox.binding.cancelItemAt(messageId, item.id);
    return _quiet;
  }

  /// Cancels the edit on its way of the message [messageId], which goes back
  /// to its text before.
  ChatActionOutcome cancelEditing(int messageId) {
    if (!_closed) _outbox.binding.cancelEditAt(messageId);
    return _quiet;
  }

  // --- Edit and delete -------------------------------------------------------

  /// Takes the message [messageId] to the composer; ends the selection.
  /// Quiet for one that may not be edited ([canEdit]). From the menu of one
  /// of its media, the edit is of that [item].
  ChatActionOutcome beginEdit(int messageId, {MediaItem? item}) {
    if (_closed || !canEdit(messageId)) return _quiet;
    final message = _source.getMessage(messageId);
    final content = message?.text;
    if (message == null || content == null) return _quiet;
    _selection.clear();
    return ChatActionOutcome.edits(
      messageId,
      content,
      caption: MessageEditability.editsCaption(message),
      item: item?.id,
    );
  }

  // How far up the last message to edit is looked for.
  static const int _editLastReach = 100;

  /// Takes the last message the user may edit to the composer; null when none
  /// is near the chat's end.
  ChatActionOutcome? editLast() {
    final newest = _source.newestKnownId;
    if (_closed || newest == null) return null;
    for (var id = newest; id > newest - _editLastReach; id--) {
      final message = _source.getMessage(id);
      if (message == null || !_isSelf(message)) continue;
      if (beginEdit(id) case final ChatActionOutcome$Edits begun) return begun;
    }
    return null;
  }

  /// Takes the one selected message to the composer.
  ChatActionOutcome editSelected() => switch (_loneSelected) {
    final messageId? => beginEdit(messageId),
    null => _quiet,
  };

  /// Saves [text] as the message [messageId]'s, with the [spoilers] changed
  /// of its media; the server keeps the edit.
  Future<ChatActionOutcome> edit(
    int messageId,
    String text, {
    Map<MediaItemId, bool> spoilers = const {},
  }) async {
    if (!_closed) _outbox.edit(messageId, text, spoilers: spoilers);
    return _quiet;
  }

  /// Deletes the messages [ids], through the outbox: the server keeps the
  /// delete, so they stay gone after a restart. Ends the selection.
  ChatActionOutcome delete(Iterable<int> ids) {
    if (_closed) return _quiet;
    final deleted = ids.toList();
    if (deleted.isNotEmpty) _outbox.binding.deleteMessages(deleted);
    _selection.clear();
    return _quiet;
  }

  /// Deletes the selected messages.
  ChatActionOutcome deleteSelected() => delete(_selection.selectedIds);

  /// Takes [item] out of the album [messageId]; its other items and its
  /// caption stay.
  ChatActionOutcome deleteItem(int messageId, MediaItem item) {
    if (!_closed) _outbox.removeItem(messageId, item.id);
    return _quiet;
  }

  // --- Copy ------------------------------------------------------------------

  /// Copies what is selected, the text or the messages, and ends the
  /// selection where the platform does.
  ChatActionOutcome copySelected() {
    if (_closed) return _quiet;
    if (_selection.isTextSelectionActive) {
      // The facade copies it, and reports the copy itself.
      unawaited(_selection.copyTextSelection());
      return _quiet;
    }
    final ids = _selection.selectedIds.toList();
    if (_refusesCopy(ids) case final denied?) return denied;
    final copied = _composed(ids);
    if (copied.isEmpty) return _quiet;
    unawaited(_clipboard.write(copied));
    ChatCopyFeedback.endSelection(_selection);
    return _copied(ChatCopyKind.messages, copied.plain);
  }

  /// Whether words are open under a voice of the message [messageId], which
  /// its Copy takes.
  bool hasOpenWords(int messageId) => _wordsOf?.call(messageId) != null;

  /// Copies the messages [ids] as text; [endsSelection] when they are the
  /// selected ones.
  Future<ChatActionOutcome> copyMessages(
    List<int> ids, {
    bool endsSelection = false,
  }) async {
    if (_closed) return _quiet;
    if (_refusesCopy(ids) case final denied?) return denied;
    final copied = _composed(ids);
    if (copied.isEmpty) return _quiet;
    await _clipboard.write(copied);
    if (endsSelection) ChatCopyFeedback.endSelection(_selection);
    return _copied(ChatCopyKind.messages, copied.plain);
  }

  /// Copies the text selected in the message [messageId], which read
  /// [snapshot] when its menu opened: the live selection with its spans, or
  /// the snapshot when it has gone since. Ends the selection.
  Future<ChatActionOutcome> copyTextSelection(
    int messageId,
    String snapshot,
  ) async {
    if (_closed || snapshot.isEmpty) return _quiet;
    if (_refusesCopy([messageId]) case final denied?) return denied;
    await _clipboard.write(switch (_selection.textSelectionContent()) {
      final content? => ChatCopy.selection(content),
      null => RichText.plain(snapshot),
    });
    ChatCopyFeedback.endSelection(_selection);
    return _copied(ChatCopyKind.textSelection, snapshot);
  }

  /// Copies the address [url]. An address is not the message's content:
  /// protection does not refuse it.
  Future<ChatActionOutcome> copyLink(String url) async {
    if (_closed) return _quiet;
    await _clipboard.write(RichText.plain(url));
    return _copied(ChatCopyKind.link, url);
  }

  /// Copies [code] of the message [messageId].
  Future<ChatActionOutcome> copyCode(int messageId, String code) async {
    if (_closed) return _quiet;
    if (_refusesCopy([messageId]) case final denied?) return denied;
    await _clipboard.write(ChatCopy.code(code));
    return _copied(ChatCopyKind.code, code);
  }

  RichText _composed(Iterable<int> ids) => ChatMessagesCopyFormat.forPolicy(
    _selection.selectionPolicy,
  ).compose(ChatCopiedMessage.of(ids, _source, wordsOf: _wordsOf));

  static ChatActionOutcome _copied(ChatCopyKind kind, String text) =>
      ChatActionOutcome.done(ChatActionNotice.copied(kind, text));

  // A protected message refuses the copy: the selection facade decides it
  // and reports the attempt.
  ChatActionOutcome? _refusesCopy(Iterable<int> ids) =>
      _selection.refusesCopy(ids)
      ? ChatActionOutcome.denied(
          CapabilityAction.copy,
          _protection.reasonFor(CapabilityAction.copy),
        )
      : null;

  // --- Selection -------------------------------------------------------------

  /// Enters the text selection of the one selected message.
  ChatActionOutcome selectText() {
    if (_loneSelected case final messageId? when !_closed) {
      _selection.enterTextSelection(messageId);
    }
    return _quiet;
  }

  int? get _loneSelected => switch (_selection.selectedIds.toList()) {
    [final messageId] => messageId,
    _ => null,
  };

  // --- React -----------------------------------------------------------------

  /// The user chose [reaction] for the message [messageId] through [trigger]:
  /// it is set or taken off, as the chat's rules say. [origin] is where its
  /// picture was on the screen, [source] how it was found.
  ChatActionOutcome react(
    int messageId,
    Reaction reaction, {
    ReactionTrigger trigger = ReactionTrigger.pick,
    Rect? origin,
    PickSource source = PickSource.collection,
  }) {
    if (_closed) return _quiet;
    // A denial is told by the reactions themselves.
    _reactions.choose(
      messageId,
      reaction,
      trigger,
      origin: origin,
      source: source,
    );
    return _quiet;
  }

  // --- Not built -------------------------------------------------------------

  /// Forwards the messages [ids].
  ChatActionOutcome forward(Iterable<int> ids) {
    if (_closed) return _quiet;
    for (final messageId in ids) {
      if (_deniedBy(ProtectionFlags.forward, messageId) case final denied?) {
        return denied;
      }
    }
    return const ChatActionOutcome.notBuilt(NotBuilt.forward);
  }

  /// Replies to the message [messageId].
  ChatActionOutcome reply(int messageId) => _notBuilt(NotBuilt.reply);

  /// Pins the message [messageId].
  ChatActionOutcome pin(int messageId) => _notBuilt(NotBuilt.pin);

  /// Deletes [item], shown by the media viewer, of the message [messageId].
  ChatActionOutcome deleteViewed(int messageId, MediaItem item) =>
      _notBuilt(NotBuilt.delete);

  ChatActionOutcome _notBuilt(NotBuilt feature) =>
      _closed ? _quiet : ChatActionOutcome.notBuilt(feature);

  // --- Media -----------------------------------------------------------------

  /// Saves [items] of the message [messageId] with [entry], one job for an
  /// album; the save tells its own progress and end. [source] is where it
  /// was asked.
  ChatActionOutcome save(
    int messageId,
    List<MediaItem> items,
    ChatSaveEntry entry, {
    required ChatSaveSource source,
  }) {
    if (_closed) return _quiet;
    final started = _saves.save(messageId, items, entry, source: source);
    return started == null ? _saveDenial([messageId]) : _quiet;
  }

  /// Saves the selected messages' media with [entry]; a started save ends
  /// the selection, as a delete does.
  ChatActionOutcome saveSelected(ChatSaveEntry entry) {
    if (_closed) return _quiet;
    final ids = _selection.selectedIds.toList();
    if (_saves.saveSelection(ids, entry) == null) return _saveDenial(ids);
    _selection.clear();
    return _quiet;
  }

  /// Saves [item], shown by the media viewer whose saves are [saves].
  ChatActionOutcome saveViewed(ChatViewerSaves saves, MediaItem item) {
    if (_closed) return _quiet;
    saves.save(item);
    return _saveDenial([saves.messageId]);
  }

  // Why a save of [ids] did not start: protection, whose denial the saves
  // reported themselves, or else a repeat they dropped.
  ChatActionOutcome _saveDenial(Iterable<int> ids) =>
      _protection.flagsOfAll(ids).contains(ProtectionFlags.save)
      ? ChatActionOutcome.denied(
          CapabilityAction.save,
          _protection.reasonFor(CapabilityAction.save),
        )
      : _quiet;

  /// Runs the per-item [action], other than a save, on [item] of the message
  /// [messageId]: a file's share and show in folder are the file actions',
  /// its name is copied; a picture's share and copy are not built.
  ChatActionOutcome actOn(
    int messageId,
    MediaItem item,
    MediaItemAction action,
  ) {
    if (_closed) return _quiet;
    if (!itemActionsOf(messageId, item).contains(action)) {
      return _deniedItem(messageId, action) ?? _quiet;
    }
    switch ((action, item.descriptor.fileName)) {
      case (MediaItemAction.copyFileName, final name?):
        unawaited(_clipboard.write(RichText.plain(name)));
        return const ChatActionOutcome.done(ChatActionNotice.fileNameCopied());
      case (MediaItemAction.share, _) when !item.kind.isPicture:
        unawaited(_files.share(messageId, item));
        return _quiet;
      case (MediaItemAction.showInFolder, _):
        unawaited(_files.reveal(messageId, item));
        return _quiet;
      case (MediaItemAction.copyImage, _):
        return const ChatActionOutcome.notBuilt(NotBuilt.copyImage);
      case _:
        return const ChatActionOutcome.notBuilt(NotBuilt.share);
    }
  }

  // The right [action] needs that protection takes; null when what keeps it
  // away is the item's kind.
  ChatActionOutcome? _deniedItem(int messageId, MediaItemAction action) =>
      switch (action) {
        MediaItemAction.copyImage || MediaItemAction.copyFileName => _deniedBy(
          ProtectionFlags.copy,
          messageId,
        ),
        MediaItemAction.share =>
          _deniedBy(ProtectionFlags.forward, messageId) ??
              _deniedBy(ProtectionFlags.save, messageId),
        _ => _deniedBy(ProtectionFlags.save, messageId),
      };

  // Reports the attempt when protection takes [flag] from [messageId].
  ChatActionOutcome? _deniedBy(ProtectionFlags flag, int messageId) {
    if (!_protection.flagsOf(messageId).contains(flag)) return null;
    final action = switch (flag) {
      ProtectionFlags.forward => CapabilityAction.forward,
      ProtectionFlags.save => CapabilityAction.save,
      _ => CapabilityAction.copy,
    };
    _protection.reportDenied(action, messageId);
    return ChatActionOutcome.denied(action, _protection.reasonFor(action));
  }

  // --- Going to a message ----------------------------------------------------

  /// Goes to the message [messageId], in the middle of the chat, and
  /// highlights it. Dropped while the chat is on its way to another.
  ChatActionOutcome showMessage(int messageId) {
    if (_closed) return _quiet;
    unawaited(
      _scroll.animateTo(
        messageId,
        highlight: true,
        alignment: 0.5,
        loadPolicy: AnimateToLoadPolicy.immediate,
        busyPolicy: AnimateToBusyPolicy.ignore,
      ),
    );
    return _quiet;
  }

  // --- Link previews ---------------------------------------------------------

  /// Runs a tap on the card of [page]: its body opens the page, its button
  /// the button's own action.
  ChatActionOutcome openLinkPreview(LinkPreviewZone zone, LinkPreview page) =>
      switch (zone) {
        _ when _closed => _quiet,
        LinkPreviewZone.body => ChatActionOutcome.opensLink(
          page.url.toString(),
        ),
        LinkPreviewZone.button => const ChatActionOutcome.notBuilt(
          NotBuilt.pageInPlace,
        ),
      };

  /// Saves the GIF [key] of the message [messageId] among the user's.
  ChatActionOutcome saveGif(int messageId, ContentKey key) {
    if (_closed) return _quiet;
    return _deniedBy(ProtectionFlags.save, messageId) ??
        library.edit(LibraryEdit.saveGif(key));
  }

  /// Whether the sound of the message [messageId] may be saved for
  /// notifications.
  bool canSaveTone(int messageId) => switch ((_tones, _soundOf(messageId))) {
    (final tones?, final item?) => tones.offers(
      item,
      isProtected: _isKept(messageId),
    ),
    _ => false,
  };

  /// Saves the sound of the message [messageId] for notifications.
  Future<ChatActionOutcome> saveTone(int messageId) async {
    final tones = _tones;
    final item = _soundOf(messageId);
    if (_closed || tones == null || item == null) return _quiet;
    if (_deniedBy(ProtectionFlags.save, messageId) case final denied?) {
      return denied;
    }
    final saving = await tones.save(item, isProtected: _isKept(messageId));
    if (_closed || saving == null) return _quiet;
    return ChatActionOutcome.done(ChatActionNotice.toneSaving(saving));
  }

  // The one item of the message; an album has no sound of its own.
  MediaItem? _soundOf(int messageId) =>
      switch (_source.getMessage(messageId)?.media) {
        [final item] => item,
        _ => null,
      };

  // Whether nothing of the message may be saved.
  bool _isKept(int messageId) =>
      _protection.flagsOfAll([messageId]).contains(ProtectionFlags.save);

  // --- The end ---------------------------------------------------------------

  /// The chat closed: no command does anything from now on. Idempotent.
  void dispose() {
    _closed = true;
    _$sentListeners.clear();
  }
}
