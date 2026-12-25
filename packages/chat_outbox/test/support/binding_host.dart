import 'dart:async';
import 'dart:collection';

import 'package:attach_model/attach_model.dart';
import 'package:chat_outbox/chat_outbox.dart';
import 'package:chat_outbox/testing.dart';
import 'package:chat_scroll_view/chat_scroll_view.dart';
import 'package:content_model/content_model.dart';
import 'package:content_model/testing.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:meta/meta.dart';

import 'note_payload_codec.dart';
import 'sends.dart';

/// The tests' chat.
const ChatId chat = ChatId('c1');

/// A row of the tests' host.
@immutable
final class NoteRow implements IChatMessage {
  NoteRow(
    this.id,
    this.text, {
    this.sender = 'peer',
    DateTime? at,
    this.items = const [],
  }) : createdAt = at ?? DateTime.utc(2026);

  @override
  final int id;
  @override
  final String sender;
  @override
  final DateTime createdAt;
  @override
  DateTime get updatedAt => createdAt;

  final String text;
  final List<MediaItemId> items;

  NoteRow copy({
    int? id,
    String? text,
    DateTime? at,
    List<MediaItemId>? items,
  }) => NoteRow(
    id ?? this.id,
    text ?? this.text,
    sender: sender,
    at: at ?? createdAt,
    items: items ?? this.items,
  );
}

/// The tests' message model: a [Note] sent and edited, a [NoteRow] shown.
/// A row reading `locked` cannot be edited.
final class NoteRowAdapter implements OutboxRowAdapter<Note, Note> {
  const NoteRowAdapter();

  @override
  IChatMessage rowOf(
    OutgoingMessage message,
    Note payload, {
    required DateTime at,
  }) => NoteRow(
    message.position,
    payload.text,
    sender: 'me',
    at: at,
    items: [for (final item in message.items) item.id],
  );

  @override
  IChatMessage undecodableRowOf(
    OutgoingMessage message, {
    required DateTime at,
  }) => NoteRow(message.position, '?', sender: 'me', at: at);

  @override
  IChatMessage sentRowOf(
    OutgoingSent<Note> sent, {
    required IChatMessage? previous,
    required DateTime at,
  }) => NoteRow(
    sent.position,
    (sent.payloadAsStored ?? sent.payload).text,
    sender: 'me',
    at: at,
    items: switch (previous) {
      NoteRow(:final items) => items,
      _ => const [],
    },
  );

  @override
  IChatMessage redated(IChatMessage row, DateTime at) =>
      _note(row).copy(at: at);

  @override
  IChatMessage withoutItem(IChatMessage row, MediaItemId item) =>
      _note(row).copy(
        items: [
          for (final kept in _note(row).items)
            if (kept != item) kept,
        ],
      );

  @override
  IChatMessage renumbered(IChatMessage row, int id) => _note(row).copy(id: id);

  @override
  Note? contentOf(IChatMessage row) => switch (row) {
    NoteRow(text: 'locked') => null,
    NoteRow(:final text) => Note(text: text),
    _ => null,
  };

  @override
  IChatMessage? showing(IChatMessage row, Note content, {Note? base}) =>
      _note(row).text == content.text
      ? null
      : _note(row).copy(text: content.text);

  @override
  DateTime? sentAtOf(Note payload) => null;

  static NoteRow _note(IChatMessage row) => row as NoteRow;
}

/// Confirmed history `0 … count-1`, reading `h0`, `h1`, ….
final class NoteSource extends ChatDataSource with CachedChatHistory {
  NoteSource(int count) {
    if (count == 0) {
      seedBoundaries(
        oldestKnownId: null,
        newestKnownId: null,
        reachedOldest: true,
        reachedNewest: true,
      );
      return;
    }
    upsertMessages([for (var id = 0; id < count; id++) NoteRow(id, 'h$id')]);
    seedBoundaries(
      oldestKnownId: 0,
      newestKnownId: count - 1,
      reachedOldest: true,
      reachedNewest: true,
    );
  }

  /// The texts handed to the message cache, in order.
  final List<String> remembered = [];

