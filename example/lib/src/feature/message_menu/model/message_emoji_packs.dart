import 'package:content_model/content_model.dart';
import 'package:flutter/foundation.dart';

/// What the message menu needs to offer a message's emoji packs: which packs
/// a message's custom emoji come from ([of], each pack once, in order), and
/// where a pack's title is looked up ([source]).
///
/// The menu offers "This message contains emoji from N packs" below its
/// actions when [of] names any, and hands the packs to
/// `ChatActions.openEmojiPacks`.
@immutable
final class MessageEmojiPacks {
  /// Answers [of] for a message id, and titles from [source].
  const MessageEmojiPacks({required this.of, required this.source});

  /// The packs of the custom emoji of the message with the given id.
  final List<PackId> Function(int messageId) of;

  /// Where the title of a lone pack is looked up.
  final PackSource source;
}
