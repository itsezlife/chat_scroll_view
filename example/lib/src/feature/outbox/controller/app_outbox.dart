import 'dart:async';

import 'package:attach_model/attach_model.dart' show EditFile;
import 'package:attach_sheet/attach_sheet.dart' show AttachSentEdits;
import 'package:chat_capabilities/chat_capabilities.dart';
import 'package:chat_outbox/chat_outbox.dart' as outbox_ids show ChatId;
import 'package:chat_outbox/chat_outbox.dart' hide ChatId;
import 'package:chat_scroll_view/chat_scroll_view.dart' show ChatDataSource;
import 'package:chat_scroll_view_example/src/backend/backend.dart';
import 'package:chat_scroll_view_example/src/common/model/bundled_item.dart';
import 'package:chat_scroll_view_example/src/common/model/chat_id.dart';
import 'package:chat_scroll_view_example/src/common/model/message_edit.dart';
import 'package:chat_scroll_view_example/src/common/model/outgoing_payload.dart';
import 'package:chat_scroll_view_example/src/feature/outbox/controller/outbox_chat.dart';
import 'package:chat_scroll_view_example/src/feature/outbox/controller/unsent_messages.dart';
import 'package:chat_scroll_view_example/src/feature/outbox/data/lost_sources.dart';
import 'package:chat_scroll_view_example/src/feature/outbox/data/outbox_row_adapter.dart';
import 'package:chat_scroll_view_example/src/feature/outbox/data/outgoing_attachments.dart';
import 'package:chat_scroll_view_example/src/feature/outbox/data/outgoing_media.dart';
import 'package:content_model/content_model.dart' show SyncEngine;
import 'package:flutter/foundation.dart' show VoidCallback;
import 'package:mpx_core/mpx_core.dart' show MediaKey, RecipeAssetId;

