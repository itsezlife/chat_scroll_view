import 'package:flutter/foundation.dart';
import 'package:mpx_core/mpx_core.dart' show SoundKind, SoundPlatform;

/// Where a view-once item is played.
enum ViewOncePlace {
  /// On a surface of its own over the chat.
  surface,

  /// On another device only: nothing opens here.
  elsewhere,
}

/// Whose messages a rule is for.
enum ViewOnceSide {
  /// Nobody's.
  none,

  /// Those the user got.
  incoming,

  /// Those the user sent.
  outgoing,

  /// Everybody's.
  both;

  /// Whether the rule is for a message that [isIncoming].
  bool covers({required bool isIncoming}) => switch (this) {
    none => false,
    incoming => isIncoming,
    outgoing => !isIncoming,
    both => true,
  };
}

/// The chats a rule is for.
enum ViewOnceChats {
  /// None.
  none,

  /// Those with one other person.
  personal,

  /// All of them.
  all;

  /// Whether the rule is for a chat that [isPersonal].
  bool covers({required bool isPersonal}) => switch (this) {
    none => false,
    personal => isPersonal,
    all => true,
  };
}

/// When an item the user got loses its content.
enum ViewOnceConsume {
  /// As it first plays; the surface plays on from what it has open.
  playing,

  /// As the surface closes.
  closing,
}

/// When the surface tells that the item plays once.
@immutable
final class ViewOnceHintRule {
  /// The rule.
  const ViewOnceHintRule({
    this.delay = Duration.zero,
    this.stays,
    this.times,
    this.inOwnChat = true,
  });

  /// How long after the surface opened it comes.
  final Duration delay;

  /// How long it stays; null for as long as the surface is open.
  final Duration? stays;

  /// How many times the user sees it, for each kind of item and each side;
  /// null for every time.
  final int? times;

  /// Whether it shows in the user's chat with themselves.
  final bool inOwnChat;

  @override
  bool operator ==(Object other) =>
      other is ViewOnceHintRule &&
      other.delay == delay &&
      other.stays == stays &&
      other.times == times &&
      other.inOwnChat == inOwnChat;

  @override
  int get hashCode => Object.hash(delay, stays, times, inOwnChat);
}

/// What the end of its time does to a video that stays for some seconds once it
/// is opened, while it is looked at.
enum ViewOnceVideoEnd {
  /// It closes, wherever it is.
  closes,

  /// It closes once it was played through.
  playsThrough,

  /// It has at least its own length: that is its time where it is opened, and
  /// it closes at the end of it.
  lasts,
}

/// Where a photo or a video that stays for some seconds once it is opened
/// differs from one that is seen once.
///
/// Its time starts as its picture is there and is the message's: closing the
/// viewer before the end takes nothing, and it opens again. The user is not
/// told that it is seen once.
@immutable
final class ViewOnceTimedRules {
  /// The rules.
  const ViewOnceTimedRules({
    this.video = ViewOnceVideoEnd.closes,
    this.marksWaiting = false,
  });

  /// What the end does to a video.
  final ViewOnceVideoEnd video;

  /// Whether the viewer's mark is there before the time runs: over one the
  /// user sent that nobody opened.
  final bool marksWaiting;

  /// These rules with some parts replaced.
  ViewOnceTimedRules copyWith({ViewOnceVideoEnd? video, bool? marksWaiting}) =>
      ViewOnceTimedRules(
        video: video ?? this.video,
        marksWaiting: marksWaiting ?? this.marksWaiting,
      );

  @override
  bool operator ==(Object other) =>
      other is ViewOnceTimedRules &&
      other.video == video &&
      other.marksWaiting == marksWaiting;

  @override
  int get hashCode => Object.hash(video, marksWaiting);
}

/// Where the rules of a photo or a video differ from those of an item that
/// sounds: it is looked at for as long as the user likes, in a viewer.
@immutable
final class ViewOncePictureRules {
  /// The rules.
  const ViewOncePictureRules({
    this.closesAtScreenshot = ViewOnceChats.none,
    this.closesWhenGone = false,
    this.closesPlayedThrough = true,
    this.hint = const ViewOnceHintRule(),
    this.timed = const ViewOnceTimedRules(),
  });

  /// In which chats a screenshot, or a recording of the screen that begins,
  /// closes the viewer.
  final ViewOnceChats closesAtScreenshot;

  /// Whether the viewer closes as the message goes: the sender deleted it, or
  /// it was opened on another device.
  final bool closesWhenGone;

  /// Whether the viewer of a video seen once closes at the end of a pass, when
  /// that takes its content or it went meanwhile. Any other video starts again
  /// until the user closes it.
  final bool closesPlayedThrough;

  /// When it is told that the item is seen once. A press on the viewer's mark
  /// tells it at any time.
  final ViewOnceHintRule hint;

  /// What differs for one that stays for some seconds.
  final ViewOnceTimedRules timed;

