/// How the user deletes a chat from their list. Which one a chat offers is
/// the host's rule, by the chat's kind:
///
/// | Chat | Offered | Effect |
/// | --- | --- | --- |
/// | direct, with another user | [forMe], or [forEveryone] when the user ticks "also delete for them" | the history goes for the user (and the other side); the chat leaves the list until a new message comes |
/// | the user's own saved chat | [forMe] | its history goes; the chat leaves the list |
/// | group | [leave] | the user leaves it, and it leaves the list ("delete and leave") |
/// | channel | [leave] | the user leaves it |
enum ChatDeletion {
  /// The history goes for the user alone; the chat stays for the others.
  forMe,

  /// The history goes for every member (a direct chat's other side too).
  forEveryone,

  /// The user leaves the chat.
  leave,
}
