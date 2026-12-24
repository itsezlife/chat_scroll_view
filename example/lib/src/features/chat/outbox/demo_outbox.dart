import 'dart:async';
import 'dart:ui' show Rect;

import 'package:attach_model/attach_model.dart';
import 'package:attach_sheet/attach_sheet.dart'
    show
        AttachEditRemake,
        AttachEditResults,
        AttachPreparation,
        AttachSentEdits;
import 'package:chat_capabilities/chat_capabilities.dart';
import 'package:chat_outbox/chat_outbox.dart';
import 'package:chat_scroll_view/chat_scroll_view.dart';
import 'package:chat_scroll_view_example/src/app/demo_chrome_strings.dart';
import 'package:chat_scroll_view_example/src/common/environment_specific/local_file.dart';
import 'package:chat_scroll_view_example/src/common/models/chat_message.dart';
import 'package:chat_scroll_view_example/src/features/chat/data/backend_chat_data_source.dart';
import 'package:chat_scroll_view_example/src/features/chat/data/history_changes.dart';
import 'package:chat_scroll_view_example/src/features/chat/outbox/chat_state_writer.dart';
import 'package:chat_scroll_view_example/src/features/chat/outbox/demo_chat_server.dart';
import 'package:chat_scroll_view_example/src/features/chat/outbox/demo_delivery.dart';
import 'package:chat_scroll_view_example/src/features/chat/outbox/demo_local_id_store.dart';
import 'package:chat_scroll_view_example/src/features/chat/outbox/demo_message_edit.dart';
import 'package:chat_scroll_view_example/src/features/chat/outbox/demo_outgoing_media.dart';
import 'package:chat_scroll_view_example/src/features/chat/outbox/demo_outgoing_payload.dart';
import 'package:chat_scroll_view_example/src/features/chat/outbox/source_lost_prompt.dart';
import 'package:chat_scroll_view_example/src/features/chat/utils/chat_message_preview.dart';
import 'package:content_assets/content_assets.dart'
    show ContentKeyMedia, MediaKeyContent;
import 'package:content_model/content_model.dart';
import 'package:flutter/foundation.dart'
    show Listenable, ValueListenable, ValueNotifier, VoidCallback, listEquals;
import 'package:l/l.dart';
import 'package:listen/listen.dart' as listen;
import 'package:mpx/mpx.dart' show NetworkClass;
import 'package:mpx_core/mpx_core.dart';
import 'package:mpx_library/mpx_library.dart'
    show IntakeKind, LibraryAssetId, LibraryKeys;
import 'package:mpx_transfer/mpx_transfer.dart';

/// The demo host's outbox: one `ChatOutbox` for every chat of the app, over
/// the transfer engine's publish jobs, its sender answering through the
/// in-process [server].
///
/// Made once, in the composition root, with the sender registered at once;
/// each chat is bound through [chat]. The row ids are the demo's own
/// (`LocalIds`): the server numbers its messages on its own, and each chat
/// keeps which local id shows which server message. So a message that
/// failed to send stays where it is for good, later sends are confirmed
/// below it, a retry brings it back at the end and a delete removes it; with
/// [positions], a restart puts it back where it was.
///
/// With a server that outlives the run (`DemoChatServer.load`) and
/// [localIds], a chat opened after a restart gets its history back first:
/// each message the server stores, at the local id it had, its media known
/// to the app's pipeline again. Only then are the outbox's own messages
/// restored, the failed ones in the holes between.
///
/// A chat bound to the backend's source ([BackendChatDataSource]) sends
/// through the same outbox, to the backend instead of the in-process
/// server: its rows are numbered as the backend numbers its messages
/// (`SequentialServerIds`), each attempt carries the message's client
/// message id, which the backend stores once, and a send the backend cannot
/// hear keeps sending until it can.
final class DemoOutbox {
  /// An outbox making its jobs through [transfers], sending as [sender] to
  /// [server] (a new one unless given); the outgoing items' pictures are
  /// [media]'s (a registry of its own unless given: the app passes the one
  /// its media fetcher routes through). A fresh row appears as [appearance]
  /// says, the running platform's preset unless given. [localIds] keeps
  /// which local id shows each server message, for the history after a
  /// restart; without it the map lasts the run.
  ///
  /// The in-process server stands in for a remote one: while [network] is
  /// none, or [networkCut] is on (the debug panel's switch), it cannot be
  /// reached, and a send or an edit answers unreachable and keeps its clock
  /// until the device is online again. An edit takes
  /// [editLatency] to reach the server, so its clock shows.
  ///
  /// [clock] dates the outgoing rows: each send is stamped with the
  /// server's clock as the answers of the server taught it, never before
  /// its chat's newest message, and a confirmed row takes the date the
  /// server stored it at.
  ///
  /// [onMediaLetGo] hears the keys of the user's items no message shows any
  /// more: an edit replaced them, or brought them and came to nothing.
  DemoOutbox({
    required OutboxTransfers transfers,
    DemoChatServer? server,
    DemoOutgoingMedia? media,
    OutgoingAppearancePolicy? appearance,
    OutgoingPositionStore? positions,
    DemoLocalIdStore? localIds,
    ValueListenable<NetworkClass>? network,
    ValueListenable<bool>? networkCut,
    this.editLatency = defaultEditLatency,
    this.sender = defaultSender,
    OutgoingClock? clock,
    void Function(Set<MediaKey> keys)? onMediaLetGo,
  }) : _onMediaLetGo = onMediaLetGo,
       _transfers = transfers,
       clock = clock ?? OutgoingClock(),
       server = server ?? DemoChatServer(),
       media = media ?? DemoOutgoingMedia(),
       _localIds = localIds,
       _network = network,
       _networkCut = networkCut {
    outbox = ChatOutbox<DemoOutgoingPayload>(
      transfers: transfers,
      codec: const DemoOutgoingPayloadCodec(),
      itemOf: _itemOf,
      idStrategyOf: (chatId) => chat(chatId)._ids,
      rowOf: (message, payload) =>
          chat(message.chatId)._rowOf(message, payload),
      capabilitiesOf: (chatId) => _$chats[chatId]?._capabilities,
      feedbackOf: (chatId) => chat(chatId)._feedback,
      onSent: (sent) => chat(sent.chatId)._onSent(sent),
      onCancelled: (cancelled) =>
          chat(cancelled.message.chatId)._onCancelled(cancelled),
      onItemDropped: (dropped) =>
          chat(dropped.message.chatId)._onItemDropped(dropped),
      onStoredAfterCancel: (stored) =>
          chat(stored.message.chatId)._onStoredAfterCancel(stored),
      onStatusChanged: (message) {
        _noteStatus(message);
        chat(message.chatId)._onStatusChanged(message);
      },
      localKeyOf: localKeyOf,
      undecodableRowOf: (message) =>
          chat(message.chatId)._undecodableRow(message),
      appearance: appearance,
      positions: positions,
    )..registerSender(_ServerSender(this));
    edits = outbox.edits<DemoMessageEdit>(
      codec: const DemoMessageEditCodec(),
      // The demo edits a sent message alone (an unsent one is not
      // editable), so no edit is ever folded into a send.
      fold: (payload, edit) =>
          throw StateError('An unsent message is not edited: $edit'),
      onSettled: (settlement) =>
          chat('${settlement.pending.chatId}')._onEditSettled(settlement),
      onLetGo: _onEditLetGo,
    )..registerSender(_EditSender(this));
    actions = outbox.actions(
      onSettled: (settlement) {
        chat('${settlement.pending.chatId}')._onActionSettled(settlement);
        for (final listener in [..._$settledListeners]) {
          listener(settlement);
        }
      },
    )..registerSender(_ActionSender(this));
  }

  /// How long an edit or an action takes to reach the in-process server by
  /// default: long enough for its clock to show.
  static const Duration defaultEditLatency = Duration(milliseconds: 700);

  /// How long an edit or an action (a delete) takes to reach the
  /// in-process server.
  final Duration editLatency;

  final ValueListenable<NetworkClass>? _network;
  final ValueListenable<bool>? _networkCut;

  /// Whether the server cannot be reached: the device is offline, or the
  /// debug panel cut the network.
  bool get _cut =>
      _network?.value == NetworkClass.none || (_networkCut?.value ?? false);

  /// The user's edits until the server confirms them: each shows at once
  /// with the clock, outlives the app and goes again when the server can
  /// be reached; a refusal takes the message back.
  late final ChatEdits<DemoMessageEdit> edits;

  /// The user's deletes and read marks until the server confirms them:
  /// each applies at once, outlives the app and goes again when the server
  /// can be reached; a refusal is dropped silently.
  late final ChatActions actions;

  /// The server every chat sends to.
  final DemoChatServer server;

  final OutboxTransfers _transfers;

  final void Function(Set<MediaKey> keys)? _onMediaLetGo;

  /// Keeps the edits of what is sent, and makes an edited photo's missing file
  /// again; null (or before the app's edits are open) keeps none.
  AttachSentEdits? sentEdits;

  /// Lets go of the files of edited media no message reads any more, once
  /// the app's edits are open.
  void Function(Set<EditFile> files)? onEditFilesLetGo;

  final Set<Object> _$fileHolds = {};
  final List<EditLetGo<DemoMessageEdit>> _$heldLetGos = [];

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

  void _onEditLetGo(EditLetGo<DemoMessageEdit> letGo) =>
      _$fileHolds.isEmpty ? _letGoOf(letGo) : _$heldLetGos.add(letGo);

  // Takes the user's items that only the version let go showed out of the
  // registry, and their files with them.
  void _letGoOf(EditLetGo<DemoMessageEdit> letGo) {
    final inUse = {for (final version in letGo.inUse) ...version.outgoingKeys};
    final keys = letGo.content.outgoingKeys.difference(inUse);
    if (keys.isEmpty) return;
    keys.forEach(media.forget);
    _onMediaLetGo?.call(keys);
    final files = {
      for (final item in letGo.content.media ?? const <DemoEditItem>[])
        if (keys.contains(item.outgoing?.mediaKey))
          for (final file
              in item.outgoing?.source?.editFiles ?? const <RecipeAssetId>{})
            EditFile(file.value),
    };
    if (files.isNotEmpty) onEditFilesLetGo?.call(files);
  }

  ChatStateWriter? _$chatState;
  final List<void Function(ActionSettlement settlement)> _$settledListeners =
      [];

  /// Where the chat list's commands in the action log go: the account's
  /// update log in process, or the backend's RPCs. Until then such an
  /// action is refused (the demo has no server for it).
  set chatStateWriter(ChatStateWriter writer) => _$chatState = writer;

  /// Whether the server cannot be reached now (offline, or cut by the debug
  /// panel).
  bool get serverCut => _cut;

  /// Hears how each pending action ended (the chat list's local changes
  /// settle by it).
  void addActionSettledListener(
    void Function(ActionSettlement settlement) listener,
  ) => _$settledListeners.add(listener);

  /// Stops [listener] hearing the actions end.
  void removeActionSettledListener(
    void Function(ActionSettlement settlement) listener,
  ) => _$settledListeners.remove(listener);

  /// The clock the outgoing rows are dated by; see [DemoOutbox.new].
  final OutgoingClock clock;

  /// The outgoing items' keys and where their pictures come from.
  final DemoOutgoingMedia media;

  /// The demo's signed-in user: who [sender] is unless given.
  static const String defaultSender = 'Hixie';

  /// The user the demo sends as.
  final String sender;

  final DemoLocalIdStore? _localIds;

  /// The outbox itself: statuses, lookups, cancel, retry and delete.
  late final ChatOutbox<DemoOutgoingPayload> outbox;

  final Map<String, DemoOutboxChat> _$chats = {};

  bool _$disposed = false;

  /// The binding of [chatId], made on first use and kept for the app's run.
  DemoOutboxChat chat(String chatId) =>
      _$chats.putIfAbsent(chatId, () => DemoOutboxChat._(this, ChatId(chatId)));

  /// The local content key a send item's [mediaKey] is cached under: the
  /// content key the media key names (`content_assets`' mapping), so a
  /// cell reading the row's item tracks the upload of that very key. A key
  /// of an earlier build of the demo, which names no content key, keeps its
  /// old form.
  static ContentKey localKeyOf(MediaKey mediaKey) =>
      mediaKey.contentKey ??
      ContentKey.document('$_legacyLocalPrefix${mediaKey.encoded}');

  static const String _legacyLocalPrefix = 'local:';