  @override
  void rememberMessages(Iterable<IChatMessage> messages) {
    remembered.addAll([
      for (final message in messages)
        if (message case NoteRow(
          :final text,
        ) when !(showsUnconfirmed?.call(message) ?? false))
          text,
    ]);
    super.rememberMessages(messages);
  }

  @override
  Future<List<IChatMessage>> fetchFromServer({
    required int fromId,
    required int toId,
  }) async => const [];
}

/// Answers from a script; unreachable once it is empty, so what is pending
/// stays pending.
final class ScriptedEdits implements OutgoingEditSender<Note> {
  final Queue<FutureOr<OutgoingEditAnswer>> script = Queue();
  final List<OutgoingEditRequest<Note>> requests = [];

  @override
  Future<OutgoingEditAnswer> send(OutgoingEditRequest<Note> request) async {
    requests.add(request);
    return script.isEmpty
        ? const OutgoingEditAnswer.unreachable()
        : script.removeFirst();
  }
}

/// As [ScriptedEdits], for the action log.
final class ScriptedActions implements ChatActionSender {
  final Queue<FutureOr<ChatActionAnswer>> script = Queue();
  final List<ChatActionRequest> requests = [];

  List<ChatAction> get actions => [
    for (final request in requests) request.action,
  ];

  @override
  Future<ChatActionAnswer> send(ChatActionRequest request) async {
    requests.add(request);
    return script.isEmpty
        ? const ChatActionAnswer.unreachable()
        : script.removeFirst();
  }
}

/// A host of one chat's binding, over what outlives an app run: the
/// engine's jobs, the kept ids and positions, the server's history and its
/// update log. [open] starts a run, [close] ends it; [open] again is a
/// restart.
final class BindingHost {
  BindingHost({this.historyCount = 3, this.serverIds = false});

  /// How many messages the source holds by itself.
  final int historyCount;

  /// Whether rows sit at the server's ids.
  final bool serverIds;

  final FakeOutboxTransfers transfers = FakeOutboxTransfers();
  final OutboxIdStore$Fake ids = OutboxIdStore$Fake();
  final OutboxHistory$Fake history = OutboxHistory$Fake();
  final KeyValueStore _positions = FakeKeyValueStore();
  final FakeSyncSource server = FakeSyncSource();
  final FakeSyncStore account = FakeSyncStore();
  final ClientMessageId Function() _clientMessageIds = clientMessageIdsFrom();

  /// The device's clock.
  DateTime now = DateTime.utc(2026, 1, 2, 12);

  final ScriptedEdits editSender = ScriptedEdits();
  final ScriptedActions actionSender = ScriptedActions();

  late NoteSource source;
  late RecordingOutgoingSender<Note> sender;
  late ChatOutbox<Note> outbox;
  late ChatEdits<Note> edits;
  late ChatActions actions;
  late OutgoingReceipts receipts;
  late SyncEngine sync;
  late OutboxChatBinding<Note, Note> binding;
  bool _$open = false;

  /// Starts a run. Without [restore] the caller restores the binding.
  Future<void> open({bool restore = true, bool followSync = true}) async {
    source = NoteSource(historyCount);
    sender = RecordingOutgoingSender();
    outbox = ChatOutbox<Note>(
      transfers: transfers,
      codec: const NotePayloadCodec(),
      itemOf: sendItemOf,
      idStrategyOf: (_) => binding.idStrategy,
      rowOf: (message, payload) => binding.rowOf(message, payload),
      undecodableRowOf: (message) => binding.undecodableRowOf(message),
      capabilitiesOf: (_) => binding.capabilities,
      feedbackOf: (_) => binding.feedback,
      onSent: (sent) => binding.onSent(sent),
      onStatusChanged: (message) => binding.onStatusChanged(message),
      onCancelled: (cancelled) => binding.onCancelled(cancelled),
      onItemDropped: (dropped) => binding.onItemDropped(dropped),
      onStoredAfterCancel: (stored) => binding.onStoredAfterCancel(stored),
      localKeyOf: (key) => ContentKey.document('local:$key'),
      positions: OutgoingPositionStore(_positions),
      clientMessageIds: _clientMessageIds,
      appearance: const OutgoingAppearancePolicy.android(),
    )..registerSender(sender);
    edits = outbox.edits<Note>(
      codec: const NotePayloadCodec(),
      fold: (payload, edit) => throw StateError('An unsent note is not edited'),
      onSettled: (settlement) => binding.onEditSettled(settlement),
    )..registerSender(editSender);
    actions = outbox.actions(
      onSettled: (settlement) => binding.onActionSettled(settlement),
    )..registerSender(actionSender);
    receipts = OutgoingReceipts(outbox);
    sync = SyncEngine(source: server, store: account);
    binding = OutboxChatBinding<Note, Note>(
      chatId: chat,
      source: source,
      outbox: outbox,
      edits: edits,
      actions: actions,
      receipts: receipts,
      clock: OutgoingClock(deviceNow: () => now, elapsed: () => Duration.zero),
      rows: const NoteRowAdapter(),
      numbering: serverIds
          ? const OutboxNumbering.server()
          : OutboxNumbering.local(history: history, ids: ids),
      sync: followSync ? sync : null,
    );
    _$open = true;
    receipts.follow(sync);
    sync.launched();
    if (restore) await binding.restore();
    await pumpEventQueue();
  }

