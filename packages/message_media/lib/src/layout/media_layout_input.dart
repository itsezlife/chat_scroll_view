import 'dart:ui';

import 'package:chrome_foundation/chrome_foundation.dart' show ChromeWidthClass;
import 'package:content_model/content_model.dart';
import 'package:message_media/src/layout/media_corner_radii.dart';
import 'package:message_media/src/layout/media_layout_text.dart';
import 'package:message_media/src/layout/media_transcript.dart';
import 'package:meta/meta.dart';

/// Where a message's text sits against its media blocks.
///
/// For a caption, above is the message's `invertMedia`; for a link preview
/// message, the body sits above the card unless `invertMedia` puts the card
/// first.
enum MediaCaptionPosition {
  /// Text over the first block.
  above,

  /// Text under the last block.
  below,

  /// No text: the media fills the bubble.
  none,
}

/// The measured widths of chrome that sets a box's minimum width.
///
/// The host measures them with its own text styles; the policy adds its
/// paddings. Zero is "not shown".
@immutable
final class MediaLayoutChrome {
  /// Chrome widths; each defaults to not shown.
  const MediaLayoutChrome({
    this.timeWidth = 0,
    Size? timeLine,
    this.timeHeight = 0,
    this.infoBadgeWidth = 0,
    this.progressLabelWidth = 0,
    this.bubbleRadius = 17,
    this.bubbleCorners,
    this.hasFooterInfo = false,
  }) : assert(
         timeWidth >= 0 &&
             timeHeight >= 0 &&
             infoBadgeWidth >= 0 &&
             progressLabelWidth >= 0,
         'Chrome widths are not negative.',
       ),
       _timeLine = timeLine;

  /// No chrome measured, the default bubble radius.
  static const none = MediaLayoutChrome();

  /// The time text's width (the time pill's content).
  final double timeWidth;

  /// The size of the message's time as it stands on a line of text, with all
  /// that is after it there: the status and a failed message's badge, which a
  /// pill may have a slot of its own for (and [timeWidth] does not count).
  /// [timeWidth] by [timeHeight] unless given.
  Size get timeLine => _timeLine ?? Size(timeWidth, timeHeight);
  final Size? _timeLine;

  /// The time text's height, which sets the time pill's; 0 is the
  /// platform's default (`MediaTimePillPlacement.defaultTextHeight`).
  final double timeHeight;

  /// The video's duration / size badge text width.
  final double infoBadgeWidth;

  /// The width of the widest progress label a loading video or animation
  /// shows ("100%").
  final double progressLabelWidth;

  /// The bubble's corner radius, which picks the time pill's padding, and
  /// rounds every corner of its outline unless [bubbleCorners] says
  /// otherwise.
  final double bubbleRadius;

  /// The radius of each corner of the bubble's outline, physical (left and
  /// right as drawn); null when every corner is [bubbleRadius].
  ///
  /// A bubble inside a group of the same sender's draws its corners on the
  /// sender's side smaller than the others. Media at the bubble's edge
  /// follows each corner's own radius ([bubbleOutline]), so a box at a
  /// small corner is not rounder than the bubble around it.
  final MediaCornerRadii? bubbleCorners;

  /// The bubble's outline corners: [bubbleCorners], or [bubbleRadius] at
  /// each.
  MediaCornerRadii get bubbleOutline =>
      bubbleCorners ?? MediaCornerRadii.all(bubbleRadius);

  /// Whether the message shows views, a signature or the edited mark, which
  /// some platforms put on an extra line under a file stack.
  final bool hasFooterInfo;

  @override
  bool operator ==(Object other) =>
      other is MediaLayoutChrome &&
      other.timeWidth == timeWidth &&
      other.timeLine == timeLine &&
      other.timeHeight == timeHeight &&
      other.infoBadgeWidth == infoBadgeWidth &&
      other.progressLabelWidth == progressLabelWidth &&
      other.bubbleRadius == bubbleRadius &&
      other.bubbleCorners == bubbleCorners &&
      other.hasFooterInfo == hasFooterInfo;

  @override
  int get hashCode => Object.hash(
    timeWidth,
    timeLine,
    timeHeight,
    infoBadgeWidth,
    progressLabelWidth,
    bubbleRadius,
    bubbleCorners,
    hasFooterInfo,
  );
}

