import 'package:chat_scroll_view/chat_scroll_view.dart';
import 'package:chat_ui/src/presence/chat_activity_text.dart';
import 'package:chat_ui/src/presence/send_action_indicator.dart';
import 'package:chrome_foundation/chrome_foundation.dart';
import 'package:content_model/content_model.dart';

/// The presence rules' words ([PresenceWording]) read from the host's chrome
/// strings: the lines from [presence], the times and dates from [chatList]
/// (the formats the chat list's rows already use).
///
/// The rules (`ChatActivityLine`, `StatusLine`, `GroupStatusLine`) live in
/// the root package, which knows no chrome strings; this is the one place
/// they meet.
final class PresenceStringsWording implements PresenceWording {
  /// The words of [presence] and [chatList].
  const PresenceStringsWording(this.presence, this.chatList);

  /// The words of [strings].
  PresenceStringsWording.of(ChromeStrings strings)
    : this(strings.presence, strings.chatList);

  /// The presence lines.
  final PresenceStrings presence;

  /// The time and date forms.
  final ChatListStrings chatList;

  /// [line] as the label a header or row draws, or null for nobody acting.
  ChatActivityLabel? labelOf(ChatActivityLine line) =>
      switch ((line.words(this), line.indicator)) {
        (final text?, final indicator?) => ChatActivityLabel(
          text,
          indicator: animationOf(indicator),
        ),
        _ => null,
      };

  /// The skin's animation for the rules' indicator [kind].
  static SendActionAnimation animationOf(SendActionIndicatorKind kind) =>
      switch (kind) {
        SendActionIndicatorKind.dots => SendActionAnimation.dots,
        SendActionIndicatorKind.record => SendActionAnimation.record,
        SendActionIndicatorKind.round => SendActionAnimation.round,
        SendActionIndicatorKind.upload => SendActionAnimation.upload,
        SendActionIndicatorKind.eyes => SendActionAnimation.eyes,
      };

  // A game has no words of its own: no line shows it.
  SendActionWords _words(SendActionKind kind) => switch (kind) {
    SendActionKind.typing || SendActionKind.playingGame => presence.typing,
    SendActionKind.recordingVoice => presence.recordingVoice,
    SendActionKind.recordingRound => presence.recordingRound,
    SendActionKind.uploadingPhoto => presence.uploadingPhoto,
    SendActionKind.uploadingVideo => presence.uploadingVideo,
    SendActionKind.uploadingFile => presence.uploadingFile,
    SendActionKind.uploadingAudio => presence.uploadingAudio,
    SendActionKind.uploadingRound => presence.uploadingRound,
    SendActionKind.choosingSticker => presence.choosingSticker,
    SendActionKind.choosingLocation => presence.choosingLocation,
    SendActionKind.choosingContact => presence.choosingContact,
  };

  @override
  String kind(SendActionKind kind) => _words(kind)(null);

  @override
  String someone(String name, SendActionKind kind) => _words(kind)(name);

  @override
  String two(String first, String second) => presence.twoTyping(first, second);

  @override
  String many(String first, String second, int more) =>
      presence.manyTyping(first, second, more);

  @override
  String get online => presence.online;

  @override
  String lastSeenAt(String time) => presence.lastSeenAt(time);

  @override
  String lastSeenYesterdayAt(String time) => presence.lastSeenYesterdayAt(time);

  @override
  String lastSeenDateAt(String date, String time) =>
      presence.lastSeenDateAt(date, time);

  @override
  String get lastSeenRecently => presence.lastSeenRecently;

  @override
  String get lastSeenWithinWeek => presence.lastSeenWithinWeek;

  @override
  String get lastSeenWithinMonth => presence.lastSeenWithinMonth;

  @override
  String get lastSeenLongAgo => presence.lastSeenLongAgo;

  @override
  String members(int count) => presence.members(count);

  @override
  String membersOnline(int members, int online) =>
      presence.membersOnline(members, online);

  @override
  String time(DateTime local, {required bool use24h}) =>
      chatList.time(local, use24h: use24h);

  @override
  String dayMonth(DateTime local) => chatList.dayMonth(local);

  @override
  String fullDate(DateTime local) => chatList.fullDate(local);
}
