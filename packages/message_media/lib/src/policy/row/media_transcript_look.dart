import 'dart:ui' show Size;

import 'package:flutter/foundation.dart';

/// Where a row's transcript stands.
enum MediaTranscriptPlace {
  /// Where the message's caption would.
  captionSlot,

  /// Under the waveform, inside the row.
  underWaveform,

  /// After the row, in the bubble.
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
  const MediaWordHighlight({required this.appear, required this.slide});

  /// How long it takes to come and to go.
  final Duration appear;

  /// How long it takes from one word to the next.
  final Duration slide;

  @override
  bool operator ==(Object other) =>
      other is MediaWordHighlight &&
      other.appear == appear &&
      other.slide == slide;

  @override
  int get hashCode => Object.hash(appear, slide);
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
  );

  /// The desktop's; see `MediaRowPolicy`.
  static const MediaTranscriptLook desktop = MediaTranscriptLook(
    place: MediaTranscriptPlace.underWaveform,
    button: Size(28, 22),
    radius: 4,
    room: 38,
    selection: MediaTranscriptSelection.inPlace,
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
  ];

  @override
  bool operator ==(Object other) =>
      other is MediaTranscriptLook && listEquals(other._values, _values);

  @override
  int get hashCode => Object.hashAll(_values);
}