  /// Ends the run, as the app's end would.
  Future<void> close() async {
    if (!_$open) return;
    _$open = false;
    binding.dispose();
    sync.dispose();
    receipts.dispose();
    await actions.dispose();
    await edits.dispose();
    await outbox.dispose();
    source.dispose();
  }

  /// [close], then [open].
  Future<void> restart() async {
    await close();
    await open();
  }

  /// Sends [text] as a text message.
  ClientMessageId send(String text, {bool? atBottom}) => binding
      .send(
        PlannedSend.text(RichText.plain(text)),
        payload: (_) => Note(text: text),
        atBottom: atBottom,
      )!
      .clientMessageId;

  /// Sends [text], which the server stores at [serverId].
  Future<ClientMessageId> sendStored(String text, int serverId) async {
    sender.answerWith(OutgoingSendAnswer.sent(serverMessageId: serverId));
    final id = send(text);
    store(serverId, text, clientMessageId: id);
    await pumpEventQueue();
    return id;
  }

  /// Sends [text], which the server refuses.
  Future<ClientMessageId> sendFailed(String text) async {
    sender.answerWith(const OutgoingSendAnswer.rejected('spam'));
    final id = send(text);
    await pumpEventQueue();
    return id;
  }

  /// The server's history holds [text] at [serverId].
  void store(int serverId, String text, {ClientMessageId? clientMessageId}) =>
      history.put(
        chat,
        OutboxStoredMessage(
          NoteRow(
            serverId,
            text,
            sender: clientMessageId == null ? 'peer' : 'me',
          ),
          clientMessageId: clientMessageId,
        ),
      );

  /// The server stores [text] at [serverId] and account sync brings it.
  Future<void> arrive(
    int serverId,
    String text, {
    ClientMessageId? clientMessageId,
  }) async {
    store(serverId, text, clientMessageId: clientMessageId);
    append(serverId, text, clientMessageId: clientMessageId);
    await pumpEventQueue();
  }

  /// Only the update of [arrive], live unless [live] is false.
  void append(
    int serverId,
    String text, {
    ClientMessageId? clientMessageId,
    bool live = true,
  }) => server.append(live: live, [
    SyncUpdate.newMessage(
      const CachedChatId('c1'),
      CachedMessage(
        id: serverId,
        sender: clientMessageId == null ? 'peer' : 'me',
        createdAt: DateTime.utc(2026),
        updatedAt: DateTime.utc(2026),
        body: text,
      ),
      preview: MessagePreview.text(text),
      outgoing: clientMessageId != null,
      clientMessageId: clientMessageId,
    ),
  ]);

  /// The rows after the history the source holds by itself, by id.
  Map<int, String> get rows => {
    for (var id = historyCount; id < source.nextInsertId; id++)
      if (source.getMessage(id) case final NoteRow row) id: row.text,
  };

  /// What the row at [id] reads.
  String? textAt(int id) => switch (source.getMessage(id)) {
    NoteRow(:final text) => text,
    _ => null,
  };
}