  // An item is uploaded from its prepared file ([prepared], the send's), or
  // prepared in its publish job from its source ([sources]), under a key
  // the chat can name ([DemoOutgoingMedia]; [minted], the one the send's
  // payload names, else a new one). One the host could not prepare (no
  // work folder, as on the web) has no file the engine can read: the demo
  // sends it by its key alone, as content the server holds.
  OutgoingSendItem _itemOf(
    AttachItem item,
    SendForm form, {
    Map<AttachItemId, PreparedMedia> prepared = const {},
    Map<AttachItemId, PublishSource> sources = const {},
    Map<AttachItemId, MediaKey> minted = const {},
  }) {
    final mediaKey = minted[item.id] ?? media.mint();
    final source = switch (prepared[item.id]) {
      final prepared? => PublishSource.prepared(prepared),
      null => sources[item.id] ?? const PublishSource.remote(),
    };
    return OutgoingSendItem(
      localKey: localKeyOf(mediaKey),
      mediaKey: mediaKey,
      source: source,
      fingerprint: switch (source) {
        PublishSource$Prepare() => _fingerprintOf(item, mediaKey),
        PublishSource$Prepared() || PublishSource$Remote() => null,
      },
      fileName: AttachPreparation.fileNameOf(item),
    );
  }

  // What the reuse table knows a library item's upload by: the library's
  // asset id and the asset's modification date. Without it the engine keys
  // the item by its file's path, size and time, and a library original is
  // read through a fresh copy on every lease (and a library key names no
  // file at all), so a second send of the same item never found the first
  // upload. Both values hold across picks and restarts; an edit in the
  // library moves the date, so changed content uploads again.
  //
  // Only for an item its publish job prepares: the engine adds the
  // preparation intent to the key, so a photo sent in high quality is not
  // taken for one sent compressed. A file prepared before the send carries
  // no intent, and keeps the file's own key.
  //
  // An edited video is known by its own key alone: its job always makes its
  // file, which the message plays.
  //
  // None for an item with a timer (it must not be found by a later send)
  // or an edited photo (its output is not the asset), nor for an asset
  // whose date the library does not tell: nothing would see its content
  // change. The value names an asset id, never user content, and no event
  // carries it.
  static String? _fingerprintOf(AttachItem item, MediaKey mediaKey) =>
      switch (item) {
        AttachItem(timer: _?) => null,
        _ when AttachEditResults.isPreparedWithEdits(item) =>
          'edited:${mediaKey.encoded}',
        AttachItem(isEdited: true) => null,
        AttachItem(
          source: AttachSource$Library(:final assetId),
          facts: AttachFacts(modified: final modified?),
        ) =>
          'library:${modified.toUtc().microsecondsSinceEpoch}:$assetId',
        _ => null,
      };

  /// [message] as the chat's row, at local id [id] (its server id unless
  /// given), showing [media].
  static UserChatMessage rowOfServer(
    DemoServerMessage message, {
    int? id,
    List<MediaItem> media = const [],
  }) {
    final at = message.sentAt.toLocal();
    return UserChatMessage(
      id: id ?? message.id,
      sender: message.sender,
      createdAt: at,
      updatedAt: message.editedAt?.toLocal() ?? at,
      content: message.body,
      payload: message.extras,
      media: media,
    );
  }

  /// What the server keeps of [payload]'s items, by item id, for the
  /// [items] a send carries (by item id, their local keys): each one the
  /// payload describes, in its stored form ([DemoOutgoingItemCodec]). An
  /// item dropped from the message is not among [items], so it is not kept.
  static Map<String, Map<String, Object?>> mediaOf(
    DemoOutgoingPayload payload,
    Map<MediaItemId, MediaKey> items,
  ) {
    final facts = {for (final item in payload.items) item.mediaKey: item};
    return {
      for (final MapEntry(:key, :value) in items.entries)
        if (facts[value] case final fact?)
          '$key': const DemoOutgoingItemCodec().encode(fact),
    };
  }

  /// Tells the app's pipeline and route again where the media of each of
  /// [messages] comes from (a restart forgot them), before any chat shows
  /// them: the chat list's thumbs of the newest messages fetch their
  /// pictures from the same sources their chat's cells do, with no chat
  /// opened first. An item the codec cannot read is skipped.
  void knowServerMedia(Iterable<DemoServerMessage> messages) =>
      messages.forEach(_mediaOfServer);

  // The media a stored message carries, each item known to the app's
  // pipeline and route again (a restart forgot them); an item the codec
  // cannot read is left out.
  List<MediaItem> _mediaOfServer(DemoServerMessage message) => [
    for (final MapEntry(:key, :value) in message.media.entries)
      if ((MediaItemId.tryParse(key), _storedItem(value)) case (
        final id?,
        final item?,
      ))
        _known(item).toMediaItem(id: id, localKey: localKeyOf(item.mediaKey)),
  ];

  // The media the server keeps of the message [serverId] of [chatId] in the
  // form the user sent it, by item id.
  Map<String, Map<String, Object?>> _storedMediaOf(
    ChatId chatId,
    int serverId,
  ) {
    if (server.messageAt('$chatId', serverId) case final message?) {
      return message.media;
    }
    return switch (server.historyChanges('$chatId').all[serverId]) {
      HistoryChange$Revised(:final media) => media,
      _ => const {},
    };
  }

  // An item the server has. No job reads the edit of its video any more, so
  // it is known by its cover alone and the other files may go.
  static DemoOutgoingItem? _storedItem(Map<String, Object?> stored) {
    try {
      final item = const DemoOutgoingItemCodec().decode(stored);
      return switch (item.source) {
        DemoOutgoingSource$Edited(:final cover) => item.withSource(
          DemoOutgoingSource.edited(cover: cover, files: const []),
        ),
        _ => item,
      };
    } on FormatException {
      return null;
    }
  }

  // [items], each without a small preview given the one [media] made from
  // its thumbnail since, if any: the message keeps it from here on, in its
  // journaled payload and in the server's copy.
  List<DemoOutgoingItem> _withKeptPreviews(List<DemoOutgoingItem> items) => [
    for (final item in items)
      switch ((item.preview, media.keptPreviewOf(item.mediaKey))) {
        (null, final kept?) => item.withPreview(kept),
        _ => item,
      },
  ];

  DemoOutgoingItem _known(DemoOutgoingItem item) {
    if (item.source case final source?) {
      media.know(
        item.mediaKey,
        source,
        descriptor: item.mediaDescriptor,
        isMade: item.isMade,
      );
    }
    return item;
  }

  // --- Chat list marks -------------------------------------------------------

  /// The statuses of the messages on their way or failed, by chat, as the
  /// outbox last reported them; sent and cancelled ones leave.
  final Map<ChatId, Map<ClientMessageId, OutgoingStatus>> _$unsent = {};
  final ValueNotifier<int> _$unsentRevision = ValueNotifier(0);

  /// The messages on their way or failed, by chat, as last reported.
  final Map<ChatId, Map<ClientMessageId, OutgoingMessage>> _$unsentMessages =
      {};

  /// Whether the last message of a chat to leave [_$unsent] was sent (not
  /// cancelled).
  final Map<ChatId, bool> _$lastLeftSent = {};

  void _noteStatus(OutgoingMessage message) {
    final chat = _$unsent.putIfAbsent(message.chatId, () => {});
    final messages = _$unsentMessages.putIfAbsent(message.chatId, () => {});
    switch (message.status) {
      case OutgoingStatus$Sent() || OutgoingStatus$Cancelled():
        messages.remove(message.clientMessageId);
        if (chat.remove(message.clientMessageId) == null) return;
        _$lastLeftSent[message.chatId] = switch (message.status) {
          OutgoingStatus$Sent() => true,
          _ => false,
        };
      case final status:
        chat[message.clientMessageId] = status;
        messages[message.clientMessageId] = message;
    }
    if (!_$disposed) _$unsentRevision.value++;
  }

  /// The newest message of each chat still on its way or failed, as the
  /// chat list shows it in the chat's top message's place (by chat id).
  Map<String, ChatTopMessage> get unsentTops => {
    for (final MapEntry(key: chat, value: messages) in _$unsentMessages.entries)
      if (messages.values.toList() case final list when list.isNotEmpty)
        '$chat': ?_topOf(
          list.reduce((a, b) => a.position >= b.position ? a : b),
        ),
  };

  /// Whether the last message of [chatId] that stopped being unsent was
  /// sent; false when it was cancelled (or none was).
  bool lastUnsentWasSent(String chatId) =>
      _$lastLeftSent[ChatId(chatId)] ?? false;

  // [message] as a chat list row's top message: its words and media through
  // the demo's one preview, dated when it was sent.
  ChatTopMessage? _topOf(OutgoingMessage message) {
    final DemoOutgoingPayload payload;
    try {
      payload = const DemoOutgoingPayloadCodec().decode(message.payload);
    } on FormatException {
      return null;
    }
    return ChatTopMessage(
      id: message.position,
      sender: payload.sender,
      date: payload.sentAt ?? DateTime.now(),
      preview: ChatMessagePreview.ofOutgoing(payload),
      outgoing: true,
    );
  }

  /// What the chat list marks [chatId]'s own top message with while the
  /// outbox holds a message of it that is not sent: failed when one
  /// failed, else on its way; null when none is held. Known from each
  /// message's first status change this run.
  OutgoingStatus? unsentStatusOf(String chatId) {
    final statuses = _$unsent[ChatId(chatId)]?.values ?? const [];
    return statuses.whereType<OutgoingStatus$Failed>().firstOrNull ??
        statuses.firstOrNull;
  }

  /// Notifies when [unsentStatusOf] may answer otherwise.
  Listenable get unsentChanges => _$unsentRevision;

  /// The send action of each chat whose message's media is being prepared
  /// or uploaded now, by the kind of its first item (a photo, a video, a
  /// file, an audio file): what the chat's members are told while it goes
  /// up. Changes with [unsentChanges].
  Map<CachedChatId, SendActionKind> get uploadingKinds => {
    for (final MapEntry(key: chat, value: messages) in _$unsentMessages.entries)
      if (messages.values
              .where(
                (message) => switch (message.status) {
                  OutgoingStatus$Preparing() ||
                  OutgoingStatus$Uploading() => message.items.isNotEmpty,
                  _ => false,
                },
              )
              .firstOrNull
          case final message?)
        CachedChatId('$chat'): _uploadKindOf(message),
  };

  // The send action of [message]'s first item; a file by its name's end.
  static SendActionKind _uploadKindOf(OutgoingMessage message) {
    final DemoOutgoingItem? item;
    try {
      item = const DemoOutgoingPayloadCodec()
          .decode(message.payload)
          .items
          .firstOrNull;
    } on FormatException {
      return SendActionKind.uploadingFile;
    }
    return switch (item?.kind) {
      MediaItemKind.photo => SendActionKind.uploadingPhoto,
      MediaItemKind.video ||
      MediaItemKind.animation => SendActionKind.uploadingVideo,
      _ when _audio.hasMatch(item?.fileName ?? '') =>
        SendActionKind.uploadingAudio,
      _ => SendActionKind.uploadingFile,
    };
  }

  static final RegExp _audio = RegExp(
    r'\.(mp3|m4a|aac|ogg|oga|opus|wav|flac)$',
    caseSensitive: false,
  );

  /// The account sync the demo chats follow, once [followSync] set it.
  SyncEngine? _$sync;
  OutgoingReceipts? _$receipts;

  /// Account sync drives the chats from here on: a demo chat bound after
  /// this call follows [engine]'s committed changes of it (new messages,
  /// deletes, reads elsewhere, a history too long) instead of the server's
  /// deliveries, and every chat's marks, the backend's included, read
  /// [receipts]' read point. Called once, before the first chat is bound.
  void followSync(SyncEngine engine, OutgoingReceipts receipts) {
    _$sync = engine;
    _$receipts = receipts;
  }

  /// Stops the outbox and the server, and frees the chats' message sources;
  /// the jobs run on in the engine.
  Future<void> dispose() async {
    if (_$disposed) return;
    _$disposed = true;
    for (final chat in _$chats.values) {
      chat._dispose();
    }
    await actions.dispose();
    await edits.dispose();
    await outbox.dispose();
    server.dispose();
    _$unsentRevision.dispose();
  }
}

/// One chat of the [DemoOutbox]: its message source, which the outbox's
/// rows live in, and the server's messages delivered into it.
///
/// [attach] hands it the chat's source once, on the chat's first open; the
/// binding keeps the source from then on, for the app's run, so the
/// outbox's rows and the sent messages are there when the chat opens again
/// and a send still in flight has its rows to move while the chat is
/// closed. Each open passes the screen's capabilities and denial feedback
/// ([attach]); [detach] takes them away when the screen goes.
final class DemoOutboxChat {
  DemoOutboxChat._(this._owner, this.chatId);

  final DemoOutbox _owner;

  /// The chat.
  final ChatId chatId;

  ChatDataSource? _$source;
  StreamSubscription<DemoServerMessage>? _$deliveries;

  /// Stops following account sync, for a chat that follows it.
  void Function()? _$stopSync;

  /// The newest read mark this device put for the chat (a server id), so a
  /// read update at or below it is this device's own coming back.
  int _$ownReadMark = -1;

  final ValueNotifier<int> _$readElsewhere = ValueNotifier(0);
  final ValueNotifier<int> _$historyStale = ValueNotifier(0);

  /// Notifies when the chat was read further on another device: the unread
  /// boundary clears. Never for this device's own read marks.
  Listenable get readElsewhere => _$readElsewhere;

