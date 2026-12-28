import 'package:chat_outbox/src/binding/outbox_history.dart';
import 'package:chat_outbox/src/binding/outbox_id_store.dart';
import 'package:chat_outbox/src/ids/local_ids.dart';
import 'package:chat_outbox/src/ids/sequential_server_ids.dart';
import 'package:meta/meta.dart';

/// Who numbers a chat's rows, which decides the binding's id strategy and
/// whether it places the server's messages.
///
/// | | [OutboxNumbering.server] | [OutboxNumbering.local] |
/// | --- | --- | --- |
/// | a row's id | the server's | the host's own; the binding maps the two |
/// | strategy | [SequentialServerIds] | [LocalIds] |
/// | the server's messages | the data source places them itself | the binding places them, read from the host's [OutboxHistory] |
/// | after a restart | the data source loads them | each goes back at its kept local id ([OutboxIdStore]) |
@immutable
sealed class OutboxNumbering {
  const OutboxNumbering._();

  /// Rows sit at the ids the server gives its messages, one sequential
  /// counter per chat.
  const factory OutboxNumbering.server() = OutboxNumbering$Server;

  /// Rows sit at the host's own ids: the server's messages are read from
  /// [history], and [ids] keeps the map across a restart (it lasts the run
  /// without one).
  ///
  /// A message the data source already held when the binding was made is
  /// taken to sit at its server id.
  const factory OutboxNumbering.local({
    required OutboxHistory history,
    OutboxIdStore? ids,
  }) = OutboxNumbering$Local;
}

/// [OutboxNumbering.server].
final class OutboxNumbering$Server extends OutboxNumbering {
  /// See [OutboxNumbering.server].
  const OutboxNumbering$Server() : super._();
}

/// [OutboxNumbering.local].
final class OutboxNumbering$Local extends OutboxNumbering {
  /// See [OutboxNumbering.local].
  const OutboxNumbering$Local({required this.history, this.ids}) : super._();

  /// Where the server's messages are read.
  final OutboxHistory history;

  /// Where the id map is kept, if anywhere.
  final OutboxIdStore? ids;
}
