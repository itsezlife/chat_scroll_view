import 'package:flutter/animation.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/painting.dart';
import 'package:message_media/src/layout/media_transcript.dart';
import 'package:message_media/src/motion/media_outline_run.dart';

/// Where a row's transcript stands, against a caption of the item's own.
///
/// The text always runs under the whole row, at
/// [MediaTranscriptType.insets]; a message's own caption comes after the
/// media either way.
enum MediaTranscriptPlace {
  /// Where a caption would, and before one.
  captionSlot,

  /// Under the waveform, as part of the row.
  underWaveform,

  /// After the row and its caption, in the bubble.
  afterRow,
}

/// Where a transcript's text can be selected.
enum MediaTranscriptSelection {
  /// Nowhere: the message's Copy takes all of it.
  none,

  /// In the message menu's preview.
  menuPreview,

  /// Where it stands, with the pointer.
  inPlace,
}

/// The tint that follows the word being said over an open transcript.
@immutable
final class MediaWordHighlight {
  /// A tint that comes in [appear] and moves to the next word in [slide].
  const MediaWordHighlight({
    required this.appear,
    required this.slide,
    this.curve = Curves.easeOutQuint,
    this.opacity = 0.2,
    this.startScale = 0.75,
    this.slideDip = 0.2,
    this.radius = 4,
  });

  /// How long it takes to come and to go.
  final Duration appear;

  /// How long it takes from one word to the next while the position is held.
  final Duration slide;

  /// The pace of both.
  final Curve curve;

  /// Its opacity over the row's colour.
  final double opacity;

  /// Its size as it comes and as it has gone.
  final double startScale;

  /// How much smaller it is half way to another word.
  final double slideDip;

  /// The radius of its corners.
  final double radius;

  @override
  bool operator ==(Object other) =>
      other is MediaWordHighlight &&
      other.appear == appear &&
      other.slide == slide &&
      other.curve == curve &&
      other.opacity == opacity &&
      other.startScale == startScale &&
      other.slideDip == slideDip &&
      other.radius == radius;

  @override
  int get hashCode =>
      Object.hash(appear, slide, curve, opacity, startScale, slideDip, radius);
}

/// How the transcribe button and the text it opens move.
@immutable
final class MediaTranscriptMotion {
  /// Motion of the given parts.
  const MediaTranscriptMotion({
    this.run = const MediaOutlineRun.breathing(),
    this.change = const Duration(milliseconds: 250),
    this.changeCurve = Curves.easeOutQuint,
    this.turn = const Duration(milliseconds: 317),
    this.text = const Duration(milliseconds: 250),
  });

  /// How the stroke runs round the box while the transcript is made.
  final MediaOutlineRun run;

  /// How long the stroke and the lock take to come and to go.
  final Duration change;

  /// Their pace.
  final Curve changeCurve;

  /// How long the picture takes from closed to open.
  final Duration turn;

  /// How long an opened text takes to come in.
  final Duration text;

  @override
  bool operator ==(Object other) =>
      other is MediaTranscriptMotion &&
      other.run == run &&
      other.change == change &&
      other.changeCurve == changeCurve &&
      other.turn == turn &&
      other.text == text;

  @override
  int get hashCode => Object.hash(run, change, changeCurve, turn, text);
}

/// The type of an open transcript, and its place under the row's controls.
@immutable
final class MediaTranscriptType {
  /// Type of the given parts.
  const MediaTranscriptType({
    this.size = 16,
    this.insets = const EdgeInsets.fromLTRB(11, 0, 11, 9),
    this.timeGap = 6,
    this.noticeScale = 0.8,
    this.noticeTint = 0.6,
  });

  /// The font size.
  final double size;

  /// The room round the text: from the row's sides, from the row's controls
  /// above it, and below it.
  final EdgeInsets insets;

  /// The least room between the last line and the message's time beside it;
  /// with less, the time has a line of its own.
  final double timeGap;

  /// The size of a notice, a share of [size].
  final double noticeScale;