  /// Notifies when account sync could not list what changed in the chat
  /// (its history too long): the messages the server stores are placed
  /// again from it, and the screen puts the unread boundary back at the
  /// read mark.
  Listenable get historyStale => _$historyStale;
  listen.ValueListenable<ChatCapabilities>? _capabilities;
  CapabilityDenialText? _denialText;
  CapabilityDeniedHandler? _onDenied;
  void Function(String announcement)? _announce;
  bool Function()? _atBottom;
  void Function()? _onEditRejected;
  void Function()? _onEditLost;

  /// Whether the list showed its newest message as each outgoing message
  /// was sent, for its row's appearance: the row may be built only once
  /// the list has scrolled to it.
  final Map<String, bool> _$atBottomAtSend = {};
  AskForLostSource? _askForSource;

  /// The status of each outgoing message, as the outbox last reported it:
  /// the bubbles read it on every build, and the outbox's own lookup
  /// reports an echo match each time.
  final Map<String, OutgoingStatus> _$statuses = {};

  /// Ticks on each status change, for [deliveryChanges].
  final ValueNotifier<int> _$statusRevision = ValueNotifier(0);
  Listenable? _$deliveryChanges;

  /// The messages a retry is under way for: it may wait on the user for a
  /// lost source's file, and a second retry of one meanwhile is dropped.
  final Set<String> _$retrying = {};

  /// Which client message id each sent row had, by its local id: "logs of
  /// this message" follows a sent message by it.
  final Map<int, ClientMessageId> _$sentClientIds = {};

  /// The local id showing each server message this run placed (sent or
  /// delivered), by its server id, and the reverse. The history the source
  /// held at [attach] is numbered as the server numbers it, so a row absent
  /// here has its local id as its server id.
  final Map<int, int> _$localIds = {};
  final Map<int, int> _$serverIds = {};

  void _mapIds({
    required int serverId,
    required int localId,
    bool persist = true,
  }) {
    _$localIds[serverId] = localId;
    _$serverIds[localId] = serverId;
    if (persist) _persistIds();
  }

  // Each write waits for the one before it, so the store ends with the
  // latest map whatever order the platform would finish them in.
  Future<void> _$idsWritten = Future.value();

  void _persistIds() {
    final store = _owner._localIds;
    if (store == null) return;
    final ids = Map<int, int>.of(_$localIds);
    // A failed write loses this map for the next run only (its messages
    // then come back at the end); the next change writes it whole again.
    _$idsWritten = _$idsWritten
        .then((_) => store.write('$chatId', ids))
        .onError<Object>(
          (error, stack) => l.w('The local ids were not kept: $error', stack),
        );
  }

  /// The chat's history put back after a restart, once per binding: the
  /// stored messages it found no local id for.
  Future<List<DemoServerMessage>>? _$history;

  /// The server id of the message at local id [id].
  int serverIdOf(int id) => _$serverIds[id] ?? id;

  /// The local id a read mark at the server's [serverId] names: the row of
  /// that message, else the newest row of a stored message before it, else
  /// [serverId] itself (the shipped history sits at the server's ids).
  int rowOfReadMark(int serverId) {
    if (_$localIds[serverId] case final row?) return row;
    int? row;
    for (final MapEntry(key: server, value: local) in _$localIds.entries) {
      if (server <= serverId && (row == null || local > row)) row = local;
    }
    return row ?? serverId;
  }

  /// The chat's id strategy, made for the outbox on the chat's first send
  /// (the source is attached by then): the demo's own ids, or the backend's
  /// for a chat bound to it, whose rows sit at the ids the backend gives
  /// its messages (the next one per chat).
  OutgoingIdStrategy get _ids => switch (_$backend) {
    null => _demoIds,
    _ => _backendIds,
  };

  /// The demo's own ids, which its server's messages are mapped to.
  late final LocalIds _demoIds = LocalIds(
    chatId: chatId,
    tail: OutgoingTailTarget.of(_source),
  );

  late final SequentialServerIds _backendIds = SequentialServerIds(
    chatId: chatId,
    tail: OutgoingTailTarget.of(_source),
  );

  /// The backend's source, for a chat bound to it: its sends go there.
  BackendChatDataSource? _$backend;

  /// The outgoing rows, by the row objects the outbox built: a moved row
  /// keeps its object, so its identity follows it.
  final Expando<ClientMessageId> _$identities = Expando('clientMessageId');

  ChatOutbox<DemoOutgoingPayload> get _outbox => _owner.outbox;

  /// The chat's denial feedback: its screen's while one is up, silent
  /// otherwise.
  late final CapabilityFeedback _feedback = CapabilityFeedback(
    denialText: (action, reason) => _denialText?.call(action, reason),
    onDenied: (action, reason) => _onDenied?.call(action, reason),
  );

  /// The chat's message source, once attached.
  ChatDataSource? get source => _$source;

  ChatDataSource get _source =>
      _$source ??
      (throw StateError('Chat $chatId has no message source attached.'));

  /// Whether [source] is the one this binding holds (and frees).
  bool holds(ChatDataSource source) => identical(source, _$source);

  /// Binds the chat to [source] on its first open (a later open passes the
  /// same one, from [source]), reads back the messages an earlier run left
  /// sending ([ChatOutbox.pendingFor]) and takes the screen's
  /// [capabilities], [denialText] and [onDenied]. [announce] speaks a
  /// send's start and end to assistive technology; [askForSource] asks the
  /// user for the file of an item whose upload source was lost, for a
  /// retry; [atBottom] reads whether the chat list shows its newest message
  /// (for a fresh row's appearance, as it was at the send). [delivery] is
  /// the kind of chat the marks of the user's messages follow
  /// ([deliveryOf]). [onEditLost] hears of a message that failed because the
  /// file its edit makes cannot be made any more: it is never sent without
  /// the edit.
  ///
  /// The server's counter starts after the history the source holds, and
  /// that history counts as read by the chat's peers. On the first open
  /// the messages the server already stores (an earlier run's) go into
  /// [source] first, each at the local id it had, before the outbox puts
  /// its own messages back: a sent message stays sent where it was, and a
  /// failed one comes back in its hole between them.
  Future<void> attach(
    ChatDataSource source, {
    listen.ValueListenable<ChatCapabilities>? capabilities,
    CapabilityDenialText? denialText,
    CapabilityDeniedHandler? onDenied,
    void Function(String announcement)? announce,
    AskForLostSource? askForSource,
    bool Function()? atBottom,
    DeliveryChat delivery = DeliveryChat.group,
    void Function()? onEditRejected,
    void Function()? onEditLost,
  }) async {
    _onEditRejected = onEditRejected;
    _onEditLost = onEditLost;
    if (_$source case final held? when !identical(held, source)) {
      throw StateError('Chat $chatId is bound to another message source.');
    }
    _$delivery = delivery;
    _capabilities = capabilities;
    _denialText = denialText;
    _onDenied = onDenied;
    _announce = announce;
    _askForSource = askForSource;
    _atBottom = atBottom;
    if (source case final BackendChatDataSource backend) {
      if (_$source == null) {
        _$source = source;
        _$backend = backend;
        source.identityOf = (message) => _$identities[message];
        // A row under a pending edit shows what the server does not hold:
        // the message cache keeps the server's version until it applies it.
        backend.showsUnconfirmed = (message) =>
            _owner.edits.isPending(chatId, _targetOf(message.id));
        // The echo of a message still on its way is the outbox's to place:
        // the history leaves a row the outbox holds (its identity) to it.
        // The others' read point comes from account sync's receipts.
        if (_owner._$receipts case final receipts?) {
          _$deliveryChanges = Listenable.merge([
            _$statusRevision,
            receipts.readPointOf(chatId),
          ]);
        }
      }
      for (final message in await _outbox.pendingFor(chatId)) {
        _$statuses.putIfAbsent(message.clientMessageId, () => message.status);
      }
      await _restoreEdits();
      return;
    }
    if (_$source == null) {
      _$source = source;
      source.identityOf = (message) => _$identities[message];
      final server = _owner.server..open(chatId, nextId: source.nextInsertId);
      if (source.nextInsertId > 0) {
        server.markRead(chatId, source.nextInsertId - 1);
      }
      // The deletes and edits of the source's own history an earlier run
      // made: kept by the server, applied to each row the source reads.
      if (source case final HistoryChangesSource shipped) {
        final changes = server.historyChanges(chatId);
        for (final change in changes.all.values) {
          if (change case HistoryChange$Revised(:final media)) {
            media.values
                .map(DemoOutbox._storedItem)
                .nonNulls
                .forEach(_owner._known);
          }
        }
        shipped.followHistoryChanges(changes);
      }
      if ((_owner._$sync, _owner._$receipts) case (
        final engine?,
        final receipts?,
      )) {
        _$stopSync = engine.followChat(CachedChatId('$chatId'), _onSync);
        _$deliveryChanges = Listenable.merge([
          _$statusRevision,
          receipts.readPointOf(chatId),
        ]);
      } else {
        _$deliveries = server.deliveries(chatId).listen(_onDelivery);
        _$deliveryChanges = Listenable.merge([
          _$statusRevision,
          server.readUpTo(chatId),
        ]);
      }
    }
    final unplaced = await (_$history ??= _restoreHistory(source));
    for (final message in await _outbox.pendingFor(chatId)) {
      _$statuses.putIfAbsent(message.clientMessageId, () => message.status);
    }
    unplaced.forEach(_placeStored);
    await _restoreEdits();
  }

  // The messages the server stores, each back at the local id it had,
  // inserted as one batch that pulls no reader down. Answers the ones that
  // have none (the app went between the server's answer and the row's
  // confirm), which go in once the outbox's own messages are back.
  Future<List<DemoServerMessage>> _restoreHistory(ChatDataSource source) async {
    final history = _owner.server.history('$chatId');
    if (history.isEmpty) return const [];
    final stored = await _owner._localIds?.read('$chatId') ?? const {};
    final rows = <IChatMessage>[];
    final unplaced = <DemoServerMessage>[];
    for (final message in history) {
      // A message this run placed already (a delivery while the read was
      // out) keeps its row.
      if (_$localIds.containsKey(message.id)) continue;
      final localId = stored[message.id];
      if (localId == null || source.getMessage(localId) != null) {
        unplaced.add(message);
        continue;
      }
      _mapIds(serverId: message.id, localId: localId, persist: false);
      if (message.clientMessageId case final clientMessageId?) {
        _$sentClientIds[localId] = ClientMessageId(clientMessageId);
      }
      rows.add(
        DemoOutbox.rowOfServer(
          message,
          id: localId,
          media: _owner._mediaOfServer(message),
        ),
      );
    }
    source.insertMessages(rows, reason: 'history', followSelf: false);
    return unplaced;
  }

  // A stored message the chat has no row for: the user's own one settles
  // the outbox's message (its restored row leaves) and takes the next id,
  // as a delivery would.
  void _placeStored(DemoServerMessage message) {
    // Placed by an earlier open.
    if (_$localIds.containsKey(message.id)) return;
    if (message.clientMessageId case final clientMessageId?) {
      final id = ClientMessageId(clientMessageId);
      _outbox.settleFromHistory(chatId, id, serverId: message.id);
      final row = _place(message);
      _$sentClientIds[row.id] = id;
    } else {
      _place(message);
    }
  }

  // [message] at the id the host numbers it: above the rows still sending,
  // below every other.
  IChatMessage _place(DemoServerMessage message) {
    final strategy = _demoIds;
    final row = DemoOutbox.rowOfServer(
      message,
      id: strategy.nextIncomingId,
      media: _owner._mediaOfServer(message),
    );
    _mapIds(serverId: message.id, localId: row.id);
    if (!strategy.incoming([row])) {
      _source.insertMessage(row, reason: 'server', followSelf: false);
    }
    return row;
  }

  /// The screen went: the outbox no longer reads its capabilities or shows
  /// its denials. The source and its rows stay.
  void detach() {
    _capabilities = null;
    _denialText = null;
    _onDenied = null;
    _announce = null;
    _askForSource = null;
    _atBottom = null;
    _onEditRejected = null;
    _onEditLost = null;
  }

  /// Whether a send of the chat is in flight; see [ChatOutbox.sendInFlight].
  ValueListenable<bool> get sendInFlight => _outbox.sendInFlight(chatId);

  /// Sends [body] (its [extras] beside it) as a text message; null when the
  /// chat's capabilities refuse it.
  OutgoingMessage? sendText(
    String body, {
    Map<String, Object?> extras = const {},
  }) => _accepted(
    _outbox.sendText(
      chatId,
      RichText.plain(body),
      payload: _payloadOf(body, extras),
    ),
  );