/// A link preview to lay out as a card block: the page, the message's
/// options for it, and what the card needs from the host.
@immutable
final class MediaLinkPreviewInput {
  /// The card of [page] with [options] in the message [messageId].
  const MediaLinkPreviewInput({
    required this.page,
    required this.messageId,
    this.options,
    this.buttonLabel,
    this.compact = false,
    this.textDirection = TextDirection.ltr,
  });

  /// The page.
  final LinkPreview page;

  /// The message's id, which the card's media item ids derive from
  /// (`MediaItemId.linkPreviewOf`).
  final String messageId;

  /// The message's preview options.
  final LinkPreviewOptions? options;

  /// The action button's label (for example an instant view); null draws
  /// no button. What the button does is the host's.
  final String? buttonLabel;

  /// Whether the host draws the chat in its compact layout (shorter
  /// descriptions; Android shows a photo small).
  final bool compact;

  /// The chat's direction: in a right-to-left chat the bar is on the right
  /// and, where the policy mirrors, the thumbnail on the left.
  final TextDirection textDirection;

  @override
  bool operator ==(Object other) =>
      other is MediaLinkPreviewInput &&
      other.page == page &&
      other.messageId == messageId &&
      other.options == options &&
      other.buttonLabel == buttonLabel &&
      other.compact == compact &&
      other.textDirection == textDirection;

  @override
  int get hashCode => Object.hash(
    page,
    messageId,
    options,
    buttonLabel,
    compact,
    textDirection,
  );
}

/// Everything the layout step reads: the items and the bubble they sit in.
///
/// Never a message: the items may come from one message or, later, from a
/// group of them.
@immutable
final class MediaLayoutInput {
  /// The input for [items] in a list [availableWidth] wide.
  MediaLayoutInput({
    required List<MediaItem> items,
    required this.availableWidth,
    required this.text,
    this.displaySize,
    this.widthClass,
    this.tabletMinSide,
    this.maxContentWidth,
    this.captionPosition = MediaCaptionPosition.none,
    this.captionWidth,
    this.linkPreview,
    this.isOutgoing = false,
    this.showsAvatar = false,
    this.hasSideButton = false,
    this.inBubble = true,
    this.joinedAbove = false,
    this.joinedBelow = false,
    this.headerAbove = false,
    this.reactionsBelow = false,
    this.chrome = MediaLayoutChrome.none,
    this.correlation = ChatCorrelation.none,
    this.listHeight,
    Map<MediaItemId, double> fileCaptionHeights = const {},
    Map<MediaItemId, MediaTranscript> transcripts = const {},
    Set<MediaItemId> playing = const {},
    this.keyboardUp = false,
    this.gutter = 0,
    this.textDirection = TextDirection.ltr,
    this.growthWidth,
  }) : assert(availableWidth >= 0, 'availableWidth is not negative.'),
       items = List.unmodifiable(items),
       fileCaptionHeights = Map.unmodifiable(fileCaptionHeights),
       transcripts = Map.unmodifiable(transcripts),
       playing = Set.unmodifiable(playing);

  /// The media items, in order.
  final List<MediaItem> items;

  /// The width of the list the bubble lives in.
  final double availableWidth;

  /// What the layout measures text with: build it with
  /// `MediaLayoutText.of` where the media view is built.
  final MediaLayoutText text;

  /// The screen's size; null reads as a square of [availableWidth].
  final Size? displaySize;

  /// The window's width class, as the host read it
  /// (`ChromeWidthClass.of(context)`, which honours a
  /// `ChromeWidthClassScope`'s landscape phone option); null derives it from
  /// [displaySize]. Only a sizing that follows the width class reads it
  /// (the web's, `MediaBoxSizing$Web`).
  final ChromeWidthClass? widthClass;

  /// [widthClass], or the class of [displaySize] (a square of
  /// [availableWidth] when that is unknown too).
  ChromeWidthClass get windowWidthClass =>
      widthClass ??
      ChromeWidthClass.fromSize(
        displaySize ?? Size(availableWidth, availableWidth),
      );

  /// The shorter side of a tablet's screen; null on a phone or a desktop.
  final double? tabletMinSide;

  /// The bubble's max content width; null is [availableWidth].
  final double? maxContentWidth;

