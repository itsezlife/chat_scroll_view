import 'package:content_model/content_model.dart' show MessageReactions;

/// What the in-process server keeps of a message apart from the message, as
/// the user is told it: its reactions, null for none, whether its content
/// was opened, and when (null for one kept from before that was told). A row is made with all, so none reads as if they
/// were gone.
typedef ChatServerMarks = ({
  MessageReactions? reactions,
  bool contentOpened,
  DateTime? contentOpenedAt,
});