/// The app's outbox: one `ChatOutbox` for every chat of the account, over
/// the transfer engine's publish jobs, its messages, edits and deletes sent
/// through the account's server ([AccountMessages]).
///
/// Made once, in the composition root, with the senders registered at once;
/// each chat is bound through [chat]. Who numbers the rows is the server's to
/// say ([AccountMessages.numbering]).
final class AppOutbox {
  /// An outbox making its jobs through [transfers], sending as [session]'s
  /// user through [messages], who reacted being [reactions]' word; the outgoing items' pictures are [media]'s (a
  /// registry of its own unless given: the app passes the one its media
  /// fetcher routes through). A fresh row appears as [appearance] says, the
  /// running platform's preset unless given.
  ///
  /// [clock] dates the outgoing rows: each send is stamped with the
  /// server's clock as the answers of the server taught it, never before
  /// its chat's newest message, and a confirmed row takes the date the
  /// server stored it at. With [positions], a failed message is put back
  /// where it was after a restart. [describe] is what the app knows of a
  /// piece of content, for the chat list's preview of a message on its way.
  ///
  /// [onMediaLetGo] hears the keys of the user's items no message shows any
  /// more: an edit replaced them, or brought them and came to nothing.
  /// [onSent] hears of each message the server confirmed, an album as one.
  AppOutbox({
    required OutboxTransfers transfers,
    required AccountSession session,
    required AccountMessages messages,
    required AccountReactions reactions,
    required DescribeContent describe,
    OutgoingMedia? media,
    OutgoingAppearancePolicy? appearance,
    OutgoingPositionStore? positions,
    OutgoingClock? clock,
    void Function(Set<MediaKey> keys)? onMediaLetGo,
    void Function(ChatId chat)? onSent,
  }) : _session = session,
       _messages = messages,
       _reactions = reactions,
       _transfers = transfers,
       _onMediaLetGo = onMediaLetGo,
       unsent = UnsentMessages(describe: describe),
       clock = clock ?? OutgoingClock(),
       media = media ?? OutgoingMedia() {
    outbox = ChatOutbox<OutgoingPayload>(
      transfers: transfers,
      codec: const OutgoingPayloadCodec$Json(),
      itemOf: _attachments.sendItemOf,
      idStrategyOf: (chatId) => _chatOf(chatId).binding.idStrategy,
      rowOf: (message, payload) =>
          _chatOf(message.chatId).binding.rowOf(message, payload),
      undecodableRowOf: (message) =>
          _chatOf(message.chatId).binding.undecodableRowOf(message),
      // The engine may tell of a chat this run has not opened: nothing of it
      // shows, and only a screen opening it hears.
      capabilitiesOf: (chatId) =>
          _$chats[ChatId.ofOutbox(chatId)]?.capabilities,
      feedbackOf: (chatId) =>
          _$chats[ChatId.ofOutbox(chatId)]?.feedback ?? CapabilityFeedback.none,
      onSent: (sent) {
        _bindingOf(sent.chatId)?.onSent(sent);
        onSent?.call(ChatId.ofOutbox(sent.chatId));
      },
      onCancelled: (cancelled) =>
          _bindingOf(cancelled.message.chatId)?.onCancelled(cancelled),
      onItemDropped: (dropped) =>
          _bindingOf(dropped.message.chatId)?.onItemDropped(dropped),
      onStoredAfterCancel: (stored) =>
          _bindingOf(stored.message.chatId)?.onStoredAfterCancel(stored),
      onStatusChanged: (message) {
        _$chats[ChatId.ofOutbox(message.chatId)]?.onStatusChanged(message);
      },
      localKeyOf: OutgoingMediaItem.localKeyOf,
      appearance: appearance,
      positions: positions,
    )..registerSender(_DatedSender(messages.sender, this.clock, _attachments));
    _outgoing = outbox.watchOutgoing().listen(unsent.show);
    edits = outbox.edits<MessageEdit>(
      codec: const MessageEditCodec(),
      // The app edits a sent message alone (an unsent one is not
      // editable), so no edit is ever folded into a send.
      fold: (payload, edit) =>
          throw StateError('An unsent message is not edited: $edit'),
      onSettled: (settlement) =>
          _bindingOf(settlement.pending.chatId)?.onEditSettled(settlement),
      onLetGo: _onEditLetGo,
    )..registerSender(_KeptPreviewsEditSender(messages.edits, _attachments));
    actions = outbox.actions(
      onSettled: (settlement) {
        _$chats[ChatId.ofOutbox(settlement.pending.chatId)]?.onActionSettled(
          settlement,
        );
        for (final listener in [..._$settledListeners]) {
          listener(settlement);
        }
      },
    )..registerSender(messages.actions);
  }

  final OutboxTransfers _transfers;

  final void Function(Set<MediaKey> keys)? _onMediaLetGo;

  /// Keeps the edits of what is sent, and makes an edited photo's missing file
  /// again; null (or before the app's edits are open) keeps none.
  AttachSentEdits? sentEdits;

  /// Lets go of the files of edited media no message reads any more, once
  /// the app's edits are open.
  void Function(Set<EditFile> files)? onEditFilesLetGo;

  late final LostSources _lostSources = LostSources(
    transfers: _transfers,
    edits: () => sentEdits,
  );

  final Set<Object> _$fileHolds = {};
  final List<EditLetGo<MessageEdit>> _$heldLetGos = [];

  /// Keeps the files of every message as they are, a version an edit replaced
  /// included, until the callback returned is called: for a surface that
  /// shows or edits a message's media over the chat, whose file an edit
  /// applied meanwhile would delete. Calling it again does nothing.
  VoidCallback holdFiles() {
    final hold = Object();
    _$fileHolds.add(hold);
    return () {
      if (!_$fileHolds.remove(hold) || _$fileHolds.isNotEmpty) return;
      final held = [..._$heldLetGos];
      _$heldLetGos.clear();
      held.forEach(_letGoOf);
    };
  }

  void _onEditLetGo(EditLetGo<MessageEdit> letGo) =>
      _$fileHolds.isEmpty ? _letGoOf(letGo) : _$heldLetGos.add(letGo);