  /// Where the message's text sits against the media.
  final MediaCaptionPosition captionPosition;

  /// The caption's laid-out width with its padding, when the host measured
  /// it; a policy that widens media for its caption reads it. For a message
  /// without items it is the widest of all the bubble holds beside the card:
  /// the text, and the name, the reactions or the time where they widen it.
  final double? captionWidth;

  /// The link preview drawn as a card block after the media, if any; none
  /// while its page is pending.
  final MediaLinkPreviewInput? linkPreview;

  /// Whether the message is outgoing (its time carries status checks).
  final bool isOutgoing;

  /// Whether an avatar sits beside the bubble.
  final bool showsAvatar;

  /// Whether a side button (share, go to) sits beside the bubble.
  final bool hasSideButton;

  /// Whether the media is drawn in a bubble.
  final bool inBubble;

  /// Whether the bubble is joined to the bubble above it.
  final bool joinedAbove;

  /// Whether the bubble is joined to the bubble below it.
  final bool joinedBelow;

  /// Whether a header (the sender's name, a forward or reply header) sits
  /// above the media in the bubble: the first block's top touches text.
  final bool headerAbove;

  /// Whether reactions sit under the media in the bubble: the media is not
  /// the bubble's bottom element, so the time leaves it.
  final bool reactionsBelow;

  /// Measured chrome widths.
  final MediaLayoutChrome chrome;

  /// The chat and message the layout's diagnostics events name.
  final ChatCorrelation correlation;

  /// The measured height of each file's own caption, by item: a file in a
  /// stack keeps a caption of its own under its row. The caption body is
  /// the host's text; the file stack reports where each one goes.
  final Map<MediaItemId, double> fileCaptionHeights;

  /// The transcribe button and the open transcript of each item that has
  /// the button (`MediaTranscripts`, or the host's own).
  final Map<MediaItemId, MediaTranscript> transcripts;

  /// The items a playback slot has now, playing or paused
  /// (`MediaPlayingBuilder`): a round video among them grows.
  final Set<MediaItemId> playing;

  /// Whether the keyboard is up, which some platforms keep a round video
  /// from growing under.
  final bool keyboardUp;

  /// The room beside the row's content on the sender's side, the avatar's:
  /// media that grows may take it (`MediaLayout.leading`). Only a host that
  /// moves the row's media by what it took gives any (`MediaRowRoom`).
  final double gutter;

  /// The direction of the row: it stands on the side text starts at, a
  /// message of the user's own on the other. The media itself is not mirrored.
  final TextDirection textDirection;

  /// The widest media that grows gets, the [gutter] with it; null is
  /// [availableWidth].
  final double? growthWidth;

  /// The height of the list the message is in, which an opening transcript
  /// is weighed against; null is [displayHeight].
  final double? listHeight;

  /// Whether the message has text next to its media.
  bool get hasText => captionPosition != MediaCaptionPosition.none;

  /// The screen's height, or [availableWidth] when it is unknown.
  double get displayHeight => displaySize?.height ?? availableWidth;

  /// The bubble's max content width.
  double get contentWidth => maxContentWidth ?? availableWidth;

  /// Whether the media blocks end the bubble: no text and no reactions
  /// under them.
  bool get mediaIsBottom =>
      captionPosition != MediaCaptionPosition.below && !reactionsBelow;

  /// Whether the link preview card is the bubble's bottom element, which
  /// moves the time under the card (its own line, or the card's bottom
  /// inset, by platform).
  bool get cardIsLast => linkPreview != null && mediaIsBottom;