  /// These rules with some parts replaced.
  ViewOncePictureRules copyWith({
    ViewOnceChats? closesAtScreenshot,
    bool? closesWhenGone,
    bool? closesPlayedThrough,
    ViewOnceHintRule? hint,
    ViewOnceTimedRules? timed,
  }) => ViewOncePictureRules(
    closesAtScreenshot: closesAtScreenshot ?? this.closesAtScreenshot,
    closesWhenGone: closesWhenGone ?? this.closesWhenGone,
    closesPlayedThrough: closesPlayedThrough ?? this.closesPlayedThrough,
    hint: hint ?? this.hint,
    timed: timed ?? this.timed,
  );

  @override
  bool operator ==(Object other) =>
      other is ViewOncePictureRules &&
      other.closesAtScreenshot == closesAtScreenshot &&
      other.closesWhenGone == closesWhenGone &&
      other.closesPlayedThrough == closesPlayedThrough &&
      other.hint == hint &&
      other.timed == timed;

  @override
  int get hashCode => Object.hash(
    closesAtScreenshot,
    closesWhenGone,
    closesPlayedThrough,
    hint,
    timed,
  );
}

/// What opens a view-once item, what closes it and when its content goes.
///
/// | | [android] | [ios] | [desktop] | [web] |
/// | --- | --- | --- | --- | --- |
/// | Plays | here | here | here | elsewhere |
/// | Refused with the sound off | incoming | – | – | – |
/// | Refused while the screen is recorded | no | yes | no | – |
/// | A screenshot, or a recording that begins, closes it | – | in a personal chat | – | – |
/// | Kept out of screenshots | yes | no | yes | – |
/// | Keeps the screen on | yes | yes | no | – |
/// | Files its sound as | a video's | the message's kind | the message's kind | – |
/// | Counts as opened | incoming | incoming | incoming | – |
/// | Content goes | on closing | as it first plays | on closing | – |
/// | Back asks first | incoming | – | – | – |
/// | A press outside closes | outgoing | both | – | – |
/// | Takes every key | no | no | yes | – |
/// | Hint | 3.5 s | after 0.3 s for 3 s, twice | stays | – |
///
/// A photo or a video is looked at in a viewer, so what is about sound, a
/// question or a press outside is not for it, and its content goes on closing
/// everywhere. The rest is [picture]:
///
/// | Photo or video | [android] | [ios] | [desktop] | [web] |
/// | --- | --- | --- | --- | --- |
/// | A screenshot closes it | – | – | – | – |
/// | Closes as its message goes | no | no | no | – |
/// | A video at the end of a pass | closes, when that takes its content or it went meanwhile; else starts again | starts again | as android | – |
/// | Hint, once it is there | 3.5 s, three times | 3 s, twice | stays | – |
///
/// One that stays for some seconds goes by [ViewOncePictureRules.timed]:
///
/// | For some seconds | [android] | [ios] | [desktop] | [web] |
/// | --- | --- | --- | --- | --- |
/// | The time of a video | the message's | its own length at least | the message's | – |
/// | A video at the end | plays through once | closes | closes | – |
/// | The mark before the time runs | – | yes | – | – |
/// | Hint | – | – | – | – |
///
/// Nothing pauses, moves, speeds up, saves or sends on the item on any
/// platform. A message the user sent is not opened by being played here: nobody
/// is told, and it keeps its content until the one it was sent to opens it. A
/// preset is a value: a host with another rule changes it with
/// [copyWith].
@immutable
final class ViewOncePolicy {
  /// A policy of the given parts.
  const ViewOncePolicy({
    this.place = ViewOncePlace.surface,
    this.refusesSilent = ViewOnceSide.none,
    this.refusesRecorded = false,
    this.closesAtScreenshot = ViewOnceChats.none,
    this.hidesFromScreenshots = false,
    this.keepsAwake = false,
    this.voiceSound = SoundKind.voiceMessage,
    this.roundSound = SoundKind.roundMessage,
    this.playsInBackground = true,
    this.counts = ViewOnceSide.incoming,
    this.consumes = ViewOnceConsume.closing,
    this.asksOnBack = ViewOnceSide.none,
    this.closesOutside = ViewOnceSide.none,
    this.takesKeys = false,
    this.hint = const ViewOnceHintRule(),
    this.picture = const ViewOncePictureRules(),
  });

  /// The preset of [platform].
  factory ViewOncePolicy.of(SoundPlatform platform) => switch (platform) {
    SoundPlatform.android => android,
    SoundPlatform.ios => ios,
    SoundPlatform.desktop => desktop,
    SoundPlatform.web => web,
  };

  /// See the table.
  static const ViewOncePolicy android = ViewOncePolicy(
    refusesSilent: ViewOnceSide.incoming,
    hidesFromScreenshots: true,
    keepsAwake: true,
    // Whatever else plays goes on after it, but a round video.
    voiceSound: SoundKind.videoSound,
    roundSound: SoundKind.videoSound,
    asksOnBack: ViewOnceSide.incoming,
    closesOutside: ViewOnceSide.outgoing,
    hint: ViewOnceHintRule(
      stays: Duration(milliseconds: 3500),
      inOwnChat: false,
    ),
    picture: ViewOncePictureRules(
      hint: ViewOnceHintRule(stays: Duration(milliseconds: 3500), times: 3),
      timed: ViewOnceTimedRules(video: ViewOnceVideoEnd.playsThrough),
    ),
  );