  /// The opacity of a notice over the message's text colour.
  final double noticeTint;

  /// The style over [base] of a transcript, or of a notice in its place.
  TextStyle over(TextStyle base, {bool notice = false}) =>
      base.copyWith(fontSize: notice ? size * noticeScale : size);

  @override
  bool operator ==(Object other) =>
      other is MediaTranscriptType &&
      other.size == size &&
      other.insets == insets &&
      other.timeGap == timeGap &&
      other.noticeScale == noticeScale &&
      other.noticeTint == noticeTint;

  @override
  int get hashCode =>
      Object.hash(size, insets, timeGap, noticeScale, noticeTint);
}

/// The transcribe button's box and the place of the text it opens, per
/// platform; `MediaRowPolicy` has the table.
@immutable
final class MediaTranscriptLook {
  /// A look of the given parts.
  const MediaTranscriptLook({
    required this.place,
    this.button = const Size(30, 30),
    this.radius = 8,
    this.touchOutset = 0,
    this.room = 34,
    this.outline = 1.5,
    this.shortestLoad = Duration.zero,
    this.selection = MediaTranscriptSelection.none,
    this.copiedWithMessage = true,
    this.keepsTopAbove,
    this.highlight,
    this.type = const MediaTranscriptType(),
    this.motion = const MediaTranscriptMotion(),
    this.glyphExtent = 26,
    this.lockAt = const Offset(18, 12),
    this.showsFailure = true,
    this.showsDownload = true,
  });

  /// Android's; see `MediaRowPolicy`.
  static const MediaTranscriptLook android = MediaTranscriptLook(
    place: MediaTranscriptPlace.captionSlot,
    button: Size(30, 24),
    touchOutset: 8,
    shortestLoad: Duration(milliseconds: 350),
    keepsTopAbove: 0.2,
    highlight: MediaWordHighlight(
      appear: Duration(milliseconds: 220),
      slide: Duration(milliseconds: 160),
    ),
  );

  /// iOS's; see `MediaRowPolicy`.
  static const MediaTranscriptLook ios = MediaTranscriptLook(
    place: MediaTranscriptPlace.underWaveform,
    radius: 10,
    selection: MediaTranscriptSelection.menuPreview,
    keepsTopAbove: 0,
    type: MediaTranscriptType(
      size: 17,
      insets: EdgeInsets.fromLTRB(12, 1, 12, 8),
    ),
  );

  /// The desktop's; see `MediaRowPolicy`.
  static const MediaTranscriptLook desktop = MediaTranscriptLook(
    place: MediaTranscriptPlace.underWaveform,
    button: Size(28, 22),
    radius: 4,
    room: 38,
    selection: MediaTranscriptSelection.inPlace,
    type: MediaTranscriptType(
      size: 13,
      insets: EdgeInsets.fromLTRB(11, 0, 11, 8),
    ),
    glyphExtent: 22,
    lockAt: Offset(16, 11),
  );

  /// The web's; see `MediaRowPolicy`.
  static const MediaTranscriptLook web = MediaTranscriptLook(
    place: MediaTranscriptPlace.afterRow,
    button: Size(32, 24),
    radius: 5,
    room: 36,
    selection: MediaTranscriptSelection.inPlace,
    copiedWithMessage: false,
    keepsTopAbove: 0,
    type: MediaTranscriptType(insets: EdgeInsets.fromLTRB(8, 4, 8, 12)),
    motion: MediaTranscriptMotion(run: MediaOutlineRun.steady()),
    glyphExtent: 24,
  );

  /// Where the text stands.
  final MediaTranscriptPlace place;

  /// The button's box.
  final Size button;

  /// The radius of the box's corners.
  final double radius;

  /// How far around the box a touch still counts.
  final double touchOutset;

  /// What the button takes from the waveform's width, or adds to a row whose
  /// waveform has a width of its own.
  final double room;

  /// The stroke that runs round the box while the transcript is made.
  final double outline;

  /// The least time the button is seen at work.
  final Duration shortestLoad;

