import 'dart:ui' show Offset, Rect;

import 'package:chrome_foundation/chrome_foundation.dart'
    show ChromeInputClass, ChromeWidthClass;
import 'package:content_model/content_model.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/scheduler.dart' show SchedulerBinding;
import 'package:message_media/src/diagnostics/media_op.dart';
import 'package:message_media/src/layout/media_corner_radii.dart';
import 'package:message_media/src/policy/row/media_volume_start.dart';

/// A rect of one media item in global coordinates, or null where there is
/// none: the one-shot send origin an outgoing item was picked from (null
/// when there is none or it was already handed out), or a mounted view's
/// answer to where one of its items is drawn (null for one it does not
/// show).
///
/// Declared here so that the host wires its outbox's `takeSendOrigin` in one
/// line and neither package depends on the other.
typedef MediaItemRect = Rect? Function(MediaItemId id);

/// Where a media item's picture is drawn now, as a viewer's flight starts
/// and lands on it: its rectangle and its corners in global coordinates
/// (a surface drawn zoomed answers them zoomed), and whether the picture
/// shows whole inside the rectangle (a box that bars a picture of another
/// aspect) rather than covering it.
///
/// A picture shown whole touches at most two opposite sides of its box,
/// never a corner, so it has no corners of its own: [radii] is square
/// then.
@immutable
final class MediaItemPlace {
  /// A picture drawn in [rect] with [radii].
  const MediaItemPlace(
    this.rect, {
    this.radii = MediaCornerRadii.zero,
    this.whole = false,
  });

  /// The picture's box (a file row's box, not the row), global.
  final Rect rect;

  /// Each corner of the picture as it is drawn.
  final MediaCornerRadii radii;

  /// Whether the picture shows whole inside [rect], barred.
  final bool whole;

  @override
  bool operator ==(Object other) =>
      other is MediaItemPlace &&
      other.rect == rect &&
      other.radii == radii &&
      other.whole == whole;

  @override
  int get hashCode => Object.hash(rect, radii, whole);

  @override
  String toString() => 'MediaItemPlace($rect, $radii, whole: $whole)';
}

/// A mounted view's answer to where one of its items is drawn, or null for
/// one it does not show.
typedef MediaItemPlaceLookup = MediaItemPlace? Function(MediaItemId id);

/// A mounted view's rounds and videos, each with its top on screen.
@internal
typedef MediaStartLookup =
    Iterable<({double top, MediaStartCandidate candidate})> Function();

/// How far a video was watched: where its player stood as the viewer left
/// it, out of its running time.
@immutable
final class MediaWatchPosition {
  /// A video left at [position] of [duration].
  const MediaWatchPosition({required this.position, required this.duration});

  /// Where the player stood.
  final Duration position;

  /// The video's running time.
  final Duration duration;

  /// The share watched, 0 to 1; 0 for a video of no running time.
  double get fraction => duration <= Duration.zero
      ? 0
      : (position.inMicroseconds / duration.inMicroseconds).clamp(0.0, 1.0);

  @override
  bool operator ==(Object other) =>
      other is MediaWatchPosition &&
      other.position == position &&
      other.duration == duration;

  @override
  int get hashCode => Object.hash(MediaWatchPosition, position, duration);

  @override
  String toString() => 'MediaWatchPosition($position of $duration)';
}

/// What the chat remembers about one media item.
@immutable
final class MediaItemState {
  /// An item's state; the default is a fresh item, spoiler hidden, not under
  /// the viewer.
  const MediaItemState({
    this.spoilerRevealed = false,
    this.viewerHidden = false,
    this.viewerCovered = false,
    this.overlaysLanded = false,
    this.watched,
    this.transcriptOpen = false,
  });

  /// Whether the viewer revealed the item's spoiler.
  final bool spoilerRevealed;

  /// Whether the media viewer's copy of the item stands over its cell: the
  /// cell draws neither its picture nor its overlays, so the two are never
  /// seen at once.
  final bool viewerHidden;

