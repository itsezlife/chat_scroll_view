import 'package:content_model/src/sync/sync_state.dart';
import 'package:content_model/src/sync/sync_update.dart';
import 'package:content_model/src/value_equality.dart';
import 'package:meta/meta.dart';

/// The server's answer to "what changed since my cursor"
/// ([SyncSource.difference]).
@immutable
sealed class Difference {
  /// Nothing changed; [state] is the server's present one.
  const factory Difference.empty(SyncState state) = Difference$Empty;

  /// Every change since the cursor, [updates] in order, and the [state]
  /// after them.
  const factory Difference.complete(List<SyncUpdate> updates, SyncState state) =
      Difference$Complete;

  /// The first part of the changes since the cursor, [updates] in order,
  /// and the intermediate [state] after them: apply them, then ask again
  /// from that state.
  const factory Difference.slice(List<SyncUpdate> updates, SyncState state) =
      Difference$Slice;

  /// The server cannot list the changes since the cursor (it is older than
  /// what the log keeps, or too much changed); [state] is the present one.
  /// The device reloads the chat list's first page and catches each cached
  /// chat up on its own, keeping every row.
  const factory Difference.tooLong(SyncState state) = Difference$TooLong;

  const Difference._();

  /// The state to keep once the answer is applied.
  SyncState get state;
}

/// [Difference.empty].
final class Difference$Empty extends Difference {
  /// See [Difference.empty].
  const Difference$Empty(this.state) : super._();

  @override
  final SyncState state;

  @override
  bool operator ==(Object other) =>
      other is Difference$Empty && other.state == state;

  @override
  int get hashCode => state.hashCode;

  @override
  String toString() => 'Difference.empty($state)';
}

/// [Difference.complete].
final class Difference$Complete extends Difference {
  /// See [Difference.complete].
  const Difference$Complete(this.updates, this.state) : super._();

  /// The changes, oldest first.
  final List<SyncUpdate> updates;

  @override
  final SyncState state;

  @override
  bool operator ==(Object other) =>
      other is Difference$Complete &&
      other.state == state &&
      ValueEquality.lists(other.updates, updates);

  @override
  int get hashCode => Object.hash(state, Object.hashAll(updates));

  @override
  String toString() => 'Difference.complete(${updates.length} updates, $state)';
}

/// [Difference.slice].
final class Difference$Slice extends Difference {
  /// See [Difference.slice].
  const Difference$Slice(this.updates, this.state) : super._();

  /// The changes of this part, oldest first.
  final List<SyncUpdate> updates;

  /// The intermediate state: the next request starts here.
  @override
  final SyncState state;

  @override
  bool operator ==(Object other) =>
      other is Difference$Slice &&
      other.state == state &&
      ValueEquality.lists(other.updates, updates);

  @override
  int get hashCode => Object.hash(state, Object.hashAll(updates));

  @override
  String toString() => 'Difference.slice(${updates.length} updates, $state)';
}

/// [Difference.tooLong].
final class Difference$TooLong extends Difference {
  /// See [Difference.tooLong].
  const Difference$TooLong(this.state) : super._();

  @override
  final SyncState state;

  @override
  bool operator ==(Object other) =>
      other is Difference$TooLong && other.state == state;

  @override
  int get hashCode => state.hashCode;

  @override
  String toString() => 'Difference.tooLong($state)';
}
