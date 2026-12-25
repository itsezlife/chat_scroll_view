import 'package:content_model/content_model.dart' show UserId;
import 'package:meta/meta.dart';

/// The user the account is signed in as.
///
/// A message is the user's own when it is from [id]
/// (`ChatMessageExtension.isFrom`), never by its sender's name: [name] is
/// what a message of theirs shows.
@immutable
final class SelfUser {
  /// The user [id], shown as [name].
  const SelfUser(this.id, this.name);

  /// Who they are on the server.
  final UserId id;

  /// The sender their messages show.
  final String name;

  @override
  bool operator ==(Object other) =>
      other is SelfUser && other.id == id && other.name == name;

  @override
  int get hashCode => Object.hash(id, name);

  @override
  String toString() => 'SelfUser($id)';
}