  /// Sends each of [sends], a send plan's, with the body the demo shows for
  /// it ([bodies], one per send), the items' [prepared] files, the
  /// [sources] each item not prepared yet is prepared from in its publish
  /// job (`PublishSource.prepare`; the message's row and its local
  /// preview show meanwhile) and send [origins] (the picker's, by planned
  /// send), all of them now. Answers each message, or null for one the
  /// chat's capabilities refused. [sendPlannedInTurn] is the pick's own
  /// pace.
  List<OutgoingMessage?> sendPlanned(
    List<PlannedSend> sends, {
    required List<String> bodies,
    Map<AttachItemId, PreparedMedia> prepared = const {},
    Map<AttachItemId, PublishSource> sources = const {},
    List<List<Rect?>>? origins,
  }) {
    _checkBodies(sends, bodies);
    return [
      for (final (index, send) in sends.indexed)
        _commit(
          _stage(send, prepared),
          bodies[index],
          origins?[index],
          prepared,
          sources,
        ),
    ];
  }

  /// [sendPlanned] at the platform's pace for a pick split into several
  /// messages (the outbox's `appearance.batchPace`): each message goes in
  /// once its items' previews are read ([DemoOutgoingMedia.readPreview]),
  /// one after another, or all together once every one's are. The gap
  /// between the rows is that read, so each row appears with its pictures
  /// and slides in on its own.
  ///
  /// Answers each message as [sendPlanned] does, once the last one is in;
  /// [onAccepted] hears of each accepted one as it goes in. A message
  /// whose turn comes after the outbox is disposed is not sent (null).
  Future<List<OutgoingMessage?>> sendPlannedInTurn(
    List<PlannedSend> sends, {
    required List<String> bodies,
    Map<AttachItemId, PreparedMedia> prepared = const {},
    Map<AttachItemId, PublishSource> sources = const {},
    List<List<Rect?>>? origins,
    void Function(OutgoingMessage message)? onAccepted,
  }) async {
    _checkBodies(sends, bodies);
    final staged = <int, _StagedSend>{};
    final messages = List<OutgoingMessage?>.filled(sends.length, null);
    await _outbox.appearance.batchPace.run(
      [for (var index = 0; index < sends.length; index++) index],
      ready: (index) {
        final stage = staged[index] = _stage(sends[index], prepared);
        return _previewsOf(stage);
      },
      send: (index) {
        if (_owner._$disposed) return;
        final message = messages[index] = _commit(
          staged.remove(index)!,
          bodies[index],
          origins?[index],
          prepared,
          sources,
        );
        if (message != null) onAccepted?.call(message);
      },
    );
    return messages;
  }

  /// The longest a message of a pick waits for its previews: past it the
  /// row goes in with what was read, its cells fetching the rest. A guard
  /// for a thumbnail the platform fetches on demand (an asset held in the
  /// cloud), which would hold this message and every one after it; not
  /// the gap between the rows, which is the reads themselves.
  static const Duration previewWait = Duration(seconds: 1);

  Future<void> _previewsOf(_StagedSend stage) => Future.wait([
    for (final item in stage.items)
      if (item.mediaDescriptor case final descriptor?)
        _owner.media.readPreview(descriptor),
  ]).timeout(previewWait, onTimeout: () => const []);

  static void _checkBodies(List<PlannedSend> sends, List<String> bodies) {
    if (bodies.length != sends.length) {
      throw ArgumentError.value(bodies.length, 'bodies', 'One per send.');
    }
  }

  // [send]'s items as the demo knows them: a key minted for each, and its
  // source told to the media registry, ready to be read or sent.
  _StagedSend _stage(
    PlannedSend send,
    Map<AttachItemId, PreparedMedia> prepared,
  ) {
    final (attachItems, form) = switch (send) {
      PlannedSend$Single(:final item, :final form) => ([item], form),
      PlannedSend$Group(:final items, :final form) => (items, form),
      PlannedSend$Text() => (const <AttachItem>[], SendForm.media),
    };
    final media = _owner.media;
    final minted = {for (final item in attachItems) item.id: media.mint()};
    final items = [
      for (final item in attachItems)
        _factsOf(item, form, minted[item.id]!, prepared[item.id]),
    ];
    for (final (index, item) in items.indexed) {
      if (item.source case final source?) {
        media.know(
          item.mediaKey,
          source,
          thumbnail: prepared[attachItems[index].id]?.thumbnail,
          descriptor: item.mediaDescriptor,
          isMade: item.isMade,
        );
      }
    }
    return (send: send, minted: minted, items: items);
  }

  OutgoingMessage? _commit(
    _StagedSend stage,
    String body,
    List<Rect?>? origins,
    Map<AttachItemId, PreparedMedia> prepared,
    Map<AttachItemId, PublishSource> sources,
  ) {
    final (:send, :minted, :items) = stage;
    final message = _outbox.send(
      chatId,
      send,
      payload: _payloadOf(
        body,
        const {},
        items: _owner._withKeptPreviews(items),
      ),
      origins: origins,
      itemOf: (item, form) => _owner._itemOf(
        item,
        form,
        prepared: prepared,
        sources: sources,
        minted: minted,
      ),
    );
    _accepted(message);
    if (message != null) {
      for (final item in switch (send) {
        PlannedSend$Single(:final item) => [item],
        PlannedSend$Group(:final items) => items,
        PlannedSend$Text() => const <AttachItem>[],
      }) {
        unawaited(_owner.sentEdits?.keep(item));
      }
    }
    // The server shows the chat's peers that media is on its way.
    if (message != null && message.items.isNotEmpty) {
      _owner.server.sendStarted(chatId, message.clientMessageId);
    }
    return message;
  }

  // A send the outbox accepted starts: it reads sending, and says so.
  OutgoingMessage? _accepted(OutgoingMessage? message) {
    if (message == null) return null;
    if (_atBottom case final atBottom?) {
      _$atBottomAtSend[message.clientMessageId] = atBottom();
    }
    _$statuses[message.clientMessageId] = message.status;
    _$statusRevision.value++;
    _announce?.call(DemoOutgoingStrings.sending);
    return message;
  }

  DemoOutgoingPayload _payloadOf(
    String body,
    Map<String, Object?> extras, {
    List<DemoOutgoingItem> items = const [],
  }) => DemoOutgoingPayload.fromWire(
    sender: _owner.sender,
    body: body,
    extras: extras,
    items: items,
    sentAt: _stamp(),
  );

  /// The time a message sent now shows until the server stores it: the
  /// server's clock, never before the chat's newest confirmed message
  /// (whatever brought it: a fetch, a delivery, a send's answer).
  DateTime _stamp() {
    final clock = _owner.clock;
    if (_$source?.getMessage(_ids.tip) case final newest?
        when _$identities[newest] == null) {
      clock.observeMessage(chatId, newest.createdAt);
    }
    return clock.stamp(chatId);
  }

  // What [item] is, for its row: sent as a file it is one, its picture
  // still described as the picture it is; its size the prepared file's,
  // else the picker's.
  static DemoOutgoingItem _factsOf(
    AttachItem item,
    SendForm form,
    MediaKey mediaKey,
    PreparedMedia? prepared,
  ) {
    final facts = item.facts;
    final kind = item.effectiveKind;
    return DemoOutgoingItem(
      mediaKey: mediaKey,
      kind: switch ((form, kind)) {
        (SendForm.file, _) => MediaItemKind.file,
        (_, AttachKind.photo) => MediaItemKind.photo,
        (_, AttachKind.video) => MediaItemKind.video,
        (_, AttachKind.animation) => MediaItemKind.animation,
        (_, AttachKind.audio || AttachKind.file) => MediaItemKind.file,
      },
      width: prepared?.dimensions?.width ?? item.effectiveDimensions?.width,
      height: prepared?.dimensions?.height ?? item.effectiveDimensions?.height,
      // Of an edited video about what its job makes, of an edited photo not
      // known: never the original's.
      byteSize: prepared?.byteSize ?? item.effectiveByteSize,
      duration: item.effectiveDuration,
      fileName: AttachPreparation.fileNameOf(item),
      // A picture sent as a file is still that picture: its row's square
      // draws it, which needs its form. A document from the file system is
      // one when its type says so (an image or a video), however it was
      // picked: its square draws it from the file itself, as the item has
      // no thumbnail of its own.
      // An animation its job makes is a video file, unlike one picked as a GIF.
      form: switch ((form, kind)) {
        (_, AttachKind.animation) when AttachEditResults.isMadeAsVideo(item) =>
          MediaForm.video,
        (SendForm.file, AttachKind.photo) => MediaForm.still,
        (SendForm.file, AttachKind.video) => MediaForm.video,
        (SendForm.file, AttachKind.animation) => MediaForm.animatedImage,
        (_, AttachKind.file) => _pictureFormOf(facts),
        _ => null,
      },
      source: _sourceOf(item),
      isMade: AttachEditResults.isPreparedWithEdits(item),
    );
  }

  // Where the item's picture is: an edited one's rendered file, never the
  // original it was made from; an edited video's cover, and its files. One
  // with a chosen quality alone looks as it was picked.
  static DemoOutgoingSource? _sourceOf(AttachItem item) => switch ((
    item.derived?.localKey,
    item.source,
    item.edits?.files,
  )) {
    (final rendered?, _, _) => DemoOutgoingSource.key(MediaKey.parse(rendered)),
    (_, _, [_, ...] && final files)
        when AttachEditResults.isPreparedWithEdits(item) =>
      DemoOutgoingSource.edited(
        cover: AttachEditResults.fileOf(item.derived?.thumbnailKey),
        files: [for (final file in files) RecipeAssetId(file.name)],
      ),
    (_, AttachSource$Library(:final assetId), _) => DemoOutgoingSource.key(
      LibraryKeys.keyOf(LibraryAssetId(assetId)),
    ),
    (
      _,
      AttachSource$Captured(:final localKey) ||
          AttachSource$Pasted(:final localKey),
      _,
    ) =>
      DemoOutgoingSource.key(MediaKey.parse(localKey)),
    (_, AttachSource$File(:final path), _) => DemoOutgoingSource.file(path),
    (_, AttachSource$Blob(), _) => null,
  };

  // The picture form of a document of [facts]' type (its MIME type, else its
  // name's extension); null for one that is no picture.
  static MediaForm? _pictureFormOf(AttachFacts facts) =>
      switch (IntakeKind.classify(mimeType: facts.mimeType, name: facts.name)) {
        IntakeKind.photo => MediaForm.still,
        IntakeKind.video => MediaForm.video,
        IntakeKind.animation => MediaForm.animatedImage,
        IntakeKind.audio || IntakeKind.file => null,
      };

  /// Retries the failed message [clientMessageId]. A message whose source
  /// was lost (a web reload over the copy limit) asks the user for the file
  /// of each item that failed through [askForSource] (the one [attach] took
  /// unless given) first; null when the user gave none, and nothing is
  /// retried.
  ///
  /// An edited photo whose file is gone is not asked for: it is made again
  /// from its edit and its original ([DemoOutbox.sentEdits]). Only when that
  /// cannot be is another photo asked for, the user told that the edit is
  /// lost ([LostSource.edit]).
  ///
  /// Nor is a video with an edit (or a photo made into one): its job makes it
  /// again from its original, and where that is gone the message stays failed
  /// ([attach]'s `onEditLost`). What it was picked as shows what the edit was
  /// made to hide.
  ///
  /// Guarded against a burst: while a retry of the message is under way
  /// (asking for a file, say), another one is dropped
  /// ([OutgoingRetryOutcome.dropped]); the outbox drops a repeat of an
  /// accepted retry as well. A retry the outbox accepts announces the
  /// send's start again.
  Future<OutgoingRetryOutcome?> retry(
    ClientMessageId clientMessageId, {
    AskForLostSource? askForSource,
  }) async {
    if (!_$retrying.add(clientMessageId)) return OutgoingRetryOutcome.dropped;
    try {
      final message = _outbox.byClientMessageId(chatId, clientMessageId);
      final sources = <MediaItemId, SourceBytes>{};
      if ((message?.status, askForSource ?? _askForSource) case (
        OutgoingStatus$Failed(failure: OutgoingFailure$SourceLost()),
        final ask?,
      )) {
        final failed = await _failedItemsOf(message!);
        final made = _madeItemsOf(message);
        final edited = _editedPhotosOf(message);
        for (final item in message.items) {
          if (made.contains(item.id)) continue;
          if (failed.isNotEmpty && !failed.contains('${item.id}')) continue;
          if (edited[item.id] case final file?) {
            final (remade, source) = await _editedSource(item.id, file, ask);
            if (remade == AttachEditRemake.lost) return null;
            if (source != null) sources[item.id] = source;
            continue;
          }
          final bytes = await ask(item.id, LostSource.file);
          if (bytes == null) return null;
          sources[item.id] = bytes;
        }
      }
      final outcome = _outbox.retry(chatId, clientMessageId, sources: sources);
      if (outcome == OutgoingRetryOutcome.retried) {
        _announce?.call(DemoOutgoingStrings.sending);
      }
      return outcome;
    } finally {
      _$retrying.remove(clientMessageId);
    }
  }

  // The ids of the items of [message] that failed; none when its job does not
  // say.
  Future<Set<String>> _failedItemsOf(OutgoingMessage message) async {
    final ids = {for (final item in message.items) '${item.id}'};
    final jobs = await _owner._transfers
        .watchJobs(const PublishJobFilter(publisher: ChatOutbox.publisherId))
        .first;
    return {
      for (final job in jobs)
        for (final item in job.items)
          if (item.state is PublishItemState$Failed &&
              ids.contains(item.itemId))
            item.itemId,
    };
  }