  /// Where the text can be selected.
  final MediaTranscriptSelection selection;

  /// Whether the message's Copy takes an open transcript.
  final bool copiedWithMessage;

  /// The share of the list above which an opening text keeps the row's top
  /// where it is, or null when the list moves as for any growing row.
  final double? keepsTopAbove;

  /// The tint over the word being said, or null for none.
  final MediaWordHighlight? highlight;

  /// The text's type and its place in the row.
  final MediaTranscriptType type;

  /// How the button and the text move.
  final MediaTranscriptMotion motion;

  /// The side of the box the button's picture is drawn in.
  final double glyphExtent;

  /// Where the lock is in that box, its middle, when the box is 26 large.
  final Offset lockAt;

  /// Whether a transcript that could not be made says so in its place.
  final bool showsFailure;

  /// Whether its place says that the model it needs arrives, and how much of it
  /// is there. The button works all the while either way.
  final bool showsDownload;

  /// What the message's Copy takes: [caption], with an open [transcript]
  /// after it on a paragraph of its own where the look says so
  /// ([copiedWithMessage]); null when there is nothing.
  String? copyOf({String? caption, MediaTranscript? transcript}) {
    final parts = [
      if (caption != null && caption.isNotEmpty) caption,
      if (copiedWithMessage) ?transcript?.copied,
    ];
    return parts.isEmpty ? null : parts.join('\n\n');
  }

  /// Whether the row keeps its top as a text [height] high opens in a list
  /// [listHeight] high.
  bool keepsTop(double height, {required double listHeight}) =>
      switch (keepsTopAbove) {
        null => false,
        final share => height > listHeight * share,
      };

  /// This look with some parts replaced; [keepsTopAbove] and [highlight] are
  /// cleared with [replaceKeepsTopAbove] and [replaceHighlight].
  MediaTranscriptLook copyWith({
    MediaTranscriptPlace? place,
    Size? button,
    double? radius,
    double? touchOutset,
    double? room,
    double? outline,
    Duration? shortestLoad,
    MediaTranscriptSelection? selection,
    bool? copiedWithMessage,
    double? keepsTopAbove,
    bool replaceKeepsTopAbove = false,
    MediaWordHighlight? highlight,
    bool replaceHighlight = false,
    MediaTranscriptType? type,
    MediaTranscriptMotion? motion,
    double? glyphExtent,
    Offset? lockAt,
    bool? showsFailure,
    bool? showsDownload,
  }) => MediaTranscriptLook(
    place: place ?? this.place,
    button: button ?? this.button,
    radius: radius ?? this.radius,
    touchOutset: touchOutset ?? this.touchOutset,
    room: room ?? this.room,
    outline: outline ?? this.outline,
    shortestLoad: shortestLoad ?? this.shortestLoad,
    selection: selection ?? this.selection,
    copiedWithMessage: copiedWithMessage ?? this.copiedWithMessage,
    keepsTopAbove: replaceKeepsTopAbove
        ? keepsTopAbove
        : keepsTopAbove ?? this.keepsTopAbove,
    highlight: replaceHighlight ? highlight : highlight ?? this.highlight,
    type: type ?? this.type,
    motion: motion ?? this.motion,
    glyphExtent: glyphExtent ?? this.glyphExtent,
    lockAt: lockAt ?? this.lockAt,
    showsFailure: showsFailure ?? this.showsFailure,
    showsDownload: showsDownload ?? this.showsDownload,
  );

  List<Object?> get _values => [
    place,
    button,
    radius,
    touchOutset,
    room,
    outline,
    shortestLoad,
    selection,
    copiedWithMessage,
    keepsTopAbove,
    highlight,
    type,
    motion,
    glyphExtent,
    lockAt,
    showsFailure,
    showsDownload,
  ];

  @override
  bool operator ==(Object other) =>
      other is MediaTranscriptLook && listEquals(other._values, _values);

  @override
  int get hashCode => Object.hashAll(_values);
}