  /// Whether the media viewer shows the item: the cell's overlays (status
  /// control, badge, options, the host's time) are gone while the picture
  /// may stay.
  final bool viewerCovered;

  /// Whether the viewer that covered the item last brought its overlays back
  /// with the picture: they stand at once, and do not fade in.
  final bool overlaysLanded;

  /// How far the item was watched in the viewer, or null when it was not
  /// (or is no video); a video's cell draws it along its bottom edge where
  /// the platform does (`MediaChromeSlots.watchBar`).
  final MediaWatchPosition? watched;

  /// Whether the item's transcript is open under its row.
  final bool transcriptOpen;

  /// Whether the cell's overlays show: the item is neither hidden nor
  /// covered by the viewer.
  bool get overlaysShown => !viewerHidden && !viewerCovered;

  /// A copy with the given values replaced.
  MediaItemState copyWith({
    bool? spoilerRevealed,
    bool? viewerHidden,
    bool? viewerCovered,
    bool? overlaysLanded,
    bool? transcriptOpen,
  }) => MediaItemState(
    spoilerRevealed: spoilerRevealed ?? this.spoilerRevealed,
    viewerHidden: viewerHidden ?? this.viewerHidden,
    viewerCovered: viewerCovered ?? this.viewerCovered,
    overlaysLanded: overlaysLanded ?? this.overlaysLanded,
    watched: watched,
    transcriptOpen: transcriptOpen ?? this.transcriptOpen,
  );

  @override
  bool operator ==(Object other) =>
      other is MediaItemState &&
      other.spoilerRevealed == spoilerRevealed &&
      other.viewerHidden == viewerHidden &&
      other.viewerCovered == viewerCovered &&
      other.overlaysLanded == overlaysLanded &&
      other.watched == watched &&
      other.transcriptOpen == transcriptOpen;

  @override
  int get hashCode => Object.hash(
    MediaItemState,
    spoilerRevealed,
    viewerHidden,
    viewerCovered,
    overlaysLanded,
    watched,
    transcriptOpen,
  );
}

/// What a chat's media items remember while it is open: `MediaItemId` to
/// [MediaItemState] (a spoiler revealed, the viewer over an item, how far a
/// video was watched, a transcript open).
///
/// Headless and not persisted: a new state starts with every spoiler hidden,
/// so re-entering a chat hides them again. The host owns one per chat and
/// disposes it; a disposed state asserts on use. Cells reach it through
/// `MessageMediaStateScope`.
final class MessageMediaState {
  /// A state with every item at its default.
  ///
  /// [sendOrigin] is the host's one-shot lookup of an outgoing item's origin
  /// rect (usually its outbox's `takeSendOrigin`).
  MessageMediaState({MediaItemRect? sendOrigin}) : _sendOrigin = sendOrigin;

  final MediaItemRect? _sendOrigin;
  final Map<MediaItemId, ValueNotifier<MediaItemState>> _items = {};
  final Map<MediaItemId, Offset> _revealOrigins = {};
  final Set<MediaItemId> _sent = {};
  final List<MediaItemPlaceLookup> _origins = [];
  final List<MediaStartLookup> _starts = [];
  bool _disposed = false;
  ({ChromeWidthClass width, ChromeInputClass input})? _$webClasses;

  /// The state of [id]; notifies only when that item's state changes.
  ///
  /// Items are independent: a change to another id does not notify it.
  ValueListenable<MediaItemState> of(MediaItemId id) {
    _assertAlive();
    return _notifier(id);
  }

  /// Whether the spoiler of [id] is revealed.
  bool isSpoilerRevealed(MediaItemId id) {
    _assertAlive();
    return _items[id]?.value.spoilerRevealed ?? false;
  }

  /// Reveals the spoiler of [id]; revealing a revealed one does nothing.
  ///
  /// [at] is where the reveal starts in the item's cell (the touch point,
  /// in the cell's coordinates); the cell takes it once
  /// ([takeRevealOrigin]) and starts from its centre without one.
  void revealSpoiler(MediaItemId id, {Offset? at}) {
    _assertAlive();
    final notifier = _notifier(id);
    if (notifier.value.spoilerRevealed) return;
    if (at case final origin?) _revealOrigins[id] = origin;
    notifier.value = notifier.value.copyWith(spoilerRevealed: true);
  }