  /// A copy with the given fields replaced.
  MediaLayoutInput copyWith({
    List<MediaItem>? items,
    double? availableWidth,
    MediaLayoutText? text,
    double? maxContentWidth,
    MediaCaptionPosition? captionPosition,
    double? captionWidth,
    bool? isOutgoing,
    bool? joinedAbove,
    bool? joinedBelow,
    bool? headerAbove,
    bool? reactionsBelow,
    MediaLayoutChrome? chrome,
    Map<MediaItemId, double>? fileCaptionHeights,
    Map<MediaItemId, MediaTranscript>? transcripts,
    double? listHeight,
    Set<MediaItemId>? playing,
    bool? keyboardUp,
    double? gutter,
    TextDirection? textDirection,
    double? growthWidth,
  }) => MediaLayoutInput(
    items: items ?? this.items,
    availableWidth: availableWidth ?? this.availableWidth,
    text: text ?? this.text,
    displaySize: displaySize,
    widthClass: widthClass,
    tabletMinSide: tabletMinSide,
    maxContentWidth: maxContentWidth ?? this.maxContentWidth,
    captionPosition: captionPosition ?? this.captionPosition,
    captionWidth: captionWidth ?? this.captionWidth,
    linkPreview: linkPreview,
    isOutgoing: isOutgoing ?? this.isOutgoing,
    showsAvatar: showsAvatar,
    hasSideButton: hasSideButton,
    inBubble: inBubble,
    joinedAbove: joinedAbove ?? this.joinedAbove,
    joinedBelow: joinedBelow ?? this.joinedBelow,
    headerAbove: headerAbove ?? this.headerAbove,
    reactionsBelow: reactionsBelow ?? this.reactionsBelow,
    chrome: chrome ?? this.chrome,
    correlation: correlation,
    fileCaptionHeights: fileCaptionHeights ?? this.fileCaptionHeights,
    transcripts: transcripts ?? this.transcripts,
    listHeight: listHeight ?? this.listHeight,
    playing: playing ?? this.playing,
    keyboardUp: keyboardUp ?? this.keyboardUp,
    gutter: gutter ?? this.gutter,
    textDirection: textDirection ?? this.textDirection,
    growthWidth: growthWidth ?? this.growthWidth,
  );

  @override
  bool operator ==(Object other) =>
      other is MediaLayoutInput &&
      _listEquals(other.items, items) &&
      other.availableWidth == availableWidth &&
      other.text == text &&
      other.displaySize == displaySize &&
      other.widthClass == widthClass &&
      other.tabletMinSide == tabletMinSide &&
      other.maxContentWidth == maxContentWidth &&
      other.captionPosition == captionPosition &&
      other.captionWidth == captionWidth &&
      other.linkPreview == linkPreview &&
      other.isOutgoing == isOutgoing &&
      other.showsAvatar == showsAvatar &&
      other.hasSideButton == hasSideButton &&
      other.inBubble == inBubble &&
      other.joinedAbove == joinedAbove &&
      other.joinedBelow == joinedBelow &&
      other.headerAbove == headerAbove &&
      other.reactionsBelow == reactionsBelow &&
      other.chrome == chrome &&
      other.correlation == correlation &&
      _mapEquals(other.fileCaptionHeights, fileCaptionHeights) &&
      _mapEquals(other.transcripts, transcripts) &&
      other.listHeight == listHeight &&
      other.playing.length == playing.length &&
      other.playing.containsAll(playing) &&
      other.keyboardUp == keyboardUp &&
      other.gutter == gutter &&
      other.textDirection == textDirection &&
      other.growthWidth == growthWidth;

  @override
  int get hashCode => Object.hashAll([
    Object.hashAll(items),
    availableWidth,
    text,
    displaySize,
    widthClass,
    tabletMinSide,
    maxContentWidth,
    captionPosition,
    captionWidth,
    linkPreview,
    isOutgoing,
    showsAvatar,
    hasSideButton,
    inBubble,
    joinedAbove,
    joinedBelow,
    headerAbove,
    reactionsBelow,
    chrome,
    correlation,
    Object.hashAllUnordered(
      fileCaptionHeights.entries.map((e) => Object.hash(e.key, e.value)),
    ),
    Object.hashAllUnordered(
      transcripts.entries.map((e) => Object.hash(e.key, e.value)),
    ),
    listHeight,
    Object.hashAllUnordered(playing),
    keyboardUp,
    gutter,
    textDirection,
    growthWidth,
  ]);

  static bool _mapEquals<T>(Map<MediaItemId, T> a, Map<MediaItemId, T> b) {
    if (a.length != b.length) return false;
    for (final MapEntry(:key, :value) in a.entries) {
      if (b[key] != value) return false;
    }
    return true;
  }

  static bool _listEquals(List<MediaItem> a, List<MediaItem> b) {
    if (a.length != b.length) return false;
    for (var i = 0; i < a.length; i++) {
      if (a[i] != b[i]) return false;
    }
    return true;
  }
}