  // Takes the user's items that only the version let go showed out of the
  // registry, and their files with them.
  void _letGoOf(EditLetGo<MessageEdit> letGo) {
    final inUse = {for (final version in letGo.inUse) ...version.outgoingKeys};
    final keys = letGo.content.outgoingKeys.difference(inUse);
    if (keys.isEmpty) return;
    keys.forEach(media.forget);
    _onMediaLetGo?.call(keys);
    final files = {
      for (final item in letGo.content.media ?? const <MessageEditItem>[])
        if (keys.contains(item.outgoing?.mediaKey))
          for (final file
              in item.outgoing?.source?.editFiles ?? const <RecipeAssetId>{})
            EditFile(file.value),
    };
    if (files.isNotEmpty) onEditFilesLetGo?.call(files);
  }

  /// The user's edits until the server confirms them: each shows at once
  /// with the clock, outlives the app and goes again when the server can
  /// be reached; a refusal takes the message back.
  late final ChatEdits<MessageEdit> edits;

  /// The user's deletes, read marks and reactions until the server confirms
  /// them:
  /// each applies at once, outlives the app and goes again when the server
  /// can be reached; a refusal is dropped silently.
  late final ChatActions actions;

  /// The outbox itself: statuses, lookups, cancel, retry and delete.
  late final ChatOutbox<OutgoingPayload> outbox;

  // What [unsent] is told of; it follows every chat from the launch on.
  late final StreamSubscription<void> _outgoing;

  /// The messages of every chat on their way or failed, for the chat list and
  /// the user's presence.
  final UnsentMessages unsent;

  /// The outgoing items' keys and where their pictures come from.
  final OutgoingMedia media;

  /// The account's server, as the outbox sends to it.
  final AccountMessages _messages;
  final AccountReactions _reactions;
  final AccountSession _session;

  /// The clock the outgoing rows are dated by; see [AppOutbox.new].
  final OutgoingClock clock;

  late final OutgoingAttachments _attachments = OutgoingAttachments(media);

  final Map<ChatId, OutboxChat> _$chats = {};
  bool _$disposed = false;

  final List<void Function(ActionSettlement settlement)> _$settledListeners =
      [];

  /// Hears how each pending action ended (the chat list's local changes
  /// settle by it). Adding one [listener] twice adds it once.
  void addActionSettledListener(
    void Function(ActionSettlement settlement) listener,
  ) {
    if (_$settledListeners.contains(listener)) return;
    _$settledListeners.add(listener);
  }

  /// Stops [listener] hearing the actions end.
  void removeActionSettledListener(
    void Function(ActionSettlement settlement) listener,
  ) => _$settledListeners.remove(listener);

  /// The outbox's side of [chatId], made on first use and kept for the app's
  /// run.
  OutboxChat chat(ChatId chatId) => _$chats.putIfAbsent(
    chatId,
    () => OutboxChat(
      chatId: chatId,
      makeBinding: (source, delivery) => _bind(chatId, source, delivery),
      messages: _messages,
      reactors: _reactions.reactors,
      session: _session,
      actions: actions,
      attachments: _attachments,
      media: media,
      lostSources: _lostSources,
      sentEdits: () => sentEdits,
      ownReceipts: () => _ownReceipts,
      outbox: outbox,
      clock: clock,
      rows: OutboxRowAdapter$ChatMessage(
        session: _session,
        media: media,
        keptOf: (row) => chat(chatId).keptMediaAt(row),
      ),
      holdFiles: holdFiles,
    ),
  );

  // The chat the outbox names [chatId].
  OutboxChat _chatOf(outbox_ids.ChatId chatId) => chat(ChatId.ofOutbox(chatId));

  OutboxBinding? _bindingOf(outbox_ids.ChatId chatId) =>
      _$chats[ChatId.ofOutbox(chatId)]?.bindingOrNull;

  OutboxBinding _bind(
    ChatId chatId,
    ChatDataSource source,
    DeliveryChat delivery,
  ) {
    // A chat still loading as the app closed: nobody would free its source.
    if (_$disposed) throw StateError('The outbox is closed; $chatId is not.');
    return OutboxChatBinding(
      chatId: chatId,
      source: source,
      outbox: outbox,
      edits: edits,
      actions: actions,
      receipts: _$synced?.receipts ?? _ownReceipts!,
      clock: clock,
      rows: chat(chatId).rows,
      numbering: _messages.numbering,
      sync: _$synced?.engine,
      delivery: delivery,
    );
  }