  // The items of [message] whose job makes their file with an edit.
  static Set<MediaItemId> _madeItemsOf(OutgoingMessage message) {
    final made = {
      for (final item
          in const DemoOutgoingPayloadCodec().decode(message.payload).items)
        if (item.isMade || item.source is DemoOutgoingSource$Edited)
          DemoOutbox.localKeyOf(item.mediaKey),
    };
    return {
      for (final item in message.items)
        if (made.contains(item.localKey)) item.id,
    };
  }

  // The preparation's codes for an edit that another try cannot apply either:
  // its original, a file of it or the edit itself is gone.
  static const Set<String> _lostEditCodes = {
    'sourceLost',
    'unavailable',
    'unreadable',
    PreparationFailed.unsupportedEdits,
    PreparationFailed.missingFile,
    PreparationFailed.damagedFile,
  };

  // Tells the user when [message] failed for an edit that is lost.
  Future<void> _tellLostEdit(OutgoingMessage message) async {
    final Set<MediaItemId> made;
    try {
      made = _madeItemsOf(message);
    } on FormatException {
      return;
    }
    if (made.isEmpty) return;
    final ids = {for (final id in made) '$id'};
    final jobs = await _owner._transfers
        .watchJobs(const PublishJobFilter(publisher: ChatOutbox.publisherId))
        .first;
    final isLost = jobs
        .expand((job) => job.items)
        .any(
          (item) => switch (item.state) {
            PublishItemState$Failed(
              stage: PublishStage.prepare,
              :final reason,
            ) =>
              ids.contains(item.itemId) && _lostEditCodes.contains(reason.code),
            _ => false,
          },
        );
    if (isLost) _onEditLost?.call();
  }

  // The rendered file of each edited photo of [message].
  Map<MediaItemId, RecipeAssetId> _editedPhotosOf(OutgoingMessage message) {
    if (_owner.sentEdits == null) return const {};
    final facts = {
      for (final item
          in const DemoOutgoingPayloadCodec().decode(message.payload).items)
        DemoOutbox.localKeyOf(item.mediaKey): item.source,
    };
    return {
      for (final item in message.items)
        if (facts[item.localKey] case DemoOutgoingSource$Key(
          :final editedFile?,
        ))
          item.id: editedFile,
    };
  }

  // What an edited photo goes out from: its file, made again when it is gone.
  // One that is lost is a photo the user picked knowing that, in the file's
  // place; it stays lost when they picked none. Without a source it could not
  // be made this time, and its job tries again.
  Future<(AttachEditRemake, SourceBytes?)> _editedSource(
    MediaItemId item,
    RecipeAssetId file,
    AskForLostSource ask,
  ) async {
    final edits = _owner.sentEdits!;
    var remade = await edits.make(file);
    var lost = LostSource.edit;
    while (remade == AttachEditRemake.lost) {
      final picked = await ask(item, lost);
      if (picked == null) return (AttachEditRemake.lost, null);
      if (await edits.replace(file, await picked.read())) {
        remade = AttachEditRemake.made;
      }
      lost = LostSource.notAPhoto;
    }
    final path = edits.pathOf(file);
    if (remade != AttachEditRemake.made || path == null) return (remade, null);
    return (remade, SourceBytes.file(path, size: await $localFileSize(path)));
  }

  /// [retry] of the outgoing message whose row is at [id]; null for a row
  /// that is not one.
  Future<OutgoingRetryOutcome?> retryAt(int id) async =>
      switch (_outgoingAt(id)) {
        final clientMessageId? => retry(clientMessageId),
        null => null,
      };

  /// Deletes the outgoing message whose row is at [id] (its menu's
  /// Delete): its job is cancelled and its row leaves the chat. Null for a
  /// row that is not one; the outbox drops a repeat
  /// ([OutgoingCancelOutcome.dropped]).
  OutgoingCancelOutcome? deleteAt(int id) => switch (_outgoingAt(id)) {
    final clientMessageId? => _outbox.delete(chatId, clientMessageId),
    null => null,
  };

  /// Deletes the messages at [ids] (the selection's Delete, a message
  /// menu's) for everyone: each row leaves the chat at once.
  ///
  /// | The message | Effect |
  /// | --- | --- |
  /// | on its way (sending, uploading, failed) | its send is cancelled ([deleteAt]); a copy the server stores all the same, its answer having been out, is deleted through the action log |
  /// | sent, or the server's | a pending delete in the action log: sent when the server can be reached, kept across a restart (the row stays hidden), dropped silently if refused |
  /// | under a pending edit | the edit is cancelled first, never sent |
  void deleteMessages(Iterable<int> ids) {
    final gone = <int>[];
    for (final id in ids) {
      final target = _targetOf(id);
      // A pending edit of a message deleted goes with it, never to the
      // server.
      if (_owner.edits.isPending(chatId, target)) cancelEditAt(id);
      final delete = ChatAction.delete(target, forEveryone: true);
      switch (deleteAt(id)) {
        case OutgoingCancelOutcome.cancelled ||
            OutgoingCancelOutcome.dropped ||
            OutgoingCancelOutcome.itemDropped:
          // Its send is cancelled: the outbox takes its row out, and tells
          // of a copy the server stored all the same.
          break;
        case OutgoingCancelOutcome.tooLate ||
            OutgoingCancelOutcome.unknown ||
            null:
          _owner.actions.put(chatId, delete);
          gone.add(id);
      }
    }
    if (gone.isEmpty) return;
    _source.removeMessages(gone, reason: 'demo-delete');
  }

  /// Puts the chat's read mark at [upTo], a server message id: the action
  /// log holds a burst for a moment and sends the highest, once the server
  /// can be reached, after a restart too.
  void markRead(int upTo) {
    if (upTo > _$ownReadMark) _$ownReadMark = upTo;
    _owner.actions.put(chatId, ChatAction.readMark(upTo));
  }

  /// The server id of the newest message at or below the row [id] that the
  /// server stores: a row still sending or failed is skipped, as it is not
  /// the server's yet. What a read mark at [id] names on the server.
  int serverReadMarkAt(int id) {
    var probe = id;
    while (probe > 0 && (isSendingAt(probe) || isFailedAt(probe))) {
      probe--;
    }
    return serverIdOf(probe);
  }

  /// The highest read mark of the chat the server has not confirmed yet,
  /// or null: what the chat counts as read over the server's older mark.
  int? get pendingReadMark => _owner.actions.readMarkOf(chatId);

  /// Sends the chat's held actions (a read mark in its delay) now: the
  /// screen leaves the chat.
  void flushActions() => _owner.actions.flush(chatId);

  /// [id], or the nearest older id when the message at [id] is one the
  /// chat does not hold and the server keeps deleted: where a reading
  /// position saved on a message since deleted lands, before any row of
  /// the chat is loaded.
  int keptAtOrBefore(int id) {
    if (_$backend != null) return id;
    final source = _source;
    final changes = _owner.server.historyChanges('$chatId');
    final oldest = source.oldestKnownId ?? 0;
    var probe = id;
    while (probe > oldest &&
        source.getMessage(probe) == null &&
        changes.isDeleted(serverIdOf(probe))) {
      probe--;
    }
    return probe;
  }

  // Drops the id maps of the messages at [ids]; whether any was mapped.
  bool _forget(List<int> ids) {
    var mapped = false;
    for (final id in ids) {
      _$sentClientIds.remove(id);
      if (_$serverIds.remove(id) case final serverId?) {
        _$localIds.remove(serverId);
        mapped = true;
      }
    }
    return mapped;
  }

  /// Keeps the files of the app's messages; see [DemoOutbox.holdFiles].
  VoidCallback holdFiles() => _owner.holdFiles();

  /// Calls [release] once neither a send of this chat nor an edit of the
  /// message at [edited] is on its way: for a file they are prepared from.
  void releaseWhenSettled(VoidCallback release, {int? edited}) {
    final target = edited == null ? null : _targetOf(edited);
    final sending = sendInFlight;
    final changes = Listenable.merge([sending, _$statusRevision]);
    void look() {
      if (sending.value ||
          (target != null && _owner.edits.isPending(chatId, target))) {
        return;
      }
      changes.removeListener(look);
      release();
    }

    changes.addListener(look);
    look();
  }

  /// Whether this chat's messages take new media ([replaceMedia]): the
  /// backend stores text alone.
  bool get takesMedia => _$backend == null;

  /// Edits the message at [id]: its text becomes [body]; its media and
  /// payload stay. The row shows the edit at once, marked edited, with the
  /// clock until the server applies it ([isEditPendingAt]); the edit is the
  /// outbox's pending edit, which outlives the app and goes again until
  /// the server answers. A refusal takes the row back to its text before
  /// and tells the user ([attach]'s `onEditRejected`).
  ///
  /// The items named by [spoilers] go behind a spoiler, or come from behind
  /// it, with the same edit.
  ///
  /// A message that is not sent yet (sending, uploading or failed) is not
  /// edited: nothing happens.
  void edit(int id, String body, {Map<MediaItemId, bool> spoilers = const {}}) {
    if (isSendingAt(id) || isFailedAt(id)) return;
    if (_source.getMessage(id) case final UserChatMessage message) {
      _owner.edits.edit(
        chatId,
        _targetOf(id),
        edit: DemoMessageEdit(
          body: body,
          editedAt: DateTime.now().toUtc(),
          media: [
            for (final item in _mediaUnderEdit(id, message))
              switch (spoilers[item.shown.id]) {
                final spoiler? => item.withSpoiler(spoiler: spoiler),
                null => item,
              },
          ],
        ),
        base: _contentOf(message),
      );
      _showPendingEditAt(id);
    }
  }

  /// Puts [item] in the message at [id], in the place of its item
  /// [replacing], and [body] as its text (its own unless given): one edit,
  /// which prepares and uploads the item and is applied as one. The row shows
  /// the new media at once, with its upload's progress, and the clock; a
  /// failed upload, a refusal or Cancel editing brings back the version
  /// before. The date and the place in the album stay.
  ///
  /// The bytes come from [prepared], or from [source] (prepared in the
  /// edit's own job), as an item of [sendPlanned]'s. [replacing] may be left
  /// out for a message with one item, and is for one without any, which gets
  /// its first.
  ///
  /// Null, and nothing changes, when the message cannot take the edit: it is
  /// not sent yet, the item to replace is gone, the chat's limits refuse the
  /// new one (the chat's denial feedback says so), or the chat is the
  /// backend's, which stores text alone. Whether the user may edit at all is
  /// asked before, by the edit policy.
  PendingEditOutcome? replaceMedia(
    int id,
    AttachItem item, {
    MediaItemId? replacing,
    String? body,
    PreparedMedia? prepared,
    PublishSource? source,
    SendForm form = SendForm.media,
  }) {
    if (_$backend != null || isSendingAt(id) || isFailedAt(id)) return null;
    final message = switch (_source.getMessage(id)) {
      final UserChatMessage message => message,
      _ => null,
    };
    if (message == null) return null;
    final place = switch ((replacing, message.media)) {
      (final replacing?, final media)
          when media.any((item) => item.id == replacing) =>
        replacing,
      (_?, _) => null,
      (null, []) => MediaItemId('edit:${_owner.media.mint().encoded}'),
      (null, [final only]) => only.id,
      (null, _) => throw ArgumentError.notNull('replacing'),
    };
    if (place == null || !_outbox.acceptsEditItem(chatId, item, form: form)) {
      return null;
    }
    final files = {item.id: ?prepared};
    final (send: _, :minted, :items) = _stage(
      PlannedSend.single(item, form: form),
      files,
    );
    final facts = items.single.withSpoiler(
      spoiler: item.spoiler && form == SendForm.media,
    );
    if (facts.mediaDescriptor case final descriptor?) {
      // Kept for the server's copy of the message.
      unawaited(_owner.media.readPreview(descriptor));
    }
    final sent = _owner._itemOf(
      item,
      form,
      prepared: files,
      sources: {item.id: ?source},
      minted: minted,
    );
    final brought = DemoEditItem(
      shown: facts.toMediaItem(id: place, localKey: sent.localKey),
      outgoing: facts,
      upload: DemoEditUpload(sent.source, fingerprint: sent.fingerprint),
    );
    final before = _mediaUnderEdit(id, message);
    final edit = DemoMessageEdit(
      body: body ?? message.content,
      editedAt: DateTime.now().toUtc(),
      media: [
        for (final item in before) item.shown.id == place ? brought : item,
        if (!before.any((item) => item.shown.id == place)) brought,
      ],
    );
    final outcome = _owner.edits.edit(
      chatId,
      _targetOf(id),
      edit: edit,
      base: _contentOf(message),
      // Every item the server has not confirmed: one an edit still on its
      // way brought goes with this one, which takes that edit's place.
      items: {
        for (final item in edit.uploads)
          if ((item.outgoing, item.upload) case (
            final outgoing?,
            final upload?,
          ))
            item.shown.id: OutgoingSendItem(
              localKey: DemoOutbox.localKeyOf(outgoing.mediaKey),
              mediaKey: outgoing.mediaKey,
              source: upload.source,
              fingerprint: upload.fingerprint,
              fileName: outgoing.fileName,
            ),
      },
    );
    if (_owner.edits.isPending(chatId, _targetOf(id))) {
      unawaited(_owner.sentEdits?.keep(item));
    }
    _showPendingEditAt(id);
    return outcome;
  }

