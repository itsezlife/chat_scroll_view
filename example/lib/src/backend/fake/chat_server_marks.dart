import 'package:content_model/content_model.dart' show MessageReactions;

/// What the in-process server keeps of a message apart from the message, as
/// the user is told it: its reactions, null for none, and whether its voice or
/// round video was opened. A row is made with both, so none reads as if they
/// were gone.
typedef ChatServerMarks = ({MessageReactions? reactions, bool contentOpened});
