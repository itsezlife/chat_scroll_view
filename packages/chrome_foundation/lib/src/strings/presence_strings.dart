/// What a send action reads as: with no name in a direct chat ("typing",
/// "sending a photo"), with the actor's first name in a group ("Anna is
/// typing").
typedef SendActionWords = String Function(String? name);

/// Strings of **presence**: what a chat's members are doing right now (send
/// actions), whether a user is online or when they were last seen, a group's
/// online count, and the "last seen" privacy setting.
///
/// Supplied by the host as part of `ChromeStrings`; this package ships no
/// translation. A send action's line has no trailing ellipsis: the animated
/// indicator before it stands for one. Which form a line takes (one actor or
/// several, today or yesterday) is the presence rules' choice; how each form
/// reads is here. Times and dates come in already formatted (the chat list's
/// `time`, `dayMonth` and `fullDate`).
final class PresenceStrings {
  /// Presence strings with every member given.
  const PresenceStrings({
    required this.typing,
    required this.recordingVoice,
    required this.recordingRound,
    required this.uploadingPhoto,
    required this.uploadingVideo,
    required this.uploadingFile,
    required this.uploadingAudio,
    required this.uploadingRound,
    required this.choosingSticker,
    required this.choosingLocation,
    required this.choosingContact,
    required this.twoTyping,
    required this.manyTyping,
    required this.online,
    required this.lastSeenAt,
    required this.lastSeenYesterdayAt,
    required this.lastSeenDateAt,
    required this.lastSeenRecently,
    required this.lastSeenWithinWeek,
    required this.lastSeenWithinMonth,
    required this.lastSeenLongAgo,
    required this.members,
    required this.membersOnline,
    required this.onlineLabel,
    required this.lastSeenPrivacyTitle,
    required this.lastSeenPrivacyQuestion,
    required this.lastSeenEverybody,
    required this.lastSeenMyContacts,
    required this.lastSeenNobody,
    required this.lastSeenPrivacyInfo,
  });

  // --- Send actions --------------------------------------------------------
  //
  // Each takes the actor's first name in a group, null in a direct chat.

  /// "typing" / "Anna is typing".
  final SendActionWords typing;

  /// "recording a voice message" / "Anna is recording a voice message".
  final SendActionWords recordingVoice;

  /// "recording a video message" / "Anna is recording a video message".
  final SendActionWords recordingRound;

  /// "sending a photo" / "Anna is sending photo".
  final SendActionWords uploadingPhoto;

  /// "sending a video" / "Anna is sending video".
  final SendActionWords uploadingVideo;

  /// "sending a file" / "Anna is sending file".
  final SendActionWords uploadingFile;

  /// "sending audio" / "Anna is sending audio".
  final SendActionWords uploadingAudio;

  /// A round video message on its way: "sending a video" / "Anna is
  /// sending video".
  final SendActionWords uploadingRound;

  /// "choosing a sticker" / "Anna is choosing a sticker".
  final SendActionWords choosingSticker;

  /// "selecting a location to share" / "Anna is selecting location to
  /// share".
  final SendActionWords choosingLocation;

  /// "selecting a contact to share" / "Anna is selecting contact to
  /// share".
  final SendActionWords choosingContact;

  /// Two members acting at once, whatever they do: "Anna, Boris are
  /// typing".
  final String Function(String first, String second) twoTyping;

  /// Three or more: the first two and how many more ("Anna, Boris and 2
  /// more are typing").
  final String Function(String first, String second, int more) manyTyping;

  // --- User status ---------------------------------------------------------

  /// "online".
  final String online;

  /// Last seen today at [time] ("last seen at 14:05").
  final String Function(String time) lastSeenAt;

  /// Last seen yesterday at [time] ("last seen yesterday at 14:05").
  final String Function(String time) lastSeenYesterdayAt;

  /// Last seen on [date] at [time] ("last seen Mar 05 at 14:05"); the date
  /// carries its year past a year ago.
  final String Function(String date, String time) lastSeenDateAt;

  /// A hidden status, seen within days: "last seen recently".
  final String lastSeenRecently;

  /// A hidden status, seen within a week: "last seen within a week".
  final String lastSeenWithinWeek;

  /// A hidden status, seen within a month: "last seen within a month".
  final String lastSeenWithinMonth;

  /// A hidden status, not seen for longer: "last seen a long time ago".
  final String lastSeenLongAgo;

  // --- A group's members ---------------------------------------------------

  /// A group's member count ("12 members").
  final String Function(int count) members;

  /// A group's member count and how many of them are online ("12
  /// members, 3 online").
  final String Function(int count, int online) membersOnline;

  /// Spoken: the user is online (a chat list row's dot).
  final String onlineLabel;

  // --- The "last seen" privacy setting -------------------------------------

  /// The setting's title ("Last Seen & Online").
  final String lastSeenPrivacyTitle;

  /// The question over its choices ("Who can see your Last Seen time?").
  final String lastSeenPrivacyQuestion;

  /// The choice that shows it to everybody ("Everybody").
  final String lastSeenEverybody;

  /// The choice that shows it to the user's contacts ("My Contacts").
  final String lastSeenMyContacts;

  /// The choice that shows it to nobody ("Nobody").
  final String lastSeenNobody;

  /// What hiding it does, under the choices.
  final String lastSeenPrivacyInfo;
}