  // The media the row at [id] shows now, with what a pending edit of it
  // still has to bring.
  List<DemoEditItem> _mediaUnderEdit(int id, UserChatMessage message) {
    final pending = _owner.edits.pendingOf(chatId, _targetOf(id))?.edit.media;
    final byId = {
      for (final item in pending ?? _contentOf(message).media!)
        item.shown.id: item,
    };
    return [
      for (final item in message.media)
        byId[item.id] ?? DemoEditItem(shown: item),
    ];
  }

  void _showPendingEditAt(int id) {
    if (_owner.edits.pendingOf(chatId, _targetOf(id)) case final pending?) {
      _showPending(id, pending);
    }
    _$statusRevision.value++;
  }

  /// Whether the message at [id] has an edit the server has not applied
  /// yet: its menu offers Cancel editing, and its pill shows the clock.
  bool isEditPendingAt(int id) =>
      _$source?.getMessage(id) != null &&
      _owner.edits.isPending(chatId, _targetOf(id));

  /// Cancels the pending edit of the message at [id] (Cancel editing): the
  /// row goes back to its version before the edit, at once or, with the
  /// edit's request out, once the server answers it.
  PendingEditCancelOutcome cancelEditAt(int id) =>
      _owner.edits.cancel(chatId, _targetOf(id));

  /// The message at [id] as an edit names it: by the client message id it
  /// was sent under when the user sent it (on its way or not), else by its
  /// server id.
  EditTarget _targetOf(int id) => switch (clientMessageIdAt(id)) {
    final clientMessageId? => EditTarget.outgoing(clientMessageId),
    null => EditTarget.sent(serverIdOf(id)),
  };

  /// The local id of the row [target] names, or null when the chat shows it
  /// nowhere.
  int? _rowIdOf(EditTarget target) => switch (target) {
    EditTarget$Sent(:final serverMessageId) =>
      _$localIds[serverMessageId] ?? serverMessageId,
    EditTarget$Outgoing(:final clientMessageId) =>
      _$sentClientIds.entries
              .where((entry) => entry.value == clientMessageId)
              .firstOrNull
              ?.key ??
          _outbox.byClientMessageId(chatId, clientMessageId)?.position,
  };

  /// [message] as the server holds it: an edit's base.
  DemoMessageEdit _contentOf(UserChatMessage message) {
    final stored = switch (_$backend) {
      null => _owner._storedMediaOf(chatId, serverIdOf(message.id)),
      _ => const <String, Map<String, Object?>>{},
    };
    return DemoMessageEdit(
      body: message.content,
      editedAt: message.updatedAt == message.createdAt
          ? null
          : message.updatedAt.toUtc(),
      media: [
        for (final item in message.media)
          DemoEditItem(
            shown: item,
            outgoing: switch (stored['${item.id}']) {
              final stored? => DemoOutbox._storedItem(stored),
              null => null,
            },
          ),
      ],
    );
  }

  /// Shows [content] in the row at [id], when the chat holds it and it
  /// shows something else; an outgoing row stays the outbox's. [media] is
  /// what [content] makes of the row's.
  void _showEdit(
    int id,
    DemoMessageEdit content,
    List<MediaItem> Function(List<MediaItem> row) media,
  ) {
    if (_$source case final source?) {
      if (source.getMessage(id) case final UserChatMessage row) {
        _showOver(source, row, content, media(row.media));
      }
    }
  }

  // An edit on its way over the row at [id]; one that brings no media leaves
  // the media the row has, but for its spoilers.
  void _showPending(int id, PendingEdit<DemoMessageEdit> pending) => _showEdit(
    id,
    pending.edit,
    (row) => pending.edit.uploads.isEmpty
        ? pending.edit.spoilersOver(row, base: pending.base)
        : pending.edit.mediaOver(row, base: pending.base),
  );

  void _showOver(
    ChatDataSource source,
    UserChatMessage row,
    DemoMessageEdit content,
    List<MediaItem> media,
  ) {
    final updatedAt = content.editedAt?.toLocal() ?? row.createdAt;
    if (row.content == content.body &&
        row.updatedAt == updatedAt &&
        listEquals(row.media, media)) {
      return;
    }
    final edited = UserChatMessage(
      id: row.id,
      sender: row.sender,
      createdAt: row.createdAt,
      updatedAt: updatedAt,
      content: content.body,
      isProtected: row.isProtected,
      media: media,
      payload: row.payload,
    );
    if (_$identities[row] case final clientMessageId?) {
      _$identities[edited] = clientMessageId;
    }
    source.updateMessage(edited, reason: 'demo-edit');
  }

  /// Each pending edit over the row it names, wherever the chat holds the
  /// row again with the server's text: a restart, a refetch, the confirm
  /// of a send.
  void _showPendingEdits() {
    for (final pending in _owner.edits.pendingIn(chatId)) {
      if (_rowIdOf(pending.target) case final id?) _showPending(id, pending);
    }
  }

  bool _$editsScheduled = false;

  // A data change may be a fetch that brought a row back with the server's
  // text: the pending edits show again, once the change is through.
  void _onData() {
    if (_$editsScheduled ||
        (_owner.edits.pendingIn(chatId).isEmpty && _pendingDeletes.isEmpty)) {
      return;
    }
    _$editsScheduled = true;
    scheduleMicrotask(() {
      _$editsScheduled = false;
      if (_$source != null) {
        _showPendingEdits();
        _hidePendingDeletes();
      }
    });
  }

  /// The messages a pending delete names.
  List<EditTarget> get _pendingDeletes => [
    for (final pending in _owner.actions.pendingIn(chatId))
      if (pending.action case ChatAction$Delete(:final message)) message,
  ];

  /// Each row a pending delete names, wherever the chat holds it again (a
  /// restart, a refetch): taken out, as the user left it.
  void _hidePendingDeletes() {
    final source = _$source;
    if (source == null) return;
    final ids = [
      for (final target in _pendingDeletes) ?_rowIdOf(target),
    ].where((id) => source.getMessage(id) != null).toList();
    if (ids.isNotEmpty) source.removeMessages(ids, reason: 'demo-delete');
  }

  bool _$followsEdits = false;

  // The chat's pending edits read back (after a restart), shown, and
  // followed over the rows the source loads from now on.
  Future<void> _restoreEdits() async {
    await (
      _owner.edits.pendingFor(chatId),
      _owner.actions.pendingFor(chatId),
    ).wait;
    if (!_$followsEdits) {
      _$followsEdits = true;
      _source.addDataListener(_onData);
    }
    // The media the edits bring is known to the pipeline again.
    for (final pending in _owner.edits.pendingIn(chatId)) {
      for (final item in pending.edit.uploads) {
        if (item.outgoing case final outgoing?) _owner._known(outgoing);
      }
    }
    _showPendingEdits();
    _hidePendingDeletes();
    _$statusRevision.value++;
  }

  // How a pending action ended: a delete the server applied forgets its
  // row's ids; a refusal is dropped silently (the row stays gone until
  // the chat reads the message again).
  void _onActionSettled(ActionSettlement settlement) {
    switch (settlement) {
      case ActionSettlement$Applied(
        pending: PendingAction(action: ChatAction$Delete(:final message)),
      ):
        final id = _rowIdOf(message);
        if (id == null) return;
        // A send that landed while its cancel waited: its row leaves now.
        if (_$source?.getMessage(id) != null) {
          _$source?.removeMessages([id], reason: 'demo-delete');
        }
        if (_$backend == null && _forget([id])) _persistIds();
      case ActionSettlement$Applied() ||
          ActionSettlement$Rejected() ||
          ActionSettlement$Dropped():
        break;
    }
  }

  // How a pending edit ended: the row shows the edit, or its version before.
  void _onEditSettled(EditSettlement<DemoMessageEdit> settlement) {
    final id = _rowIdOf(settlement.pending.target);
    switch (settlement) {
      case EditSettlement$Applied(:final pending):
        if (id != null) {
          _showEdit(
            id,
            pending.edit,
            (row) => pending.edit.mediaOver(row, base: pending.base),
          );
          // Confirmed now: the message cache may keep it.
          if (_$source case final CachedChatHistory cached) {
            cached.rememberMessages([?cached.getMessage(id)]);
          }
        }
      case EditSettlement$Rejected(:final pending):
        if (id != null) {
          _showEdit(id, pending.base, pending.base.mediaOver);
        }
        _onEditRejected?.call();
      case EditSettlement$Cancelled(:final pending):
        if (id != null) {
          _showEdit(id, pending.base, pending.base.mediaOver);
        }
      case EditSettlement$Dropped():
        break;
    }
    _$statusRevision.value++;
  }

  /// Takes [item] out of the album at [id]; its other items and its
  /// caption stay, and a message left with nothing is deleted
  /// ([deleteMessages]). A confirmed message's change is the server's to
  /// keep. An edit on its way that brings the item is cancelled first.
  void removeItem(int id, MediaItemId item) {
    final pending = _owner.edits.pendingOf(chatId, _targetOf(id));
    if (pending?.edit.uploads.any((brought) => brought.shown.id == item) ??
        false) {
      cancelEditAt(id);
    }
    if (_source.getMessage(id) case final UserChatMessage message) {
      final rest = [
        for (final kept in message.media)
          if (kept.id != item) kept,
      ];
      if (rest.isEmpty) {
        deleteMessages([id]);
        return;
      }
      if (_outgoingAt(id) == null && _$backend == null) {
        _owner.server.editMessage(
          chatId,
          serverIdOf(id),
          removedItems: {'$item'},
        );
      }
      _source.updateMessage(
        UserChatMessage.preParsed(
          id: message.id,
          sender: message.sender,
          createdAt: message.createdAt,
          updatedAt: DateTime.now(),
          body: message.body,
          isProtected: message.isProtected,
          media: rest,
          payload: message.payload,
        ),
        reason: 'demo-delete-item',
      );
    }
  }

  /// Whether the row at [id] is an outgoing message that failed: its menu
  /// is Retry and Delete.
  bool isFailedAt(int id) => switch (_outboxStatusAt(id)) {
    OutgoingStatus$Failed() => true,
    _ => false,
  };

  /// Whether the row at [id] is an outgoing message on its way (preparing,
  /// uploading or publishing): the options of one of its items offer only
  /// Cancel sending.
  ///
  /// A sent message under a pending edit is not: it shows the clock
  /// ([deliveryOf]), but its menu cancels the edit, never the send.
  bool isSendingAt(int id) => switch (_outboxStatusAt(id)) {
    OutgoingStatus$Preparing() ||
    OutgoingStatus$Uploading() ||
    OutgoingStatus$Publishing() => true,
    _ => false,
  };

  /// The outbox's status of the row at [id]: an outgoing row's, a sent one
  /// for any other row the chat holds; null for a row it does not hold.
  OutgoingStatus? _outboxStatusAt(int id) => switch (_$source?.getMessage(id)) {
    final row? => switch (_$identities[row]) {
      // A row the outbox placed and has not reported on yet is on its
      // way.
      final clientMessageId? =>
        _$statuses[clientMessageId] ?? const OutgoingStatus.preparing(),
      null => const OutgoingStatus.sent(),
    },
    null => null,
  };

  /// Cancels item [item] of the outgoing message whose row is at [id] (the
  /// Cancel sending of the item's options), as `ChatOutbox.cancelItem`
  /// does: the item drops and the rest send, or the message is cancelled
  /// when it was its only content. Null for a row that is not one.
  OutgoingCancelOutcome? cancelItemAt(int id, MediaItemId item) =>
      switch (_outgoingAt(id)) {
        final clientMessageId? => _outbox.cancelItem(
          chatId,
          clientMessageId,
          item,
        ),
        null => null,
      };

  /// What the time pill of the user's own message at [id] shows, whatever
  /// kind of message it is (`DeliveryMark.of` for the chat's [attach]ed
  /// kind); null for a row the chat does not hold, or a mark of none.
  ///
  /// A message on its way or failed reads the outbox's status; one the
  /// outbox no longer holds is sent. Whether it is read is the server's:
  /// once the chat's peers read up to it.
  DemoDelivery? deliveryOf(int id) {
    final status = _outboxStatusAt(id);
    if (status == null) return null;
    // The others' read point: account sync's receipts for a chat on it
    // (the backend's chat numbers its rows as the server does), else the
    // in-process server's; the backend without account sync tells none.
    final isRead = switch ((_owner._$receipts, _$backend)) {
      (final receipts?, _?) => receipts.isRead(chatId, id),
      (final receipts?, null) when _$stopSync != null => receipts.isRead(
        chatId,
        serverIdOf(id),
      ),
      (_, _?) => false,
      _ => (_owner.server.readUpTo(chatId).value ?? -1) >= serverIdOf(id),
    };
    return DemoDelivery.of(
      DeliveryMark.of(
        status,
        chat: _$delivery,
        isRead: isRead,
        editPending: _owner.edits.isPending(chatId, _targetOf(id)),
      ),
    );
  }

