/// Strings of the chat list: its rows' prefixes and dates, the archive row,
/// a page that failed, and what assistive technology reads of a row.
///
/// Supplied by the host as part of `ChromeStrings`; this package ships no
/// translation. Which date form a row shows (time, weekday, day and month,
/// full date) is the chat list's rule; how each form reads is here.
final class ChatListStrings {
  /// Chat list strings with every member given.
  const ChatListStrings({
    required this.draft,
    required this.you,
    required this.archivedChats,
    required this.loadMoreFailed,
    required this.retry,
    required this.time,
    required this.weekday,
    required this.dayMonth,
    required this.fullDate,
    required this.unread,
    required this.mentioned,
    required this.markedUnread,
    required this.pinned,
    required this.muted,
    required this.sending,
    required this.sent,
    required this.read,
    required this.failed,
    required this.photo,
    required this.video,
    required this.gif,
    required this.sticker,
    required this.file,
    required this.voice,
    required this.roundVideo,
    required this.location,
    required this.contact,
    required this.album,
    required this.photos,
    required this.media,
  });

  /// The prefix of an unsent draft, without its colon ("Draft").
  final String draft;

  /// The prefix of the user's own message in a group, without its colon
  /// ("You").
  final String you;

  /// The archive row's title.
  final String archivedChats;

  /// The row at the list's end when a page did not load.
  final String loadMoreFailed;

  /// The action that asks the failed page again.
  final String retry;

  /// A local time of day; [use24h] is the device's setting.
  final String Function(DateTime local, {required bool use24h}) time;

  /// A local date's day of the week, short ("Mon").
  final String Function(DateTime local) weekday;

  /// A local date's day and month, short ("Jan 05").
  final String Function(DateTime local) dayMonth;

  /// A local date with its year ("05.01.25").
  final String Function(DateTime local) fullDate;

  /// Spoken: [count] unread messages.
  final String Function(int count) unread;

  /// Spoken: an unread message mentions the user.
  final String mentioned;

  /// Spoken: the user marked the chat unread.
  final String markedUnread;

  /// Spoken: the chat is pinned.
  final String pinned;

  /// Spoken: the chat is muted.
  final String muted;

  /// Spoken: the user's last message is sending.
  final String sending;

  /// Spoken: the user's last message is sent, not read yet.
  final String sent;

  /// Spoken: the user's last message is read.
  final String read;

  /// Spoken: the user's last message failed to send.
  final String failed;

  // --- What a preview names a message by -----------------------------------
  //
  // A row shows one of these in place of a message's words when it has none
  // (a caption takes their place), in the media colour.

  /// A photo ("Photo").
  final String photo;

  /// A video ("Video").
  final String video;

  /// A GIF ("GIF").
  final String gif;

  /// A sticker, after the emoji it stands for when known ("Sticker").
  final String sticker;

  /// A file without a name ("File"); a named one shows its name.
  final String file;

  /// A voice message ("Voice message").
  final String voice;

  /// A round video message ("Video message").
  final String roundVideo;

  /// A location ("Location").
  final String location;

  /// A contact ("Contact").
  final String contact;

  /// An album that names no count ("Album").
  final String album;

  /// An album of [count] photos ("3 photos").
  final String Function(int count) photos;

  /// An album of [count] items of more than one kind, or of videos
  /// ("3 media").
  final String Function(int count) media;
}