  /// Whether the media viewer's copy of [id] stands over its cell.
  bool isViewerHidden(MediaItemId id) {
    _assertAlive();
    return _items[id]?.value.viewerHidden ?? false;
  }

  /// Hides or shows [id]'s cell under the media viewer: hidden while the
  /// viewer's copy stands over it (from the open's first frame, on the item
  /// the viewer pages to, until the close lands). The cell's picture and
  /// overlays go at once; on show the picture is back at once and the
  /// overlays fade in.
  ///
  /// The host's viewer bridge calls it by item id, so the hidden cell
  /// follows the item the viewer shows. A viewer may outlive the chat: on a
  /// disposed state it does nothing.
  void setViewerHidden(MediaItemId id, {required bool hidden}) {
    if (_disposed) return;
    final notifier = _notifier(id);
    notifier.value = notifier.value.copyWith(viewerHidden: hidden);
  }

  /// Marks [id] as the item the media viewer shows ([covered]) or no longer
  /// shows: the cell's overlays are gone while it is covered and fade back
  /// in after, or stand at once when the viewer [landed] them with the picture.
  /// On a disposed state it does nothing, as [setViewerHidden].
  void setViewerCovered(
    MediaItemId id, {
    required bool covered,
    bool landed = false,
  }) {
    if (_disposed) return;
    final notifier = _notifier(id);
    notifier.value = notifier.value.copyWith(
      viewerCovered: covered,
      overlaysLanded: !covered && landed,
    );
  }

  /// How far [id] was watched, or null when it was not.
  MediaWatchPosition? watchedOf(MediaItemId id) {
    _assertAlive();
    return _items[id]?.value.watched;
  }

  /// Records how far [id] was watched (null forgets it): the host's viewer
  /// calls it as it leaves a video, and the item's cell redraws its watch
  /// progress. Kept while the chat is open, as the rest of the state; on a
  /// disposed state (a viewer that outlived the chat) it does nothing.
  void setWatched(MediaItemId id, MediaWatchPosition? watched) {
    if (_disposed) return;
    final notifier = _notifier(id);
    final value = notifier.value;
    notifier.value = MediaItemState(
      spoilerRevealed: value.spoilerRevealed,
      viewerHidden: value.viewerHidden,
      viewerCovered: value.viewerCovered,
      overlaysLanded: value.overlaysLanded,
      watched: watched,
      transcriptOpen: value.transcriptOpen,
    );
  }

  /// Whether the transcript of [id] is open.
  bool isTranscriptOpen(MediaItemId id) {
    _assertAlive();
    return _items[id]?.value.transcriptOpen ?? false;
  }

  /// Opens or closes the transcript of [id]. Kept while the chat is open; a
  /// host that keeps it longer (`TranscriptionPolicy.keepsOpen`) sets it
  /// again when it builds the chat's state.
  void setTranscriptOpen(MediaItemId id, {required bool open}) {
    if (_disposed) return;
    final notifier = _notifier(id);
    notifier.value = notifier.value.copyWith(transcriptOpen: open);
  }

  /// Hands out the origin [revealSpoiler] was given for [id] once, or null.
  Offset? takeRevealOrigin(MediaItemId id) {
    _assertAlive();
    return _revealOrigins.remove(id);
  }

  /// The user just sent [id], a voice message: its bars come in when its
  /// row is first drawn.
  void noteSent(MediaItemId id) {
    _assertAlive();
    _sent.add(id);
  }

  /// Whether [noteSent] told of [id], once.
  bool takeSent(MediaItemId id) {
    _assertAlive();
    return _sent.remove(id);
  }