  /// The kind of chat the marks follow, as [attach] was told.
  DeliveryChat _$delivery = DeliveryChat.group;

  /// Notifies when what [deliveryOf] answers may have changed: an outgoing
  /// message's status, or how far the chat's peers have read. A status
  /// change need not move the row, so the pill cannot wait for one.
  Listenable get deliveryChanges => _$deliveryChanges ?? _$statusRevision;

  /// How the outgoing row at [id] appears, asked once as the row is first
  /// built ([ChatOutbox.appearanceOf]): null for a row that is not a fresh
  /// outgoing one, which the outbox is not asked about.
  ///
  /// Whether the list was at its bottom is read as it was when the message
  /// was sent, when [attach] took a reader; else [atBottom], as the row is
  /// built. A row the list builds only once it scrolled to it may already
  /// be sent: it is found by the client message id it had. [policy] is the
  /// app platform's at the row ([DemoOutgoingMotion.appearanceOf]: the
  /// web's by the window and input as they are now), the outbox's own
  /// unless given.
  OutgoingAppearance? appearanceAt(
    int id, {
    required bool atBottom,
    required bool reduceMotion,
    OutgoingAppearancePolicy? policy,
  }) => switch (clientMessageIdAt(id)) {
    final clientMessageId? => _outbox.appearanceOf(
      chatId,
      clientMessageId,
      atBottom: _$atBottomAtSend.remove(clientMessageId) ?? atBottom,
      reduceMotion: reduceMotion,
      policy: policy,
    ),
    null => null,
  };

  /// The client message id of the outgoing row at [id], or null.
  ClientMessageId? _outgoingAt(int id) => switch (_$source?.getMessage(id)) {
    final row? => _$identities[row],
    null => null,
  };

  /// The client message id of the row at [id]: an outgoing row's, or a
  /// sent one's; null for any other message.
  ClientMessageId? clientMessageIdAt(int id) =>
      switch (_$source?.getMessage(id)) {
        final message? => _$identities[message] ?? _$sentClientIds[id],
        null => null,
      };

  // --- The outbox's hooks ---------------------------------------------------

  UserChatMessage _rowOf(OutgoingMessage message, DemoOutgoingPayload payload) {
    // The time it was stamped with, raised to a message the server stored
    // since; a payload of an earlier build has none, and shows now.
    final at = _owner.clock
        .shown(chatId, payload.sentAt ?? DateTime.now())
        .toLocal();
    final row = UserChatMessage(
      id: message.position,
      sender: payload.sender,
      createdAt: at,
      updatedAt: at,
      content: payload.body,
      payload: payload.extras,
      media: _mediaOf(message, payload),
    );
    _$identities[row] = message.clientMessageId;
    return row;
  }

  // The message's items as the row shows them: each one the outbox still
  // holds, by its id and local key, with what the payload says it is. A
  // restored message's sources are known again here.
  List<MediaItem> _mediaOf(
    OutgoingMessage message,
    DemoOutgoingPayload payload,
  ) {
    final media = _owner.media;
    for (final fact in payload.items) {
      if (fact.source case final source?) {
        media.know(
          fact.mediaKey,
          source,
          descriptor: fact.mediaDescriptor,
          isMade: fact.isMade,
        );
      }
    }
    final facts = {for (final item in payload.items) item.mediaKey: item};
    return [
      for (final item in message.items)
        if (facts[item.localKey.mediaKey] case final fact?)
          fact.toMediaItem(id: item.id, localKey: item.localKey),
    ];
  }

  // A payload the codec cannot read: a row in the tail the user can still
  // delete, with nothing of the message to show.
  IChatMessage _undecodableRow(OutgoingMessage message) {
    final now = DateTime.now();
    final row = UserChatMessage(
      id: message.position,
      sender: _owner.sender,
      createdAt: now,
      updatedAt: now,
      content: '…',
    );
    _$identities[row] = message.clientMessageId;
    return row;
  }

  void _onSent(OutgoingSent<DemoOutgoingPayload> sent) {
    _$sentClientIds[sent.position] = sent.clientMessageId;
    if (sent.serverMessageId case final serverId?) {
      _mapIds(serverId: serverId, localId: sent.position);
    }
    final payload = sent.payloadAsStored ?? sent.payload;
    final source = _source;
    final previous = switch (sent.rowAt) {
      final at? => source.getMessage(at),
      null => null,
    };
    // The confirmed row takes the date the server stored it at (a row
    // stamped before midnight and stored after it moves under the next
    // day), else the time it was stamped with. Sending is not editing: its
    // update time is that date, so it does not read as edited.
    final sentAt = _owner.clock
        .confirm(
          chatId,
          stamped: sent.payload.sentAt ?? previous?.createdAt ?? DateTime.now(),
          serverDate: sent.serverDate,
        )
        .toLocal();
    final confirmed = UserChatMessage(
      id: sent.position,
      sender: payload.sender,
      createdAt: sentAt,
      updatedAt: sentAt,
      content: payload.body,
      payload: payload.extras,
      // The server answers no server keys in the demo: the row keeps what
      // it showed, under the local keys its pictures are cached under (the
      // stored copy names the same keys, for the history after a restart).
      media: switch (previous) {
        final UserChatMessage row => row.media,
        _ => const [],
      },
    );
    switch (sent.rowAt) {
      case _?:
        source.updateMessage(confirmed, reason: 'outbox-sent');
      // The row left the tail, since it could not sit at the server's id: a
      // peer's message delivered while the send was out took the tail past
      // it (the move left the id's slot unloaded), or a replay at an id the
      // chat reaches next. The message was on screen already, so the reader
      // is not pulled down to it.
      case null
          when sent.position <= source.nextInsertId &&
              source.getMessage(sent.position) == null:
        source.insertMessage(
          confirmed,
          reason: 'outbox-sent',
          followSelf: false,
        );
      // A fetch brought it already, or the chat does not reach its id yet:
      // the history places it.
      case null:
        break;
    }
    _raisePendingAfter(sent.position, sentAt);
    // An edit made while it was on its way shows over the text it was
    // sent with.
    _showPendingEdits();
  }

  /// The outgoing rows after [position] still dated before [at], the date
  /// the server stored the message there: each shows [at] instead, so no
  /// pending row reads older than a confirmed one above it.
  void _raisePendingAfter(int position, DateTime at) {
    final source = _source;
    final raised = <IChatMessage>[];
    for (var id = position + 1; id < source.nextInsertId; id++) {
      if (source.getMessage(id) case final UserChatMessage row
          when row.createdAt.isBefore(at)) {
        final identity = _$identities[row];
        if (identity == null) continue;
        final moved = UserChatMessage.preParsed(
          id: row.id,
          sender: row.sender,
          createdAt: at,
          updatedAt: at,
          body: row.body,
          payload: row.payload,
          isProtected: row.isProtected,
          media: row.media,
        );
        _$identities[moved] = identity;
        raised.add(moved);
      }
    }
    if (raised.isNotEmpty) {
      source.updateMessages(raised, reason: 'outbox-raised');
    }
  }

  // The end of a send is announced: sent, or not sent.
  void _onStatusChanged(OutgoingMessage message) {
    final before = _$statuses[message.clientMessageId];
    _$statuses[message.clientMessageId] = message.status;
    _$statusRevision.value++;
    switch (message.status) {
      case OutgoingStatus$Sent():
        _announce?.call(DemoOutgoingStrings.sent);
      case OutgoingStatus$Failed():
        _announce?.call(DemoOutgoingStrings.notSent);
        // One that a restart read back failed was told of then.
        if (before != null && before is! OutgoingStatus$Failed) {
          unawaited(_tellLostEdit(message));
        }
      case OutgoingStatus$Preparing() ||
          OutgoingStatus$Uploading() ||
          OutgoingStatus$Publishing() ||
          OutgoingStatus$Cancelled():
        break;
    }
  }

  // An item left a message that goes on (its cross, or the status
  // control's cancel through the engine): the row shows the rest. The new
  // row object is the same outgoing message's.
  void _onItemDropped(OutgoingItemDropped dropped) {
    final source = _$source;
    final message = dropped.message;
    if (source?.getMessage(message.position) case final UserChatMessage row?) {
      final updated = UserChatMessage.preParsed(
        id: row.id,
        sender: row.sender,
        createdAt: row.createdAt,
        updatedAt: row.updatedAt,
        body: row.body,
        payload: row.payload,
        isProtected: row.isProtected,
        media: [
          for (final item in row.media)
            if (item.id != dropped.item.id) item,
        ],
      );
      _$identities[updated] = message.clientMessageId;
      source!.updateMessage(updated, reason: 'outbox-item-dropped');
    }
  }

  // A message cancelled while its send's answer was out, which the server
  // stored all the same: the user cancelled it, so the copy is deleted for
  // everyone and kept out of the chat while the delete is on its way (its
  // delivery may come first).
  void _onStoredAfterCancel(OutgoingStoredAfterCancel stored) {
    final serverMessageId = stored.serverMessageId;
    if (serverMessageId == null) return;
    _owner.actions.put(
      chatId,
      ChatAction.delete(EditTarget.sent(serverMessageId), forEveryone: true),
    );
    _hidePendingDeletes();
  }

  void _onCancelled(OutgoingCancelled cancelled) {
    _$statuses.remove(cancelled.message.clientMessageId);
    _$statusRevision.value++;
    if (cancelled.rowRemoved) return;
    _$source?.removeMessages([cancelled.message.position]);
  }

  // --- The server's deliveries -----------------------------------------------

  void _onDelivery(DemoServerMessage message) {
    final source = _$source;
    if (source == null) return;
    // The echo of the user's own message: the outgoing row is its one row.
    if (message.clientMessageId case final clientMessageId?
        when _outbox.byClientMessageId(
              chatId,
              ClientMessageId(clientMessageId),
            ) !=
            null) {
      return;
    }
    // Placed already.
    if (_$localIds.containsKey(message.id)) return;
    // Deleted by the user, the delete on its way: a cancelled send the
    // server stored all the same, say.
    if (_pendingDeletes.contains(EditTarget.sent(message.id))) return;
    _place(message);
  }

  // --- Account sync ----------------------------------------------------------

  // One committed write of the chat from account sync. The messages are
  // read from the in-process server by id: the demo's rows are mapped from
  // the server's (local ids), and the server is the one place that maps
  // them, as the history restored on the first open is read from it too.
  void _onSync(SyncChatChanges changes) {
    final source = _$source;
    if (source == null || source.isDisposed) return;
    if (changes.tooLong) {
      // The log could not list the chat's changes: every message the server
      // stores and the chat has no row for is placed now.
      for (final message in _owner.server.history('$chatId')) {
        if (!_$localIds.containsKey(message.id)) _placeEcho(message);
      }
      _$historyStale.value++;
    }
    for (final id in changes.upserted.toList()..sort()) {
      if (_$localIds.containsKey(id)) continue;
      if (_owner.server.messageAt('$chatId', id) case final message?) {
        _placeEcho(message);
      }
    }
    final gone = [
      for (final id in changes.deleted) ?_$localIds[id],
    ].where((localId) => source.getMessage(localId) != null).toList();
    if (gone.isNotEmpty) source.removeMessages(gone, reason: 'sync-delete');
    if (changes.readInboxMaxId case final mark? when mark > _$ownReadMark) {
      _$readElsewhere.value++;
    }
  }

  // A stored message the chat has no row for: the user's own one is the
  // outbox's when it holds it (sent, or still on its way), settles it when
  // it had failed, and is placed as any other message when the outbox
  // holds none (another device's send).
  void _placeEcho(DemoServerMessage message) {
    final clientMessageId = switch (message.clientMessageId) {
      final id? => ClientMessageId(id),
      null => null,
    };
    final match = switch ((clientMessageId, _owner._$receipts)) {
      (final id?, final receipts?) => receipts.matchEcho(
        chatId,
        id,
        serverId: message.id,
      ),
      _ => EchoMatch.none,
    };
    switch (match) {
      case EchoMatch$Own():
        return;
      case EchoMatch$Settled(message: OutgoingMessage(:final clientMessageId)):
        final row = _place(message);
        _$sentClientIds[row.id] = clientMessageId;
      case EchoMatch$None():
        _place(message);
    }
  }

  void _dispose() {
    _$stopSync?.call();
    _$stopSync = null;
    _$readElsewhere.dispose();
    _$historyStale.dispose();
    _$statusRevision.dispose();
    if (_$followsEdits) _$source?.removeDataListener(_onData);
    unawaited(_$deliveries?.cancel());
    _$source?.dispose();
    _$source = null;
  }
}

