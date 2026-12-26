import 'package:mpx_core/mpx_core.dart';

/// Hands a recorded take over to the host's outbox. True once it is the
/// outbox's, false when it was refused and stays with the session.
typedef ChatTakeSink =
    Future<bool> Function(Object ownerKey, RecordedTake take);

/// Whether the recording of [kind] in one chat may be sent now.
typedef ChatRecordSendRule = RecordSendAnswer Function(RecordKind kind);

/// What the app's one record session asks, answered by the chat it records
/// for.
///
/// The session is made before any chat is open and outlives them all, so it
/// cannot be given a chat's rules. It is given the desk instead: its [rules]
/// ask the chat on screen under the owner key, and then the host's own; its
/// sender hands the take to the host, whose chat may be gone by then.
///
/// ```dart
/// final desk = ChatRecordDesk(onTake: sendThroughOutbox);
/// final session = createSession(rules: desk.rules, sender: desk);
/// ```
final class ChatRecordDesk implements RecordSender {
  /// A desk that hands takes to [onTake].
  ///
  /// [host] is what the host answers for every chat: what else keeps a
  /// recording from starting (no room on the disk, a call), and where a take
  /// may be opened only once. [onGrowing] hears of a recording that can be
  /// read while it grows.
  ChatRecordDesk({
    required ChatTakeSink onTake,
    RecordRules host = const RecordRules(),
    void Function(Object ownerKey, GrowingOutput output)? onGrowing,
  }) : _onTake = onTake,
       _host = host,
       _onGrowing = onGrowing;

  final ChatTakeSink _onTake;
  final RecordRules _host;
  final void Function(Object ownerKey, GrowingOutput output)? _onGrowing;
  final Map<Object, ChatRecordSendRule> _chats = {};

  /// What the session asks.
  late final RecordRules rules = RecordRules(
    mayStart: _host.mayStart,
    maySend: _maySend,
    offersViewOnce: _host.offersViewOnce,
  );

  /// Whether a chat with [ownerKey] is on screen.
  bool isOpen(Object ownerKey) => _chats.containsKey(ownerKey);

  /// The chat with [ownerKey] is on screen and answers by [maySend]. The
  /// returned function takes it back; called again it does nothing.
  void Function() open(Object ownerKey, ChatRecordSendRule maySend) {
    _chats[ownerKey] = maySend;
    return () {
      if (identical(_chats[ownerKey], maySend)) _chats.remove(ownerKey);
    };
  }

  RecordSendAnswer _maySend(Object ownerKey, RecordKind kind) =>
      switch (_chats[ownerKey]?.call(kind)) {
        null || RecordSendAnswer$Send() => _host.maySend(ownerKey, kind),
        final answer => answer,
      };

  @override
  void begin(Object ownerKey, GrowingOutput output) =>
      _onGrowing?.call(ownerKey, output);

  @override
  Future<bool> send(Object ownerKey, RecordedTake take) =>
      _onTake(ownerKey, take);
}