  /// The account sync the chats follow, once [followSync] set it.
  ({SyncEngine engine, OutgoingReceipts receipts})? _$synced;

  /// The read points of the chats while no account sync tells them.
  OutgoingReceipts? get _ownReceipts => switch (_$synced) {
    null => _$ownReceipts ??= OutgoingReceipts(outbox),
    _ => null,
  };
  OutgoingReceipts? _$ownReceipts;

  /// Account sync drives the chats from here on: a chat bound after this
  /// call follows [engine]'s committed changes of it (new messages, deletes,
  /// reads elsewhere, a history too long) instead of the server's
  /// deliveries, and its marks read [receipts]' read point. Called once,
  /// before the first chat is bound.
  void followSync(SyncEngine engine, OutgoingReceipts receipts) =>
      _$synced = (engine: engine, receipts: receipts);

  /// Stops the outbox, then frees the chats' message sources; the jobs run
  /// on in the engine.
  Future<void> dispose() async {
    if (_$disposed) return;
    _$disposed = true;
    _$settledListeners.clear();
    await _outgoing.cancel();
    final chats = [..._$chats.values];
    for (final chat in chats) {
      chat.dispose();
    }
    await actions.dispose();
    await edits.dispose();
    await outbox.dispose();
    _$ownReceipts?.dispose();
    for (final chat in chats) {
      chat.freeSource();
    }
    unsent.dispose();
  }
}

/// The server's message sender as the outbox asks it: what the outbox alone
/// knows goes with the send (the small pictures its rows made meanwhile), and
/// the date the server answers teaches the outbox's clock the server's time.
final class _DatedSender implements OutgoingMessageSender<OutgoingPayload> {
  const _DatedSender(this._sender, this._clock, this._attachments);

  final OutgoingMessageSender<OutgoingPayload> _sender;
  final OutgoingClock _clock;
  final OutgoingAttachments _attachments;

  @override
  Future<OutgoingSendAnswer<OutgoingPayload>> send(
    OutgoingSendRequest<OutgoingPayload> request,
  ) async {
    final payload = request.payload;
    final asked = _clock.now();
    final answer = await _sender.send(
      OutgoingSendRequest(
        chatId: request.chatId,
        clientMessageId: request.clientMessageId,
        payload: payload.withItems(
          _attachments.withKeptPreviews(payload.items),
        ),
        items: request.items,
        attempt: request.attempt,
        proposedId: request.proposedId,
      ),
    );
    if (answer case OutgoingSendResult(:final serverDate?)) {
      _clock.observeServerTime(serverDate, requestedAt: asked);
    }
    return answer;
  }
}

/// The server's edit sender as the outbox asks it: the media an edit brings
/// goes with the small pictures its row made meanwhile.
final class _KeptPreviewsEditSender implements OutgoingEditSender<MessageEdit> {
  const _KeptPreviewsEditSender(this._sender, this._attachments);

  final OutgoingEditSender<MessageEdit> _sender;
  final OutgoingAttachments _attachments;

  @override
  Future<OutgoingEditAnswer> send(OutgoingEditRequest<MessageEdit> request) {
    if (request.items.isEmpty) return _sender.send(request);
    final edit = request.edit;
    return _sender.send(
      OutgoingEditRequest(
        chatId: request.chatId,
        target: request.target,
        id: request.id,
        items: request.items,
        edit: MessageEdit(
          body: edit.body,
          editedAt: edit.editedAt,
          media: [
            for (final item in edit.media ?? const <MessageEditItem>[])
              switch (item.outgoing) {
                final outgoing? => MessageEditItem(
                  shown: item.shown,
                  outgoing: _attachments.withKeptPreviews([outgoing]).single,
                  upload: item.upload,
                ),
                null => item,
              },
          ],
        ),
      ),
    );
  }
}