/// The outbox's sender over the fake server: each attempt is one send to
/// it, and each answer the outbox's.
/// A planned send as the demo knows it before the outbox has it: the keys
/// minted for its items and what each item is.
typedef _StagedSend = ({
  PlannedSend send,
  Map<AttachItemId, MediaKey> minted,
  List<DemoOutgoingItem> items,
});

final class _ServerSender
    implements OutgoingMessageSender<DemoOutgoingPayload> {
  _ServerSender(this._owner);

  final DemoOutbox _owner;

  @override
  Future<OutgoingSendAnswer<DemoOutgoingPayload>> send(
    OutgoingSendRequest<DemoOutgoingPayload> request,
  ) async {
    final payload = request.payload;
    final clock = _owner.clock;
    if (_owner._$chats['${request.chatId}']?._$backend case final backend?) {
      return _sendToBackend(backend, request, clock);
    }
    // Offline (or the debug panel's cut): the in-process server is not
    // reached, and the message keeps its clock.
    if (_owner._cut) return const OutgoingSendAnswer.unreachable();
    final asked = clock.now();
    final answer = await _owner.server.send(
      DemoServerSend(
        chatId: request.chatId,
        clientMessageId: request.clientMessageId,
        proposedId: request.proposedId,
        sender: payload.sender,
        body: payload.body,
        extras: payload.extras,
        itemIds: [for (final id in request.items.keys) '$id'],
        media: DemoOutbox.mediaOf(
          payload.withItems(_owner._withKeptPreviews(payload.items)),
          {
            for (final MapEntry(:key, :value) in request.items.entries)
              key: value.key,
          },
        ),
      ),
    );
    // Cut off while the call was out (a held answer): the answer is lost
    // on the way back. The server may have stored the message; the next
    // attempt, under the same client message id, gets it back.
    if (_owner._cut) return const OutgoingSendAnswer.unreachable();
    List<IChatMessage> rows(List<DemoServerMessage> messages) => [
      for (final message in messages) DemoOutbox.rowOfServer(message),
    ];
    return switch (answer) {
      DemoServerAccepted(:final message, :final missing) =>
        OutgoingSendAnswer.sent(
          serverMessageId: message.id,
          serverDate: _learn(clock, message.sentAt, asked),
          payloadAsStored: DemoOutgoingPayload.fromWire(
            sender: message.sender,
            body: message.body,
            extras: message.extras,
          ),
          missing: rows(missing),
        ),
      DemoServerConflict(:final nextId, :final missing) =>
        OutgoingSendAnswer.conflict(nextId: nextId, missing: rows(missing)),
      DemoServerRejected(:final code) => OutgoingSendAnswer.rejected(
        code,
        retryable: true,
      ),
      DemoServerDenied() => OutgoingSendAnswer.denied(
        request.items.isEmpty
            ? CapabilityAction.sendText
            : CapabilityAction.sendPhoto,
        const DenialReason.everyone(),
      ),
      DemoServerReupload(:final itemIds) => OutgoingSendAnswer.reuploadItems([
        for (final id in itemIds) MediaItemId.parse(id),
      ]),
    };
  }

  /// One attempt to the backend: its body under the message's client
  /// message id, which the backend stores once. A send it cannot hear is
  /// unreachable (the message keeps sending), only its refusal fails it.
  /// The backend takes text alone.
  static Future<OutgoingSendAnswer<DemoOutgoingPayload>> _sendToBackend(
    BackendChatDataSource backend,
    OutgoingSendRequest<DemoOutgoingPayload> request,
    OutgoingClock clock,
  ) async {
    final payload = request.payload;
    final asked = clock.now();
    return switch (await backend.publish(
      content: payload.body,
      clientMessageId: '${request.clientMessageId}',
    )) {
      BackendPublishAnswer$Accepted(:final message) => OutgoingSendAnswer.sent(
        serverMessageId: message.id,
        serverDate: _learn(clock, message.createdAt, asked),
        payloadAsStored: DemoOutgoingPayload.fromWire(
          sender: payload.sender,
          body: message.content,
          extras: payload.extras,
        ),
      ),
      BackendPublishAnswer$Unreachable(:final retryAfter) =>
        OutgoingSendAnswer.unreachable(retryAfter: retryAfter),
      BackendPublishAnswer$Refused(:final slug) => OutgoingSendAnswer.rejected(
        slug,
        retryable: true,
      ),
    };
  }

  /// The date [stored] the server answered a send asked at [asked] (the
  /// clock's time then) with: it teaches [clock] the server's time, and is
  /// the date the confirmed row shows.
  static DateTime _learn(OutgoingClock clock, DateTime stored, DateTime asked) {
    clock.observeServerTime(stored, requestedAt: asked);
    return stored;
  }
}

/// The action log's sender: each attempt is one delete or read mark on the
/// in-process server, [DemoOutbox.editLatency] away, or on the backend for
/// a chat bound to it.
///
/// | The server | Answer |
/// | --- | --- |
/// | offline, or cut off by the debug panel, at the call or by its end | unreachable: the action stays pending and goes again once online |
/// | deletes the message, or no longer stores it | applied |
/// | refuses the delete (a `rejectDelete` armed) | rejected: dropped silently |
/// | a read mark | applied (the in-process server keeps no read mark of the user) |
/// | a chat list command (mark unread, mute, pin, archive, delete chat, pinned order), or a read mark the writer takes | the chat state writer's answer (`DemoOutbox.chatStateWriter`) |
/// | any other kind | rejected: the demo has no such action |
final class _ActionSender implements ChatActionSender {
  _ActionSender(this._owner);

  final DemoOutbox _owner;

  static const String _refusedCode = 'demo.delete_refused';
  static const String _unsupportedCode = 'demo.unsupported';

  @override
  Future<ChatActionAnswer> send(ChatActionRequest request) async {
    final chatId = '${request.chatId}';
    final action = request.action;
    // A chat list command goes to the account's writer, bound source or
    // not; a read mark too where the writer takes them (the backend's, for
    // a chat no open source sends for).
    if (_owner._$chats[chatId]?._$backend case final backend?) {
      if (_isCommand(action)) return _toWriter(chatId, action);
      return _onBackend(backend, action);
    }
    if (_owner._$chatState?.write(chatId, action) case final answer?) {
      return answer;
    }
    if (_owner._cut) return const ChatActionAnswer.unreachable();
    await Future<void>.delayed(_owner.editLatency);
    if (_owner._cut || _owner._$disposed) {
      return const ChatActionAnswer.unreachable();
    }
    final server = _owner.server;
    switch (request.action) {
      case ChatAction$Delete(:final message):
        final id = switch (message) {
          EditTarget$Sent(:final serverMessageId) => serverMessageId,
          EditTarget$Outgoing(:final clientMessageId) =>
            server.idOfClientMessage(chatId, '$clientMessageId'),
        };
        // Gone already: a resend of a delete applied before.
        if (id == null) return const ChatActionAnswer.applied();
        return server.applyDelete(chatId, id)
            ? const ChatActionAnswer.applied()
            : const ChatActionAnswer.rejected(_refusedCode);
      case ChatAction$ReadMark(:final upTo):
        server.markReadByUser(chatId, upTo);
        return const ChatActionAnswer.applied();
      case ChatAction$State() ||
          ChatAction$MarkUnread() ||
          ChatAction$Mute() ||
          ChatAction$PinChat() ||
          ChatAction$Archive() ||
          ChatAction$DeleteChat() ||
          ChatAction$PinnedOrder():
        return const ChatActionAnswer.rejected(_unsupportedCode);
    }
  }

  static bool _isCommand(ChatAction action) => switch (action) {
    ChatAction$MarkUnread() ||
    ChatAction$Mute() ||
    ChatAction$PinChat() ||
    ChatAction$Archive() ||
    ChatAction$DeleteChat() ||
    ChatAction$PinnedOrder() => true,
    _ => false,
  };

  Future<ChatActionAnswer> _toWriter(String chatId, ChatAction action) =>
      _owner._$chatState?.write(chatId, action) ??
      Future.value(const ChatActionAnswer.rejected(_unsupportedCode));

  /// One attempt on the backend. A failure that may pass keeps the action
  /// pending.
  static Future<ChatActionAnswer> _onBackend(
    BackendChatDataSource backend,
    ChatAction action,
  ) async {
    final answer = switch (action) {
      ChatAction$Delete(message: EditTarget$Sent(:final serverMessageId)) =>
        await backend.deleteMessage(messageId: serverMessageId),
      ChatAction$Delete(message: EditTarget$Outgoing(:final clientMessageId)) =>
        await backend.deleteMessage(clientMessageId: '$clientMessageId'),
      ChatAction$ReadMark(:final upTo) => await backend.markRead(upTo),
      _ => const BackendActionAnswer.refused(_unsupportedCode),
    };
    return switch (answer) {
      BackendActionAnswer$Applied() => const ChatActionAnswer.applied(),
      BackendActionAnswer$Unreachable(:final retryAfter) =>
        ChatActionAnswer.unreachable(retryAfter: retryAfter),
      BackendActionAnswer$Refused(:final slug) => ChatActionAnswer.rejected(
        slug,
      ),
    };
  }
}

/// The edits' sender: each attempt is one edit on the in-process server,
/// [DemoOutbox.editLatency] away, or on the backend for a chat bound to it.
///
/// | The server | Answer |
/// | --- | --- |
/// | offline, or cut off by the debug panel, at the call or by its end | unreachable: the edit keeps its clock and goes again once online |
/// | applies it | applied |
/// | refuses it (a `rejectEdit` armed), or no longer stores the message | rejected |
/// | the backend, for an edit with media: it stores text alone | rejected |
final class _EditSender implements OutgoingEditSender<DemoMessageEdit> {
  _EditSender(this._owner);

  final DemoOutbox _owner;

  static const String _refusedCode = 'demo.edit_refused';
  static const String _notFoundCode = 'demo.message_not_found';
  static const String _unsupportedCode = 'demo.media_unsupported';

  @override
  Future<OutgoingEditAnswer> send(
    OutgoingEditRequest<DemoMessageEdit> request,
  ) async {
    final chatId = '${request.chatId}';
    if (_owner._$chats[chatId]?._$backend case final backend?) {
      return request.items.isEmpty
          ? _editOnBackend(backend, request)
          : const OutgoingEditAnswer.rejected(_unsupportedCode);
    }
    if (_owner._cut) return const OutgoingEditAnswer.unreachable();
    await Future<void>.delayed(_owner.editLatency);
    if (_owner._cut || _owner._$disposed) {
      return const OutgoingEditAnswer.unreachable();
    }
    final server = _owner.server;
    final id = switch (request.target) {
      EditTarget$Sent(:final serverMessageId) => serverMessageId,
      EditTarget$Outgoing(:final clientMessageId) => server.idOfClientMessage(
        chatId,
        '$clientMessageId',
      ),
    };
    if (id == null) return const OutgoingEditAnswer.rejected(_notFoundCode);
    final stored = _owner._storedMediaOf(request.chatId, id);
    final media = {
      for (final item in request.edit.media ?? const <DemoEditItem>[])
        if (item.outgoing case final outgoing?)
          if (request.items.containsKey(item.shown.id) ||
              _hidesOtherwise(item, stored['${item.shown.id}']))
            '${item.shown.id}': const DemoOutgoingItemCodec().encode(
              _owner._withKeptPreviews([outgoing]).single,
            ),
    };
    return server.applyEdit(chatId, id, body: request.edit.body, media: media)
        ? const OutgoingEditAnswer.applied()
        : const OutgoingEditAnswer.rejected(_refusedCode);
  }

  // Whether the edit changes the spoiler alone of an item the server keeps.
  static bool _hidesOtherwise(
    DemoEditItem item,
    Map<String, Object?>? stored,
  ) =>
      item.upload == null &&
      switch (stored == null ? null : DemoOutbox._storedItem(stored)) {
        final stored? => stored.spoiler != item.shown.spoiler,
        null => false,
      };

  /// One attempt on the backend, under the edit's id, which the backend
  /// applies once. A failure that may pass keeps the edit pending.
  static Future<OutgoingEditAnswer> _editOnBackend(
    BackendChatDataSource backend,
    OutgoingEditRequest<DemoMessageEdit> request,
  ) async => switch (await backend.edit(
    content: request.edit.body,
    editId: '${request.id}',
    messageId: switch (request.target) {
      EditTarget$Sent(:final serverMessageId) => serverMessageId,
      EditTarget$Outgoing() => null,
    },
    clientMessageId: switch (request.target) {
      EditTarget$Outgoing(:final clientMessageId) => '$clientMessageId',
      EditTarget$Sent() => null,
    },
  )) {
    BackendPublishAnswer$Accepted() => const OutgoingEditAnswer.applied(),
    BackendPublishAnswer$Unreachable(:final retryAfter) =>
      OutgoingEditAnswer.unreachable(retryAfter: retryAfter),
    BackendPublishAnswer$Refused(:final slug) => OutgoingEditAnswer.rejected(
      slug,
    ),
  };
}
