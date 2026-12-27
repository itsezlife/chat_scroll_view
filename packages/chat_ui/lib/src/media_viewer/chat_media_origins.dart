import 'dart:ui' as ui show Image;
import 'dart:ui' show Radius, Rect;

import 'package:chat_ui/src/media_viewer/chat_media_gallery.dart';
import 'package:content_model/content_model.dart';
import 'package:flutter/painting.dart' show BorderRadius, BoxFit;
import 'package:message_media/message_media.dart';
import 'package:mpx_ui/mpx_ui.dart';

/// The viewer's link to the chat for a [ChatMediaGallery]: each page's
/// origin is its entry's cell wherever in the chat it is mounted, and the
/// entry the viewer shows is hidden and covered in the chat's media state,
/// by its item's id.
///
/// The viewer's indexes are the gallery's at the moment of each call, so an
/// index is resolved to its entry when it is asked about; across a change
/// of the gallery the viewer tells the old indexes shown and the new ones
/// hidden, and both resolve right.
///
/// - [originOf] asks the chat's media state, which every mounted view of
///   the chat answers for, then the request the cell opened with; the
///   tapped item falls back to its rectangle at the tap. An entry whose
///   cell is not mounted has no origin: the viewer fades out on it.
/// - Each origin is cut to the chat's visible band ([visibleBand]), so the
///   flight shows only where the chat shows its cells: under its header and
///   above its composer.
/// - [reveal] does nothing: closing never scrolls the chat.
final class ChatMediaOrigins implements OriginBridge {
  /// The origins of [gallery]'s entries in the chat whose media state is
  /// [state], with [request] (the cell's) as the fallback, each cut to
  /// [visibleBand] when the host gives one. With [landsOverlays] the viewer
  /// brings a cell's overlays back with its picture.
  ChatMediaOrigins({
    required ChatMediaGallery gallery,
    MessageMediaState? state,
    MediaViewerRequest? request,
    Rect? Function()? visibleBand,
    bool Function()? landsOverlays,
  }) : _gallery = gallery,
       _state = state,
       _request = request,
       _visibleBand = visibleBand,
       _landsOverlays = landsOverlays;

  final ChatMediaGallery _gallery;
  final MessageMediaState? _state;
  final MediaViewerRequest? _request;
  final bool Function()? _landsOverlays;

  /// Where the chat shows its messages now, in global coordinates as drawn
  /// (under its header, above its composer, zoomed with the chat), read on
  /// every frame of the flight; nothing cuts the flight when null.
  final Rect? Function()? _visibleBand;

  // Every item this bridge hid or covered, so [release] gives each back
  // even when its entry has left the gallery.
  final Set<MediaItemId> _$hidden = {};
  final Set<MediaItemId> _$covered = {};

  MediaItemId? _idAt(int index) => _gallery.entryAt(index)?.id;

  @override
  GalleryOrigin? originOf(int index) {
    final id = _idAt(index);
    if (id == null) return null;
    final clip = _visibleBand?.call();
    if (_state?.placeOf(id) case final place?) return _originAt(place, clip);
    return switch (_requestRectOf(_request, id)) {
      final rect? => GalleryOrigin(rect: rect, clip: clip),
      null => null,
    };
  }

  // The cell as the flight leaves and lands on it: its corners, each its
  // own, and whether it crops the picture or shows it whole. Without them
  // the flight starts square over a round cell and lands square on it.
  static GalleryOrigin _originAt(MediaItemPlace place, Rect? clip) {
    final radii = place.radii;
    return GalleryOrigin(
      rect: place.rect,
      clip: clip,
      radius: BorderRadius.only(
        topLeft: Radius.circular(radii.topLeft),
        topRight: Radius.circular(radii.topRight),
        bottomLeft: Radius.circular(radii.bottomLeft),
        bottomRight: Radius.circular(radii.bottomRight),
      ),
      fit: place.whole ? BoxFit.contain : BoxFit.cover,
    );
  }

  static Rect? _requestRectOf(MediaViewerRequest? request, MediaItemId id) {
    if (request == null) return null;
    return request.rectOf(id) ??
        (id == request.item ? request.originRect : null);
  }

  @override
  Future<void> reveal(int index) => Future.value();

  @override
  void setHidden(int index, {required bool hidden}) {
    final id = _idAt(index);
    if (id == null) return;
    if (hidden ? _$hidden.add(id) : _$hidden.remove(id)) {
      _state?.setViewerHidden(id, hidden: hidden);
    }
  }

  @override
  void setCovered(int index, {required bool covered}) {
    final id = _idAt(index);
    if (id == null) return;
    if (covered ? _$covered.add(id) : _$covered.remove(id)) {
      _state?.setViewerCovered(
        id,
        covered: covered,
        landed: _landsOverlays?.call() ?? false,
      );
    }
  }

  @override
  void handBack(int index, Duration position) {}

  @override
  ui.Image? frameOf(int index) => null;

  /// Shows every item this bridge hid or covered again: the viewer is gone.
  /// A viewer that closed shows them itself; one whose entry left the
  /// gallery meanwhile cannot name it by index.
  void release() {
    final state = _state;
    if (state == null) return;
    // A state the chat disposed meanwhile ignores these.
    for (final id in _$hidden) {
      state.setViewerHidden(id, hidden: false);
    }
    for (final id in _$covered) {
      state.setViewerCovered(id, covered: false);
    }
    _$hidden.clear();
    _$covered.clear();
  }
}