  /// Hands out the send origin of [id] once, or null when there is none.
  ///
  /// Asks the host's lookup, which forgets the origin it returns.
  Rect? takeSendOrigin(MediaItemId id) {
    _assertAlive();
    return _sendOrigin?.call(id);
  }

  /// Where [id] is drawn now, in global coordinates, or null when no
  /// mounted view of this chat shows it (scrolled away, never shown).
  ///
  /// Asks the views that showed themselves through [attachOrigins], the
  /// latest first, so a row recycled and mounted again answers.
  Rect? rectOf(MediaItemId id) => placeOf(id)?.rect;

  /// Where [id]'s picture is drawn now, with its corners, or null when no
  /// mounted view of this chat shows it: what a viewer's flight leaves from
  /// and lands on, read again on each frame of it.
  ///
  /// Asks the views that showed themselves through [attachOrigins], the
  /// latest first, so a row recycled and mounted again answers.
  MediaItemPlace? placeOf(MediaItemId id) {
    _assertAlive();
    for (final lookup in _origins.reversed) {
      if (lookup(id) case final place?) return place;
    }
    return null;
  }

  /// The rounds and videos of this chat that are on screen or near it, from
  /// the top down, for `MediaVolumeStart.choose`.
  Iterable<MediaStartCandidate> startCandidates() {
    _assertAlive();
    final found = [for (final lookup in _starts) ...lookup()]
      ..sort((a, b) => a.top.compareTo(b.top));
    return [for (final it in found) it.candidate];
  }

  /// Adds a mounted view's answer to [startCandidates]; [detachStarts]
  /// removes it.
  @internal
  void attachStarts(MediaStartLookup lookup) {
    if (_disposed || _starts.contains(lookup)) return;
    _starts.add(lookup);
  }

  /// Removes a lookup [attachStarts] added.
  @internal
  void detachStarts(MediaStartLookup lookup) => _starts.remove(lookup);

  /// Adds a mounted view's lookup to [placeOf]; [detachOrigins] removes it.
  @internal
  void attachOrigins(MediaItemPlaceLookup lookup) {
    if (_disposed || _origins.contains(lookup)) return;
    _origins.add(lookup);
  }

  /// Removes a lookup [attachOrigins] added.
  @internal
  void detachOrigins(MediaItemPlaceLookup lookup) => _origins.remove(lookup);

  /// Notes the window's width class and the input class a web view of this
  /// chat was built under, and reports a change from the last ones noted
  /// (`media` / `webClassChanged`, with [chatId]) after the frame.
  ///
  /// Every view of the chat notes them on each build, and a resize rebuilds
  /// them all, so the state keeps what it last saw: one report per change,
  /// not one per view or per frame. The first note reports nothing, there
  /// being nothing it changed from. The report waits for the frame's end:
  /// a build reports nothing of its own.
  @internal
  void noteWebClasses(
    ChromeWidthClass width,
    ChromeInputClass input, {
    String? chatId,
  }) {
    if (_disposed) return;
    final last = _$webClasses;
    _$webClasses = (width: width, input: input);
    if (last == null || (last.width == width && last.input == input)) return;
    SchedulerBinding.instance.addPostFrameCallback((_) {
      if (_disposed) return;
      ChatDiagnostics.current.emit(
        ChatEventLevel.debug,
        ChatEventCategory.media,
        MediaOp.webClassChanged,
        correlation: ChatCorrelation(chatId: chatId),
        fields: () => {
          'from': last.width.name,
          'to': width.name,
          'input': input.name,
        },
      );
    });
  }

  /// Releases the item notifiers; the state is unusable afterwards.
  void dispose() {
    if (_disposed) return;
    _disposed = true;
    for (final notifier in _items.values) {
      notifier.dispose();
    }
    _items.clear();
    _revealOrigins.clear();
    _origins.clear();
    _starts.clear();
  }

  ValueNotifier<MediaItemState> _notifier(MediaItemId id) =>
      _items.putIfAbsent(id, () => ValueNotifier(const MediaItemState()));

  void _assertAlive() {
    assert(!_disposed, 'MessageMediaState was disposed.');
  }
}