  /// See the table.
  static const ViewOncePolicy ios = ViewOncePolicy(
    refusesRecorded: true,
    closesAtScreenshot: ViewOnceChats.personal,
    keepsAwake: true,
    consumes: ViewOnceConsume.playing,
    closesOutside: ViewOnceSide.both,
    hint: ViewOnceHintRule(
      delay: Duration(milliseconds: 300),
      stays: Duration(seconds: 3),
      times: 2,
    ),
    picture: ViewOncePictureRules(
      closesPlayedThrough: false,
      hint: ViewOnceHintRule(stays: Duration(seconds: 3), times: 2),
      timed: ViewOnceTimedRules(
        video: ViewOnceVideoEnd.lasts,
        marksWaiting: true,
      ),
    ),
  );

  /// See the table.
  static const ViewOncePolicy desktop = ViewOncePolicy(
    hidesFromScreenshots: true,
    takesKeys: true,
  );

  /// See the table.
  static const ViewOncePolicy web = ViewOncePolicy(
    place: ViewOncePlace.elsewhere,
  );

  /// Where it plays.
  final ViewOncePlace place;

  /// Whose items are not opened while the device's sound is off: they would
  /// be spent unheard.
  final ViewOnceSide refusesSilent;

  /// Whether nothing opens while the screen is being recorded.
  final bool refusesRecorded;

  /// In which chats a screenshot, or a recording of the screen that begins,
  /// closes the surface.
  final ViewOnceChats closesAtScreenshot;

  /// Whether the system is asked to keep the surface out of screenshots and
  /// recordings, through `ViewOnceDevice.guard`, which says where it can.
  final bool hidesFromScreenshots;

  /// Whether the screen stays on while the surface is open.
  final bool keepsAwake;

  /// What the sound of a voice message is filed as.
  final SoundKind voiceSound;

  /// What the sound of a round video is filed as.
  final SoundKind roundSound;

  /// Whether it plays on while the app is in the background.
  final bool playsInBackground;

  /// Whose items being played here opens: they lose their content by it, and
  /// `ContentOpened` is told of it.
  final ViewOnceSide counts;

  /// When an item that [counts] loses its content.
  final ViewOnceConsume consumes;

  /// Whose items a back asks about before it closes the surface.
  final ViewOnceSide asksOnBack;

  /// Whose items a press beside the message closes.
  final ViewOnceSide closesOutside;

  /// Whether the surface takes every key, so that no shortcut of the screen
  /// under it runs.
  final bool takesKeys;

  /// When it is told that the item plays once.
  final ViewOnceHintRule hint;

  /// What differs for a photo or a video.
  final ViewOncePictureRules picture;

  /// This policy with some parts replaced.
  ViewOncePolicy copyWith({
    ViewOncePlace? place,
    ViewOnceSide? refusesSilent,
    bool? refusesRecorded,
    ViewOnceChats? closesAtScreenshot,
    bool? hidesFromScreenshots,
    bool? keepsAwake,
    SoundKind? voiceSound,
    SoundKind? roundSound,
    bool? playsInBackground,
    ViewOnceSide? counts,
    ViewOnceConsume? consumes,
    ViewOnceSide? asksOnBack,
    ViewOnceSide? closesOutside,
    bool? takesKeys,
    ViewOnceHintRule? hint,
    ViewOncePictureRules? picture,
  }) => ViewOncePolicy(
    place: place ?? this.place,
    refusesSilent: refusesSilent ?? this.refusesSilent,
    refusesRecorded: refusesRecorded ?? this.refusesRecorded,
    closesAtScreenshot: closesAtScreenshot ?? this.closesAtScreenshot,
    hidesFromScreenshots: hidesFromScreenshots ?? this.hidesFromScreenshots,
    keepsAwake: keepsAwake ?? this.keepsAwake,
    voiceSound: voiceSound ?? this.voiceSound,
    roundSound: roundSound ?? this.roundSound,
    playsInBackground: playsInBackground ?? this.playsInBackground,
    counts: counts ?? this.counts,
    consumes: consumes ?? this.consumes,
    asksOnBack: asksOnBack ?? this.asksOnBack,
    closesOutside: closesOutside ?? this.closesOutside,
    takesKeys: takesKeys ?? this.takesKeys,
    hint: hint ?? this.hint,
    picture: picture ?? this.picture,
  );

  List<Object?> get _values => [
    place,
    refusesSilent,
    refusesRecorded,
    closesAtScreenshot,
    hidesFromScreenshots,
    keepsAwake,
    voiceSound,
    roundSound,
    playsInBackground,
    counts,
    consumes,
    asksOnBack,
    closesOutside,
    takesKeys,
    hint,
    picture,
  ];

  @override
  bool operator ==(Object other) =>
      other is ViewOncePolicy && listEquals(other._values, _values);

  @override
  int get hashCode => Object.hashAll(_values);
}
