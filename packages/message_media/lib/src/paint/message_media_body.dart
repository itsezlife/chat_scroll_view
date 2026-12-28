import 'dart:math' as math;

import 'package:chat_scroll_view/chat_scroll_view.dart'
    show
        ChatBodyPartActivated,
        ChatInlineHit,
        ChatNonTextBody,
        ChatSelectionController,
        ChatSelectionInteraction,
        ChatTailFold;
import 'package:chrome_foundation/chrome_foundation.dart'
    show ChromeInputClass, ChromeStringsScope, ChromeThemeScope, MediaStrings;
import 'package:content_assets/content_assets.dart';
import 'package:content_model/content_model.dart';
import 'package:flutter/foundation.dart' show ValueListenable;
import 'package:flutter/gestures.dart'
    show PointerDeviceKind, PointerExitEvent, PointerHoverEvent;
import 'package:flutter/rendering.dart';
import 'package:flutter/scheduler.dart' show SchedulerBinding, Ticker;
import 'package:flutter/widgets.dart';
import 'package:message_media/src/chrome/media_chrome_slots.dart';
import 'package:message_media/src/chrome/media_options_affordance.dart';
import 'package:message_media/src/diagnostics/media_op.dart';
import 'package:message_media/src/gesture/media_gesture_policy.dart';
import 'package:message_media/src/gesture/media_semantics_labels.dart';
import 'package:message_media/src/gesture/media_viewer_request.dart';
import 'package:message_media/src/layout/link_preview_card.dart';
import 'package:message_media/src/layout/media_corner_radii.dart';
import 'package:message_media/src/layout/media_file_row.dart';
import 'package:message_media/src/layout/media_layout.dart';
import 'package:message_media/src/layout/media_layout_text.dart';
import 'package:message_media/src/layout/media_round_geometry.dart';
import 'package:message_media/src/layout/media_transcript.dart';
import 'package:message_media/src/message_media_hit_part.dart';
import 'package:message_media/src/outgoing/media_send_state.dart';
import 'package:message_media/src/outgoing/media_sent_check.dart';
import 'package:message_media/src/paint/link_preview_card_view.dart';
import 'package:message_media/src/paint/media_box_cell.dart';
import 'package:message_media/src/paint/media_cell_builders.dart';
import 'package:message_media/src/paint/media_playback_select.dart';
import 'package:message_media/src/paint/media_round_cell.dart';
import 'package:message_media/src/paint/media_round_scan_view.dart';
import 'package:message_media/src/paint/media_row_cell.dart';
import 'package:message_media/src/paint/media_row_hold.dart';
import 'package:message_media/src/paint/media_scan_hold.dart';
import 'package:message_media/src/paint/media_seek_drag.dart';
import 'package:message_media/src/paint/media_transcript_view.dart';
import 'package:message_media/src/playback/media_item_playback.dart';
import 'package:message_media/src/playback/media_playback_state.dart';
import 'package:message_media/src/playback/media_round_scan_session.dart';
import 'package:message_media/src/policy/message_media_policy.dart';
import 'package:message_media/src/policy/row/media_row_clock.dart';
import 'package:message_media/src/policy/row/media_row_seek.dart';
import 'package:message_media/src/policy/row/media_transcript_look.dart';
import 'package:message_media/src/policy/row/media_volume_start.dart';
import 'package:message_media/src/state/media_transcripts.dart';
import 'package:message_media/src/state/message_media_state.dart';
import 'package:meta/meta.dart';
import 'package:mpx_core/mpx_core.dart';

/// Wraps a built cell in what the body adds over it (its semantics node,
/// its hover highlight).
@internal
typedef MediaCellDecorator =
    Widget Function(MediaBlock block, MediaCell cell, Widget built);

/// Builds one cell of the view at its place, chrome included, with
/// [decorate] around the cell inside its place; [origin] is the top-left of
/// the stack it is placed in, in layout coordinates (a card's, for the
/// card's media).
@internal
typedef MediaBodyCellBuilder =
    Widget Function(
      BuildContext context,
      MediaBlock block,
      MediaCell cell,
      MediaCellDecorator decorate, {
      Offset origin,
    });

/// The hit of the host's own chrome drawn over the media at [globalOffset]
/// (an error badge beside the time pill), or null where it draws none.
///
/// The media is the message's one non-text body, so a part of the host's
/// over it cannot register a body of its own: the body asks this first,
/// and a hit it answers is the message's ahead of the media's parts.
typedef MediaChromeHitTest = ChatInlineHit? Function(Offset globalOffset);

/// Called with the zone of a link preview card the user activated and the
/// page: the host opens the page's URL ([LinkPreviewZone.body]) or runs the
/// button's action ([LinkPreviewZone.button]).
typedef LinkPreviewActivated =
    void Function(LinkPreviewHitPart part, LinkPreview page);

/// Called when the item [id] the user asked to play did not start, with why.
typedef MediaPlaybackRefused =
    void Function(MediaItemId id, MediaPlaybackRefusal refusal);

/// The media of one message as the viewport sees it: a non-text body whose
/// parts are body part hits, the actions those parts take in normal mode,
/// the mouse cursor and hover, one semantics node per item, and the items'
/// rectangles for the viewer.
///
/// ## Hits
///
/// Registered with the selection facade under [messageId]
/// (`ChatSelectionController.putNonTextBody`), it answers [inlineHitAt]
/// with `ChatInlineHit.bodyPart` carrying a [MediaHitPart], in this order:
/// the host's chrome over the media ([chromeHitAt]), an options
/// affordance's hit area (which may reach past its cell), a hidden spoiler
/// (the whole cell), the status control while it offers a download or a
/// cancel, else the content. No detector of the media's own
/// takes a tap, so the viewport arbitrates every one: in message selection
/// each part toggles the message, and a long press is the message's.
///
/// ## Actions
///
/// A `ChatBodyPartActivated` naming one of the message's items is performed
/// here, as [MediaGesturePolicy.actionOf] says: the viewer opens through
/// [onOpenViewer], the item's binding downloads or cancels, the spoiler is
/// revealed from the touch point. An activation within the policy's
/// [MediaGesturePolicy.activationGuard] of the last accepted one is dropped
/// (`media` / `activationDropped`).
///
/// On a message being sent ([sendState]) a cancel on an item's status
/// control, or any upload's cancel, is the item's cross: the binding's
/// cancel reaches the upload's owner (`TrackedTransfers.cancel`), and
/// [onItemCancelled] hears the item (`media` / `itemCancelled`). A message
/// whose send failed has no status part.
///
/// ## Bindings
///
/// Each item has a binding of the view's own, attached with its cell's
/// preset so that it shares the cell's cache entry: what the status part,
/// the actions and the semantics read and command. Without a
/// `ContentAssetProvider` there are none, and the status part never shows.
/// Each binding's upload state is watched: a change between sending, sent
/// and none reports `media` / `uploadState`.
@internal
class MessageMediaBody extends StatefulWidget {
  /// The body of [layout] of [items].
  const MessageMediaBody({
    required this.layout,
    required this.items,
    required this.policy,
    required this.state,
    required this.dataOf,
    required this.cellBuilder,
    this.selection,
    this.messageId,
    this.onOpenViewer,
    this.onItemMenu,
    this.onLinkPreview,
    this.linkPreviewColors,
    this.fileRowColors,
    this.cardOpacity = 1,
    this.leavingCard,
    this.leavingCardOpacity = 0,
    this.chromeContext = MediaChromeContext.none,
    this.correlation = ChatCorrelation.none,
    this.sendState = MediaSendState.none,
    this.onItemCancelled,
    this.chromeHitAt,
    this.contentOpened = true,
    this.onPlaybackRefused,
    this.onSpeedMenu,
    super.key,
  });

  /// The layout painted.
  final MediaLayout layout;

  /// The items laid out, by id.
  final Map<MediaItemId, MediaItem> items;

  /// The policy whose gestures and strings the body follows.
  final MessageMediaPolicy policy;

  /// The chat's media state (spoilers, origins).
  final MessageMediaState state;

  /// The data the cell builder of a cell gets, or null for a cell whose
  /// item is missing.
  final MediaCellData? Function(MediaBlock block, MediaCell cell) dataOf;

  /// Builds a cell with its chrome.
  final MediaBodyCellBuilder cellBuilder;

  /// The selection facade the body registers with; null for a view outside
  /// a chat list, which takes no gestures.
  final ChatSelectionController? selection;

  /// The engine's id of the message.
  final int? messageId;

  /// Opens the host's viewer.
  final ValueChanged<MediaViewerRequest>? onOpenViewer;

  /// Opens the message menu for an item, from the options affordance's
  /// semantics action (a pointer reaches the menu through the viewport).
  final void Function(MediaHitPart part, Rect rect)? onItemMenu;

  /// What the message is drawn in.
  final MediaChromeContext chromeContext;

  /// Called when a link preview card's body or button is activated.
  final LinkPreviewActivated? onLinkPreview;

  /// The link preview card's colours.
  final LinkPreviewCardColors? linkPreviewColors;

  /// The rows' colours, which the tint over a transcript takes.
  final MediaFileRowColors? fileRowColors;

  /// The card's opacity while it fades in.
  final double cardOpacity;

  /// A card on its way out, painted bare at [leavingCardOpacity].
  final MediaBlock$LinkPreview? leavingCard;

  /// The leaving card's opacity.
  final double leavingCardOpacity;

  /// The ids the body's events name.
  final ChatCorrelation correlation;

  /// Where the message stands if it is being sent.
  final MediaSendState sendState;

  /// Hears the item whose cross was tapped.
  final ValueChanged<MediaItemId>? onItemCancelled;

  /// The host's chrome over the media, asked before the media's parts.
  final MediaChromeHitTest? chromeHitAt;

  /// Whether the message's media was listened to.
  final bool contentOpened;

  /// Hears why an item did not start.
  final MediaPlaybackRefused? onPlaybackRefused;

  /// Opens the host's menu of speeds from the button's global rect.
  final void Function(MediaItemId id, Rect rect)? onSpeedMenu;

  @override
  State<MessageMediaBody> createState() => _MessageMediaBodyState();
}

class _MessageMediaBodyState extends State<MessageMediaBody>
    with SingleTickerProviderStateMixin
    implements ChatNonTextBody, MediaSeekDragOwner, MediaScanHoldOwner {
  static const double _seekStep = 0.05;

  // A part that is on its way out takes nothing from here down.
  static const double _pressable = 0.5;

  final Map<MediaItemId, AssetBinding> _bindings = {};
  final Map<MediaItemId, AssetPreset> _presets = {};
  final Map<MediaItemId, VoidCallback> _uploadListeners = {};
  final Map<MediaItemId, String> _uploadStates = {};
  AssetCacheScope? _scope;
  ChatSelectionController? _registeredWith;
  int? _registeredId;
  Object? _token;
  Duration? _lastAccepted;
  Offset? _lastQuery;
  MediaItemId? _hovered;
  Offset? _hoverAt;
  MouseCursor _cursor = MouseCursor.defer;
  bool _wasInSelection = false;
  final GlobalKey<LinkPreviewCardViewState> _cardKey = GlobalKey();

  MediaItemPlayback? _playback;
  MediaTranscripts? _transcripts;

  // The transcripts that opened since the last layout, and come in.
  Set<MediaItemId> _opened = const {};

  // The user's hold on an item's position.
  final MediaSeekSession _seek = MediaSeekSession();

  // The user's hold on a side of a round, and the clock it runs by.
  final MediaRoundScanSession _scan = MediaRoundScanSession();
  Ticker? _scanTicker;
  Duration _scanned = Duration.zero;

  // The item asked to play whose answer is not here yet.
  MediaItemId? _asked;
  ValueListenable<MediaPlaybackState>? _askedState;

  // The last speed other than 1 an item of the message played at.
  double? _lastOtherSpeed;

  // The kind of the last pointer that went down or hovered over the media:
  // the tap the viewport resolves follows its own press.
  PointerDeviceKind _pointer = PointerDeviceKind.mouse;

  MediaGesturePolicy get _gestures => widget.policy.gestures;

  MediaBlock$LinkPreview? get _cardBlock {
    for (final block in widget.layout.blocks) {
      if (block case final MediaBlock$LinkPreview card) return card;
    }
    return null;
  }

  @override
  void initState() {
    super.initState();
    _attach(widget.state);
    _scan.state.addListener(_onScan);
    _register();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final playback = MediaItemPlaybackScope.maybeOf(context);
    if (!identical(playback, _playback)) {
      _forgetAsked();
      _seek.drop();
    }
    _playback = playback;
    _transcripts = MediaTranscriptsScope.maybeOf(context);
    _syncBindings();
  }

  @override
  void didUpdateWidget(MessageMediaBody oldWidget) {
    super.didUpdateWidget(oldWidget);
    // The row was built again: its chrome may have moved.
    _$chromeAnswer = null;
    if (!identical(oldWidget.layout, widget.layout)) {
      final open = _openIn(widget.layout);
      _opened = open.isEmpty
          ? const {}
          : open
                .difference(_openIn(oldWidget.layout))
                .union(_opened.intersection(open));
    }
    if (!identical(oldWidget.state, widget.state)) {
      _detachFrom(oldWidget.state);
      _attach(widget.state);
    }
    if (!identical(oldWidget.selection, widget.selection) ||
        oldWidget.messageId != widget.messageId) {
      _unregister();
      _register();
    }
    _syncBindings();
  }

  // Out of the tree for the rest of the frame (removed, or moving under a
  // global key): it has no place to answer, and a viewer asking in the same
  // build must not reach its render object. Back in, it answers again.
  @override
  void deactivate() {
    _detachFrom(widget.state);
    super.deactivate();
  }

  @override
  void activate() {
    super.activate();
    _attach(widget.state);
  }

  void _attach(MessageMediaState state) => state
    ..attachOrigins(_placeOf)
    ..attachStarts(_startsHere);

  void _detachFrom(MessageMediaState state) => state
    ..detachOrigins(_placeOf)
    ..detachStarts(_startsHere);

  static Set<MediaItemId> _openIn(MediaLayout layout) => {
    for (final block in layout.blocks)
      for (final row in block.rows)
        if (row.transcriptBox != null) row.itemId,
  };

  @override
  void dispose() {
    _scan.state.removeListener(_onScan);
    _scanTicker?.dispose();
    // What listens to the player must not hear of it while the tree goes.
    SchedulerBinding.instance.addPostFrameCallback((_) => _scan.dispose());
    _seek.dispose();
    _detachFrom(widget.state);
    _unregister();
    _forgetAsked();
    _detachAll();
    super.dispose();
  }

  // --- Registration -------------------------------------------------------

  void _register() {
    final selection = widget.selection;
    final id = widget.messageId;
    if (selection == null || id == null) return;
    _registeredWith = selection;
    _registeredId = id;
    _token = selection.putNonTextBody(id, this);
    _wasInSelection = selection.isSelectionMode;
    selection
      ..addInteractionListener(_onInteraction)
      ..addListener(_onSelectionChanged);
  }

  void _unregister() {
    final selection = _registeredWith;
    final id = _registeredId;
    _registeredWith = null;
    _registeredId = null;
    if (selection == null || id == null) return;
    selection
      ..removeNonTextBody(id, token: _token)
      ..removeInteractionListener(_onInteraction)
      ..removeListener(_onSelectionChanged);
    _token = null;
  }

  // Entering or leaving message selection changes the cursor, the hover and
  // each node's action.
  // Only the mode matters here: a change of the selected set alone (a drag
  // over other rows) rebuilds nothing.
  void _onSelectionChanged() {
    if (!mounted || _inSelection == _wasInSelection) return;
    setState(() {
      _wasInSelection = _inSelection;
      _updateHover(_hoverAt);
    });
  }

  bool get _inSelection => widget.selection?.isSelectionMode ?? false;

  // --- Bindings -----------------------------------------------------------

  void _syncBindings() {
    final scope = ContentAssetProvider.maybeOf(context)?.media;
    if (!identical(scope, _scope)) {
      _detachAll();
      _scope = scope;
    }
    if (scope == null) return;
    final live = <MediaItemId>{};
    for (final (block, cell) in _cells) {
      final data = widget.dataOf(block, cell);
      if (data == null) continue;
      final id = cell.itemId;
      live.add(id);
      final devicePixelRatio = MediaQuery.devicePixelRatioOf(context);
      final preset = switch (block) {
        final MediaBlock$Round round => MediaRoundCell.presetFor(
          data,
          round,
          devicePixelRatio: devicePixelRatio,
        ),
        _ when cell.kind.isPicture => MediaBoxCell.presetFor(
          data,
          devicePixelRatio: devicePixelRatio,
        ),
        _ => MediaRowCell.presetOf(MediaRowCell.rowOf(context, data)),
      };
      if (_presets[id]?.spec == preset.spec && _bindings.containsKey(id)) {
        continue;
      }
      _detach(id);
      _presets[id] = preset;
      _watchUpload(
        id,
        _bindings[id] = scope.attach(
          data.item.descriptor.key.mediaKey,
          preset.spec,
          preset.profile,
          downloadContext: data.downloadContext,
        ),
      );
    }
    for (final id in _bindings.keys.toList()) {
      if (live.contains(id)) continue;
      _detach(id);
      _presets.remove(id);
    }
  }

  void _detach(MediaItemId id) {
    final binding = _bindings.remove(id);
    if (binding == null) return;
    if (_uploadListeners.remove(id) case final listener?) {
      binding.removeListener(listener);
    }
    _uploadStates.remove(id);
    binding.detach();
  }

  void _detachAll() {
    _bindings.keys.toList().forEach(_detach);
    _presets.clear();
  }

  // --- Uploads ------------------------------------------------------------

  void _watchUpload(MediaItemId id, AssetBinding binding) {
    void listener() => _onUpload(id, binding);
    _uploadListeners[id] = listener;
    binding.addListener(listener);
    _onUpload(id, binding);
  }

  // Reports a change of what the item's upload shows: waiting to send,
  // sending, sent, then none once the content is published. Bytes alone are
  // no change.
  void _onUpload(MediaItemId id, AssetBinding binding) {
    final transfer = binding.transfer;
    final next = switch (transfer) {
      AssetTransfer$Waiting(upload: true) => 'waiting',
      AssetTransfer$Sending() => 'sending',
      AssetTransfer$Sent() => 'sent',
      _ => null,
    };
    final last = _uploadStates[id];
    final state = next ?? (last == null ? null : 'none');
    if (state == null || state == last) return;
    if (next == null) {
      _uploadStates.remove(id);
    } else {
      _uploadStates[id] = next;
    }
    final correlation = widget.correlation;
    ChatDiagnostics.current.emit(
      ChatEventLevel.debug,
      ChatEventCategory.media,
      MediaOp.uploadState,
      correlation: ChatCorrelation(
        chatId: correlation.chatId,
        scrollId: correlation.scrollId,
        clientMessageId: correlation.clientMessageId,
        mediaItemId: id.toString(),
        mediaKey: binding.key.encoded,
      ),
      fields: () => {
        'state': state,
        if (transfer case AssetTransfer$Sending(:final sent, :final total)) ...{
          'sent': sent,
          'total': ?total,
        },
      },
    );
  }

  AssetLoadState _loadOf(MediaItemId id) => switch (_bindings[id]) {
    final binding? => AssetLoadState.of(binding),
    null => const AssetLoadState(stage: AssetStage.none),
  };

  // --- Geometry -----------------------------------------------------------

  Iterable<(MediaBlock, MediaCell)> get _cells sync* {
    for (final block in widget.layout.blocks) {
      for (final cell in block.cells) {
        yield (block, cell);
      }
    }
  }

  Iterable<(MediaBlock, MediaFileRow, MediaTranscriptBox)>
  get _transcriptBoxes sync* {
    for (final block in widget.layout.blocks) {
      for (final row in block.rows) {
        if (row.transcriptBox case final box?) yield (block, row, box);
      }
    }
  }

  RenderBox? get _box => switch (context.findRenderObject()) {
    final RenderBox box when box.hasSize && box.attached => box,
    _ => null,
  };

  Rect _toGlobal(RenderBox box, Rect local) =>
      MatrixUtils.transformRect(box.getTransformTo(null), local);

  // Whether item [id] shows the sent check in place of its status control
  // once it is sent: an album's item does, a single item keeps its cross.
  bool _showsSentCheck(MediaItemId id) {
    for (final (block, cell) in _cells) {
      if (cell.itemId == id) return MediaSentCheck.shownIn(block);
    }
    return false;
  }

  // The item's picture on screen: its cell, or a file row's box (the row's
  // text is no part of it), as the row draws it.
  Rect? _rectOf(MediaItemId id) {
    final box = _box;
    if (box == null) return null;
    for (final (block, cell) in _cells) {
      if (cell.itemId != id) continue;
      final row = block.rowOf(id);
      if (row != null) {
        final leading = row.placed(
          row.leading,
          width: cell.rect.width,
          direction: Directionality.maybeOf(context),
        );
        return _toGlobal(box, leading.shift(cell.rect.topLeft));
      }
      return _toGlobal(box, cell.rect);
    }
    return null;
  }

  // The item's picture with its corners, global: what the viewer's flight
  // leaves from and lands on. Corners follow the drawn rect's scale (a
  // surface drawn zoomed behind the viewer).
  // The rounds and videos here, for a key that starts one.
  Iterable<({double top, MediaStartCandidate candidate})> _startsHere() {
    final box = _box;
    if (box == null) return const [];
    final seen = ViewportVisibility.of(box);
    return [
      for (final (_, cell) in _cells)
        if (widget.items[cell.itemId] case final item?
            when item.kind == MediaItemKind.round ||
                item.kind == MediaItemKind.video)
          () {
            final rect = _rectOf(item.id) ?? Rect.zero;
            final shown = seen.clip?.intersect(rect) ?? rect;
            final shows = seen.shows && !shown.isEmpty && !rect.isEmpty;
            return (
              top: rect.top,
              candidate: MediaStartCandidate(
                id: item.id,
                kind: item.kind,
                visible: shows
                    ? shown.width * shown.height / (rect.width * rect.height)
                    : 0,
                isOpened: widget.contentOpened,
                lifetime: item.lifetime,
                isSending: widget.sendState != MediaSendState.none,
              ),
            );
          }(),
    ];
  }

  MediaItemPlace? _placeOf(MediaItemId id) {
    final rect = _rectOf(id);
    final box = _box;
    if (rect == null || box == null) return null;
    // The scale the body is drawn at on screen.
    final scale = _toGlobal(box, const Rect.fromLTWH(0, 0, 100, 0)).width / 100;
    for (final (block, cell) in _cells) {
      if (cell.itemId != id) continue;
      final whole = _drawsWhole(cell);
      return MediaItemPlace(
        rect,
        radii: whole
            ? MediaCornerRadii.zero
            : _scaled(_cornersOf(block, cell), scale),
        whole: whole,
      );
    }
    return MediaItemPlace(rect);
  }

  MediaFileRow? _fileRowOf(MediaBlock block, MediaCell cell) => switch (block) {
    MediaBlock$FileStack() || MediaBlock$Round(isOpen: true) => switch (widget
        .dataOf(block, cell)) {
      final data? => MediaRowCell.rowOf(context, data),
      null => null,
    },
    _ => null,
  };

  // The corners the item's picture is drawn with: the cell's, or a file
  // row's box's (a thumbnail's, or the disc's round).
  MediaCornerRadii _cornersOf(MediaBlock block, MediaCell cell) {
    final row = _fileRowOf(block, cell);
    if (row == null) return cell.radii;
    if (!row.hasThumbnail) {
      return MediaCornerRadii.all(row.leading.shortestSide / 2);
    }
    final thumb = widget.policy.fileStack.thumbCorners.radiiOf(
      cell.radii,
      cell.neighbours,
    );
    final mirrored =
        row.mirrorsInRtl && Directionality.of(context) == TextDirection.rtl;
    return mirrored
        ? MediaCornerRadii(
            topLeft: thumb.topRight,
            topRight: thumb.topLeft,
            bottomLeft: thumb.bottomRight,
            bottomRight: thumb.bottomLeft,
          )
        : thumb;
  }

  static MediaCornerRadii _scaled(MediaCornerRadii radii, double scale) =>
      scale == 1
      ? radii
      : MediaCornerRadii(
          topLeft: radii.topLeft * scale,
          topRight: radii.topRight * scale,
          bottomLeft: radii.bottomLeft * scale,
          bottomRight: radii.bottomRight * scale,
        );

  // Whether the cell shows its picture whole inside the box, barred.
  bool _drawsWhole(MediaCell cell) {
    final fit = cell.fit;
    final item = widget.items[cell.itemId];
    if (fit == null || item == null) return false;
    final picture = switch (item.descriptor.size) {
      ContentSize(:final width, :final height) => Size(
        width.toDouble(),
        height.toDouble(),
      ),
      null => null,
    };
    return fit.drawIn(cell.rect.size, picture) == MediaFitDraw.blurredBars;
  }

  bool _spoilerHidden(MediaItem item, MediaCell cell) =>
      MediaChromeSlots.spoilerRectOf(
        cell,
        item,
        revealed: widget.state.isSpoilerRevealed(item.id),
      ) !=
      null;

  /// The status control's rect of [cell], in layout coordinates, while it
  /// offers a download or a cancel; null otherwise.
  Rect? _statusRectOf(MediaBlock block, MediaCell cell) {
    if (widget.sendState == MediaSendState.failed) return null;
    // A row that plays has its one control for both.
    if (_plays(cell.kind)) return null;
    final load = _loadOf(cell.itemId);
    // The check stands where the control was and has no action.
    if (load.transfer is AssetTransfer$Sent && MediaSentCheck.shownIn(block)) {
      return null;
    }
    final icon = load.status().icon;
    if (icon != MediaStatusIcon.download && icon != MediaStatusIcon.cancel) {
      return null;
    }
    if (cell.kind.isPicture) {
      final diameter = MediaLoadingStyleScope.resolve(context).status.diameter;
      return Rect.fromCenter(
        center: cell.rect.center,
        width: diameter,
        height: diameter,
      );
    }
    final data = widget.dataOf(block, cell);
    if (data == null) return null;
    final row = MediaRowCell.rowOf(context, data);
    final leading = row.leading;
    final mirrored =
        row.mirrorsInRtl && Directionality.of(context) == TextDirection.rtl;
    final placed = mirrored
        ? Rect.fromLTWH(
            cell.rect.width - leading.right,
            leading.top,
            leading.width,
            leading.height,
          )
        : leading;
    return placed.shift(cell.rect.topLeft);
  }

  // --- Rows that play -----------------------------------------------------

  // The kinds whose row has a play control.
  static bool _plays(MediaItemKind kind) =>
      kind == MediaItemKind.audio ||
      kind == MediaItemKind.voice ||
      kind == MediaItemKind.round;

  MediaRowClock? _clockOf(MediaItemKind kind) => switch (kind) {
    MediaItemKind.voice => widget.policy.rows.voice.clock,
    MediaItemKind.round => widget.policy.rows.round.clock,
    _ => widget.policy.rows.audio.clock,
  };

  /// The block of [id] while it is the circle of a round video.
  MediaBlock$Round? _circleOf(MediaItemId id) {
    for (final block in widget.layout.blocks) {
      if (block case MediaBlock$Round(
        isOpen: false,
        :final cell,
      ) when cell.itemId == id) {
        return block;
      }
    }
    return null;
  }

  MediaPlaybackState _playbackOf(MediaItemId id) =>
      _playback?.stateOf(id).value ?? const MediaPlaybackState.idle();

  /// What the play control of [item] shows, or null for an item whose row
  /// does not play.
  MediaStatus? _controlOf(MediaItem item) {
    if (!_plays(item.kind)) return null;
    final rows = widget.policy.rows;
    final transfer = widget.sendState == MediaSendState.failed
        ? MediaStatus.none
        : _loadOf(item.id).status();
    final playback = _playbackOf(item.id);
    return (_circleOf(item.id) == null
            ? null
            : rows.roundMarkOf(transfer, playback, loops: true)) ??
        rows.controlOf(item.kind, transfer, playback);
  }

  /// How the position of [item] is moved on its row, or null while it is
  /// not.
  MediaRowSeek? _seekOf(MediaItem item) {
    final rows = widget.policy.rows;
    final state = _playbackOf(item.id);
    final seek = switch (item.kind) {
      MediaItemKind.round when _circleOf(item.id) != null => rows.round.ring,
      MediaItemKind.voice || MediaItemKind.round => rows.voice.seekBy(
        ChromeInputClass.fromPointerKind(_pointer) ?? ChromeInputClass.mouse,
      ),
      MediaItemKind.audio => switch (rows.audio.seekLine) {
        final line? when line.shows(state) => line.seek,
        _ => null,
      },
      _ => null,
    };
    return seek != null && seek.allows(state, lifetime: item.lifetime)
        ? seek
        : null;
  }

  /// The part of the row of [item] in [cell] that has an action of its own
  /// (the play control, the speed button, the transcribe button, the seek
  /// line) at [local], in layout coordinates, or null for the rest of it.
  (MediaHitPart, Rect)? _rowPartAt(
    MediaBlock block,
    MediaCell cell,
    MediaItem item,
    Offset local,
  ) {
    if (_controlOf(item) == null) return null;
    final row = _fileRowOf(block, cell);
    if (row == null) return null;
    Rect placed(Rect rect) => _placedIn(row, cell, rect);
    final control = placed(row.control);
    if (control.contains(local)) {
      return (MediaHitPart(item.id, part: MediaPart.control), control);
    }
    if (row.voice?.speed case final speed?
        when _playbackOf(item.id) is MediaPlaybackState$Active) {
      final rect = placed(speed);
      if (rect.contains(local)) {
        return (MediaHitPart(item.id, part: MediaPart.speed), rect);
      }
    }
    if (row.voice?.transcriptButton case final button?) {
      final rect = placed(
        button.inflate(widget.policy.rows.transcript.touchOutset),
      );
      if (rect.contains(local)) {
        return (MediaHitPart(item.id, part: MediaPart.transcriptButton), rect);
      }
    }
    if ((row.seek, _seekOf(item)) case (
      final seek?,
      MediaRowSeek(taps: true),
    )) {
      final rect = placed(seek);
      if (rect.contains(local)) {
        return (MediaHitPart(item.id, part: MediaPart.seek), rect);
      }
    }
    return null;
  }

  /// The part of the circle of [item] at [local], or null beside it.
  (MediaHitPart, Rect)? _circlePartAt(
    MediaBlock$Round block,
    MediaItem item,
    Offset local,
  ) {
    final circle = block.circle;
    if ((local - circle.center).distance > circle.width / 2) return null;
    if (_seekOf(item) case MediaRowSeek(
      taps: true,
    ) when _takesRing(block, item, local)) {
      return (MediaHitPart(item.id, part: MediaPart.seek), circle);
    }
    return (MediaHitPart(item.id, part: MediaPart.content), circle);
  }

  bool _takesRing(MediaBlock$Round block, MediaItem item, Offset local) =>
      widget.policy.rows.round.look.ring.takes(
        local - block.circle.topLeft,
        diameter: block.circle.width,
        progress: _playbackOf(item.id).fractionOf(item.descriptor.duration),
      );

  /// The claim of a side of the circle under [local] on a press that stays,
  /// or null where none scans.
  MediaScanHold? _scanHoldAt(MediaItemId id, Offset local) {
    final (item, block) = (widget.items[id], _circleOf(id));
    final round = widget.policy.rows.round;
    if (item == null ||
        block == null ||
        !round.ring.holdScans ||
        item.lifetime.isLimited ||
        _playbackOf(id) is! MediaPlaybackState$Active) {
      return null;
    }
    final circle = block.circle;
    final forward = round.scan.sideOf(
      local.dx - circle.left,
      width: circle.width,
    );
    return forward == null
        ? null
        : MediaScanHold(owner: this, item: id, forward: forward);
  }

  @override
  bool scanStarted(MediaItemId item, {required bool forward}) {
    final (of, playback) = (widget.items[item], _playback);
    if (!mounted || of == null || playback == null) return false;
    if (!_scan.begin(
      item,
      forward: forward,
      scan: widget.policy.rows.round.scan,
      playback: playback,
      total: of.descriptor.duration,
    )) {
      return false;
    }
    _scanned = Duration.zero;
    (_scanTicker ??= createTicker(_scanOn)).start();
    return true;
  }

  void _scanOn(Duration elapsed) {
    final dt = elapsed - _scanned;
    _scanned = elapsed;
    _scan.advance(dt);
  }

  @override
  void scanEnded(MediaItemId item) {
    if (!mounted || _scan.state.value?.itemId != item) return;
    _scan.end();
    _emitOutcome(
      MediaHitPart(item, part: MediaPart.seek),
      MediaHitOutcome.seek,
    );
  }

  // The ring and the time follow a hold that moves the position itself.
  void _onScan() {
    final now = _scan.state.value;
    if (now == null) _scanTicker?.stop();
    _seek.point(switch (now) {
      MediaRoundScanState(:final itemId, :final share?) => MediaRowHold(
        itemId,
        share,
        movesClock: true,
      ),
      _ => null,
    });
  }

  Rect _placedIn(MediaFileRow row, MediaCell cell, Rect rect) => row
      .placed(
        rect,
        width: cell.rect.width,
        direction: Directionality.maybeOf(context),
      )
      .shift(cell.rect.topLeft);

  /// The claim of the waveform or the seek line under [local], in layout
  /// coordinates, or null where no drag moves a position.
  MediaSeekDrag? _seekDragAt(Offset local) {
    for (final (block, cell) in _cells) {
      if (!cell.rect.contains(local)) continue;
      final item = widget.items[cell.itemId];
      if (item == null || _controlOf(item) == null) return null;
      if (block case final MediaBlock$Round round when !round.isOpen) {
        final seek = _seekOf(item);
        return seek != null && seek.drags && _takesRing(round, item, local)
            ? MediaSeekDrag(
                owner: this,
                item: item.id,
                slop: seek.slop,
                startsAtMousePress: seek.holdsAtPress,
                startsAtPress: seek.holdsAtTouch,
              )
            : null;
      }
      final row = _fileRowOf(block, cell);
      final (bar, seek) = (row?.seek, _seekOf(item));
      if (row == null || bar == null || seek == null || !seek.drags) {
        return null;
      }
      return _placedIn(row, cell, bar).contains(local)
          ? MediaSeekDrag(
              owner: this,
              item: item.id,
              slop: seek.slop,
              startsAtMousePress: seek.holdsAtPress,
              startsAtPress: seek.holdsAtTouch,
            )
          : null;
    }
    return null;
  }

  // Where [global] is along the seek line of [id]: 0 to 1 on it, and beyond
  // at its sides.
  double? _seekFractionOf(MediaItemId id, Offset? global) {
    final box = _box;
    final query = global;
    if (box == null || query == null) return null;
    for (final (block, cell) in _cells) {
      if (cell.itemId != id) continue;
      if (block case MediaBlock$Round(isOpen: false, :final circle)) {
        return _shareRound(box.globalToLocal(query) - circle.center);
      }
      final row = _fileRowOf(block, cell);
      final seek = row?.seek;
      if (row == null || seek == null || seek.width <= 0) return null;
      final rect = _placedIn(row, cell, seek);
      final share = (box.globalToLocal(query).dx - rect.left) / rect.width;
      return row.mirrorsInRtl && Directionality.of(context) == TextDirection.rtl
          ? 1 - share
          : share;
    }
    return null;
  }

  // How much of the way round, clockwise from the top, a point is.
  static double _shareRound(Offset fromMiddle) =>
      (fromMiddle.direction / (2 * math.pi) + .25) % 1;

  @override
  void seekStarted(MediaItemId item, Offset press, Offset global) {
    final of = widget.items[item];
    final playback = _playback;
    if (!mounted || of == null || playback == null) return;
    final seek = _seekOf(of);
    final (from, at) = (
      _seekFractionOf(item, press),
      _seekFractionOf(item, global),
    );
    if (seek == null || from == null || at == null) return;
    _seek.begin(
      item,
      press: from,
      pointer: at,
      seek: seek,
      playback: playback,
      total: of.descriptor.duration,
      now: widget.selection?.monotonicClock(),
    );
  }

  @override
  void seekMoved(MediaItemId item, Offset global) {
    if (!mounted || _seek.itemId != item) return;
    final at = _seekFractionOf(item, global);
    if (at != null) _seek.move(at, now: widget.selection?.monotonicClock());
  }

  @override
  void seekEnded(MediaItemId item, {required bool cancelled}) {
    if (!mounted || _seek.itemId != item) return;
    _seek.end(cancelled: cancelled);
    _emitOutcome(
      MediaHitPart(item, part: MediaPart.seek),
      cancelled ? MediaHitOutcome.cancel : MediaHitOutcome.seek,
    );
  }

  // A mouse over the waveform is told the time under it, where the policy
  // says so.
  void _pointTime(Offset? local) {
    MediaRowHold? hold;
    if (local != null) {
      final item = _seekDragAt(local)?.item;
      final seek = item == null ? null : _seekOf(widget.items[item]!);
      if (item != null && (seek?.hoverTime ?? false)) {
        final at = _seekFractionOf(item, _hoverAt);
        if (at != null) {
          hold = MediaRowHold(
            item,
            at.clamp(0.0, 1.0),
            movesBar: false,
            movesClock: true,
          );
        }
      }
    }
    _seek.point(hold);
  }

  void _seekTo(MediaItemId id, double? fraction) {
    final item = widget.items[id];
    final playback = _playback;
    if (item == null || playback == null || fraction == null) return;
    // The row may have changed between the press and its tap.
    final seek = _seekOf(item);
    if (seek == null) return;
    playback.seek(id, seek.clamp(fraction));
    if (_playbackOf(id) case MediaPlaybackState$Active(
      phase: MediaPlaybackPhase.paused,
    ) when seek.playsAfter) {
      playback.toggle(id);
    }
  }

  // Asks [id] to play, pause or go on, and tells the host if it is refused.
  void _toggle(MediaItemId id) {
    final playback = _playback;
    if (playback == null) return;
    _forgetAsked();
    if (_playbackOf(id) is! MediaPlaybackState$Active &&
        widget.onPlaybackRefused != null) {
      _asked = id;
      _askedState = playback.stateOf(id)..addListener(_onAsked);
    }
    playback.toggle(id);
  }

  void _onAsked() {
    final id = _asked;
    switch (_askedState?.value) {
      case MediaPlaybackState$Active() || null:
        _forgetAsked();
      case MediaPlaybackState$Idle(:final refusal?) when id != null:
        _forgetAsked();
        widget.onPlaybackRefused?.call(id, refusal);
      case MediaPlaybackState$Idle() || MediaPlaybackState$Queued():
        break;
    }
  }

  void _forgetAsked() {
    _askedState?.removeListener(_onAsked);
    _askedState = null;
    _asked = null;
  }

  void _nextSpeed(MediaItemId id, Rect? rect) {
    final state = _playbackOf(id);
    if (state is! MediaPlaybackState$Active) return;
    if (state.speed != 1) _lastOtherSpeed = state.speed;
    final next = widget.policy.rows.voice.speed.next(
      state.speed,
      lastOther: _lastOtherSpeed,
    );
    if (next != null) {
      _playback?.setSpeed(id, next);
    } else if (rect != null) {
      widget.onSpeedMenu?.call(id, rect);
    }
  }

  // The speed button of [id] on screen, or null while it has none.
  Rect? _speedRectOf(MediaItemId id) {
    final box = _box;
    if (box == null) return null;
    for (final (block, cell) in _cells) {
      if (cell.itemId != id) continue;
      final row = _fileRowOf(block, cell);
      return switch (row?.voice?.speed) {
        final speed? => _toGlobal(box, _placedIn(row!, cell, speed)),
        null => null,
      };
    }
    return null;
  }

  /// The part under [local] (layout coordinates) and its rect there.
  (MessageMediaHitPart, Rect)? _partAt(Offset local) {
    for (final (block, cell) in _cells) {
      final item = widget.items[cell.itemId];
      if (item == null) continue;
      final affordance = widget.policy.chrome.options.affordanceOf(
        cell,
        block,
        context: widget.chromeContext,
        spoilerHidden: _spoilerHidden(item, cell) || item.isVeiled,
        smallImage: switch (block) {
          final MediaBlock$LinkPreview card => card.smallMedia,
          _ => false,
        },
      );
      if (affordance case final options? when options.hitRect.contains(local)) {
        return (
          MediaHitPart(item.id, part: MediaPart.options),
          options.hitRect,
        );
      }
    }
    for (final block in widget.layout.blocks) {
      if (block case MediaBlock$Round(
        :final cell,
        button: final button?,
        :final geometry,
      ) when geometry.buttonOpacity > _pressable) {
        final rect = button.inflate(widget.policy.rows.transcript.touchOutset);
        if (rect.contains(local) && !block.circle.contains(local)) {
          return (
            MediaHitPart(cell.itemId, part: MediaPart.transcriptButton),
            rect,
          );
        }
      }
    }
    for (final (block, cell) in _cells) {
      if (!cell.rect.contains(local)) continue;
      final item = widget.items[cell.itemId];
      if (item == null) return null;
      if (block case final MediaBlock$Round round when !round.isOpen) {
        return _circlePartAt(round, item, local);
      }
      if (_spoilerHidden(item, cell)) {
        return (MediaHitPart(item.id, part: MediaPart.spoiler), cell.rect);
      }
      if (_rowPartAt(block, cell, item, local) case final part?) return part;
      if (_statusRectOf(block, cell) case final status?
          when status.contains(local)) {
        return (MediaHitPart(item.id, part: MediaPart.status), status);
      }
      if (block case MediaBlock$LinkPreview(card: final card?)) {
        if (card.enlarge case final enlarge? when enlarge.contains(local)) {
          return (MediaHitPart(item.id, part: MediaPart.content), cell.rect);
        }
        // A photo in a card with text opens the page where the policy says
        // so (the enlarge button, where there is one, opens the viewer).
        if (card.hasText &&
            item.kind == MediaItemKind.photo &&
            widget.policy.linkPreview.photoTapOpensPage) {
          return switch (_cardPart(LinkPreviewZone.body)) {
            final part? => (part, card.rect),
            null => null,
          };
        }
      }
      return (MediaHitPart(item.id, part: MediaPart.content), cell.rect);
    }
    for (final (_, row, box) in _transcriptBoxes) {
      if (box.rect.contains(local)) {
        return (
          MediaHitPart(row.itemId, part: MediaPart.transcriptText),
          box.rect,
        );
      }
    }
    if (_cardBlock case MediaBlock$LinkPreview(
      card: final card?,
    ) when card.rect.contains(local)) {
      final zone = switch (card.button) {
        final button? when button.rect.contains(local) => (
          LinkPreviewZone.button,
          button.rect,
        ),
        _ => (LinkPreviewZone.body, card.rect),
      };
      return switch (_cardPart(zone.$1)) {
        final part? => (part, zone.$2),
        null => null,
      };
    }
    return null;
  }

  // A card part names its message: a body with no message id has no card
  // part, so nothing hits it and no tap reaches the host with a made-up id.
  LinkPreviewHitPart? _cardPart(LinkPreviewZone zone) =>
      switch (widget.messageId) {
        final id? => LinkPreviewHitPart(id, zone: zone),
        null => null,
      };

  // --- ChatNonTextBody ----------------------------------------------------

  @override
  Rect? get globalBounds => switch (_box) {
    final box? => _toGlobal(box, Offset.zero & box.size),
    null => null,
  };

  @override
  ChatInlineHit? inlineHitAt(Offset globalOffset) {
    final box = _box;
    final id = widget.messageId;
    if (box == null || id == null || !mounted) return null;
    if (_chromeAt(globalOffset) case final chrome?) return chrome;
    _lastQuery = globalOffset;
    final local = box.globalToLocal(globalOffset);
    final found = _partAt(local);
    if (found == null) return null;
    final (part, rect) = found;
    // A link in the card's description is an ordinary text link.
    if (part case LinkPreviewHitPart(zone: LinkPreviewZone.body)) {
      if (_cardKey.currentState?.linkAt(local) case final link?) {
        return ChatInlineHit.link(
          messageId: id,
          title: link.title,
          url: link.url,
          contourPath: link.contour,
          touchOrigin: local,
        );
      }
    }
    return ChatInlineHit.bodyPart(
      messageId: id,
      partId: part,
      role: part.role,
      rect: _toGlobal(box, rect),
      drag:
          part is MediaHitPart &&
              (part.part == MediaPart.seek || part.part == MediaPart.content)
          ? _seekDragAt(local)
          : null,
      hold: switch (part) {
        MediaHitPart(
          :final itemId,
          part: MediaPart.content || MediaPart.seek,
        ) =>
          _scanHoldAt(itemId, local),
        _ => null,
      },
    );
  }

  // --- Actions ------------------------------------------------------------

  void _onInteraction(ChatSelectionInteraction interaction) {
    if (interaction case ChatBodyPartActivated(
      :final messageId,
      partId: final MediaHitPart part,
      :final rect,
    ) when messageId == widget.messageId && mounted) {
      if (widget.items.containsKey(part.itemId)) _activate(part, rect);
    }
    if (interaction case ChatBodyPartActivated(
      :final messageId,
      partId: final LinkPreviewHitPart part,
    ) when messageId == widget.messageId && mounted) {
      _activateCard(part);
    }
  }

  bool _accept(String part, MediaItemId? id) {
    final clock = widget.selection?.monotonicClock;
    if (clock == null) return true;
    final now = clock();
    final last = _lastAccepted;
    if (last != null && now - last < _gestures.activationGuard) {
      _emit(
        ChatEventLevel.debug,
        MediaOp.activationDropped,
        id,
        () => {'part': part, 'sinceMs': (now - last).inMilliseconds},
      );
      return false;
    }
    _lastAccepted = now;
    return true;
  }

  void _activateCard(LinkPreviewHitPart part) {
    final card = _cardBlock;
    if (card == null) return;
    if (!_accept(part.zone.name, null)) return;
    widget.onLinkPreview?.call(part, card.page);
    _emit(
      ChatEventLevel.debug,
      MediaOp.hit,
      null,
      () => {
        'part': part.zone.name,
        'role': part.role,
        'mode': 'normal',
        'outcome': switch (part.zone) {
          LinkPreviewZone.body => MediaHitOutcome.open,
          LinkPreviewZone.button => MediaHitOutcome.action,
        },
      },
    );
  }

  void _activate(MediaHitPart part, Rect? rect) {
    if (!_accept(part.part.name, part.itemId)) return;
    final id = part.itemId;
    switch (_gestures.actionOf(
      part.part,
      _loadOf(id),
      pointer: _pointer,
      sentCheck: _showsSentCheck(id),
      fileRow: !(widget.items[id]?.kind.isPicture ?? true),
      control: switch (widget.items[id]) {
        final item? => _controlOf(item),
        null => null,
      },
      once: widget.items[id]?.lifetime.isLimited ?? false
          ? widget.policy.rows.viewOnce
          : null,
    )) {
      case MediaPartAction.reveal:
        widget.state.revealSpoiler(id, at: _revealOrigin(id));
        _emitOutcome(part, MediaHitOutcome.reveal);
      case MediaPartAction.download:
        _bindings[id]?.download();
        _emitOutcome(part, MediaHitOutcome.download);
      case MediaPartAction.cancel:
        final cross =
            (part.part == MediaPart.status || part.part == MediaPart.control) &&
            (widget.sendState == MediaSendState.sending ||
                _loadOf(id).status().upload);
        _bindings[id]?.cancelDownload();
        _emitOutcome(part, MediaHitOutcome.cancel);
        if (cross) _itemCancelled(id);
      case MediaPartAction.openViewer:
        _openViewer(id, rect);
      case MediaPartAction.toggle:
        _toggle(id);
        _emitOutcome(part, MediaHitOutcome.toggle);
      case MediaPartAction.speed:
        _nextSpeed(id, rect);
        _emitOutcome(part, MediaHitOutcome.speed);
      case MediaPartAction.refuse:
        widget.onPlaybackRefused?.call(id, MediaPlaybackRefusal.elsewhereOnly);
        _emitOutcome(part, MediaHitOutcome.refused);
      case MediaPartAction.seek:
        _seekTo(id, _seekFractionOf(id, _lastQuery));
        _emitOutcome(part, MediaHitOutcome.seek);
      case MediaPartAction.transcript:
        _transcribe(id);
        _emitOutcome(part, MediaHitOutcome.transcript);
      case MediaPartAction.none:
        break;
    }
  }

  // The chat's transcripts answer the button; without them the host does.
  void _transcribe(MediaItemId id) {
    final item = widget.items[id];
    final message = widget.messageId;
    if ((_transcripts, item, message) case (
      final transcripts?,
      final item?,
      final message?,
    )) {
      transcripts.tap(item, message: message);
    } else {
      _playback?.openTranscript(id);
    }
  }

  // The cross on [id]: the owner heard the cancel through the binding; the
  // host hears the item, which leaves the message's list.
  void _itemCancelled(MediaItemId id) {
    final before = [
      for (final block in widget.layout.blocks)
        if (block is! MediaBlock$LinkPreview) ...block.cells,
    ].length;
    _emit(
      ChatEventLevel.info,
      MediaOp.itemCancelled,
      id,
      () => {'albumBefore': before, 'albumAfter': before - 1},
    );
    widget.onItemCancelled?.call(id);
  }

  // Where the reveal starts in the item's cell: the point the tap's hit was
  // read at, when it lies in the cell.
  Offset? _revealOrigin(MediaItemId id) {
    final box = _box;
    final query = _lastQuery;
    if (box == null || query == null) return null;
    final local = box.globalToLocal(query);
    for (final (_, cell) in _cells) {
      if (cell.itemId == id && cell.rect.contains(local)) {
        return local - cell.rect.topLeft;
      }
    }
    return null;
  }

  void _openViewer(MediaItemId id, Rect? hit) {
    final open = widget.onOpenViewer;
    final messageId = widget.messageId;
    if (open == null || messageId == null) return;
    final item = widget.items[id];
    if (item == null) return;
    // The picture's own rect: a file row's box, not the row a tap on its
    // text hit.
    final rect = _rectOf(id) ?? hit;
    final boxes = item.kind.isPicture;
    // A message's pictures page together, and its files together: the
    // host pages those it shows (a picture sent as a file) and opens any
    // other file on its own.
    final pages = [
      for (final (_, cell) in _cells)
        if (cell.kind.isPicture == boxes) cell.itemId,
    ];
    final index = pages.indexOf(id);
    if (rect == null) {
      _emit(
        ChatEventLevel.warning,
        MediaOp.originRectMissing,
        id,
        () => {'at': MediaViewerMoment.open},
      );
    }
    _emit(
      ChatEventLevel.info,
      MediaOp.viewerOpened,
      id,
      () => {'index': index, 'count': pages.length},
    );
    final state = widget.state;
    final correlation = widget.correlation;
    open(
      MediaViewerRequest(
        messageId: messageId,
        items: List.unmodifiable(pages),
        index: index,
        originRect: rect,
        rectOf: (id) {
          final found = state.rectOf(id);
          if (found == null) {
            _emitWith(
              correlation,
              ChatEventLevel.warning,
              MediaOp.originRectMissing,
              id,
              () => {'at': MediaViewerMoment.close},
            );
          }
          return found;
        },
      ),
    );
  }

  void _emitOutcome(MediaHitPart part, MediaHitOutcome outcome) => _emit(
    ChatEventLevel.debug,
    MediaOp.hit,
    part.itemId,
    () => {
      'part': part.part.name,
      'role': part.role,
      'mode': 'normal',
      'outcome': outcome,
    },
  );

  void _emit(
    ChatEventLevel level,
    MediaOp op,
    MediaItemId? id,
    Map<String, Object> Function() fields,
  ) => _emitWith(widget.correlation, level, op, id, fields);

  static void _emitWith(
    ChatCorrelation correlation,
    ChatEventLevel level,
    MediaOp op,
    MediaItemId? id,
    Map<String, Object> Function() fields,
  ) => ChatDiagnostics.current.emit(
    level,
    ChatEventCategory.media,
    op,
    correlation: ChatCorrelation(
      chatId: correlation.chatId,
      scrollId: correlation.scrollId,
      clientMessageId: correlation.clientMessageId,
      mediaItemId: id?.toString(),
    ),
    fields: fields,
  );

  // --- Mouse --------------------------------------------------------------

  /// The host's chrome at [global], asked once per pointer position: the
  /// hover and the viewport's hit query read the same pointer, and the
  /// host's test may be costly. A new widget (the row built again)
  /// forgets the answer, since the chrome may have moved with the row; a
  /// rebuild of the body's own (a hover) keeps it.
  ChatInlineHit? _chromeAt(Offset global) {
    if (_$chromeAnswer case (final at, final hit) when at == global) return hit;
    final hit = widget.chromeHitAt?.call(global);
    _$chromeAnswer = (global, hit);
    return hit;
  }

  (Offset, ChatInlineHit?)? _$chromeAnswer;

  void _updateHover(Offset? global) {
    _hoverAt = global;
    final box = _box;
    // The host's chrome over the media takes the pointer: no cell under
    // it is hovered.
    final found =
        global == null ||
            box == null ||
            _inSelection ||
            _chromeAt(global) != null
        ? null
        : _partAt(box.globalToLocal(global));
    _pointTime(found == null ? null : box!.globalToLocal(global!));
    _hovered = switch (found?.$1) {
      MediaHitPart(:final itemId) => itemId,
      _ => null,
    };
    _cursor = found != null && _gestures.clickCursor
        ? SystemMouseCursors.click
        : MouseCursor.defer;
  }

  void _onHover(PointerHoverEvent event) {
    _pointer = event.kind;
    final hovered = _hovered;
    final cursor = _cursor;
    // A pointer the policy does not hover with (a stylus or a touch screen
    // on the web) leaves the media as if nothing hovered.
    _updateHover(_gestures.hoversWith(event.kind) ? event.position : null);
    if (hovered != _hovered || cursor != _cursor) setState(() {});
  }

  void _onExit(PointerExitEvent event) {
    if (_hovered == null && _cursor == MouseCursor.defer) {
      _pointTime(null);
      return;
    }
    setState(() => _updateHover(null));
  }

  // --- Semantics ----------------------------------------------------------

  Widget _node(MediaBlock block, MediaCell cell, Widget child) {
    final item = widget.items[cell.itemId];
    if (item == null) return child;
    final binding = _bindings[item.id];
    Widget build(AssetLoadState load) => _plays(item.kind)
        ? MediaPlaybackSelect(
            state: MediaPlaybackSelect.stateOf(context, item.id),
            select: (state) => (
              state is MediaPlaybackState$Active ? state.phase : null,
              _clockOf(
                item.kind,
              )?.textOf(state, total: item.descriptor.duration),
              state is MediaPlaybackState$Active ? state.speed : null,
            ),
            builder: (context, _) => _semantics(block, cell, item, load, child),
          )
        : _semantics(block, cell, item, load, child);
    if (binding == null) {
      return build(const AssetLoadState(stage: AssetStage.none));
    }
    return AssetLoadStateBuilder.binding(
      binding,
      builder: (context, load, _) => build(load),
    );
  }

  Widget _semantics(
    MediaBlock block,
    MediaCell cell,
    MediaItem item,
    AssetLoadState load,
    Widget child,
  ) {
    final strings = ChromeStringsScope.mediaOf(context);
    final descriptor = item.descriptor;
    final round = item.kind == MediaItemKind.round;
    final box = item.kind.isPicture || round;
    final plays = _plays(item.kind);
    final voice = item.kind == MediaItemKind.voice || round;
    final clock = _clockOf(item.kind);
    final audio = widget.policy.rows.audio;
    final kindLabel = strings.label(
      kind: item.kind,
      name: item.isVeiled
          ? switch (ChromeStringsScope.chatListOf(context).veiled) {
              final words when item.kind == MediaItemKind.photo => words.photo,
              final words => words.video,
            }
          : null,
      duration: item.kind.plays ? descriptor.duration : null,
      size: !box || !load.shown
          ? descriptor.byteSize ?? _bindings[item.id]?.descriptor?.byteSize
          : null,
      loading: load.loading,
      fraction: load.fraction,
    );
    // A track is told by its name, and its performer where the row has it on
    // a line of its own.
    final label = voice
        ? [kindLabel, if (!widget.contentOpened) ?strings.unlistened].join(', ')
        : !plays
        ? kindLabel
        : [
            audio.nameOf(item, strings),
            if (!audio.infoTellsSize(item)) audio.infoOf(item, strings),
            kindLabel,
          ].join(', ');
    final selection = widget.selection;
    final messageId = widget.messageId;
    if (_inSelection && selection != null && messageId != null) {
      return Semantics(
        container: true,
        label: label,
        onTap: selection.isSelectable(messageId)
            ? () => selection.toggle(messageId)
            : null,
        child: ExcludeSemantics(child: child),
      );
    }
    final hidden = _spoilerHidden(item, cell);
    final icon = widget.sendState == MediaSendState.failed
        ? MediaStatusIcon.none
        : load.status().icon;
    final affordance = widget.policy.chrome.options.affordanceOf(
      cell,
      block,
      context: widget.chromeContext,
      spoilerHidden: hidden || item.isVeiled,
    );
    final onItemMenu = widget.onItemMenu;
    final playback = _playbackOf(item.id);
    final total = item.descriptor.duration;
    // The adjustable value of a node: its share moves by a twentieth.
    VoidCallback? stepOf(double by) => plays && _seekOf(item) != null
        ? () {
            final now = _playbackOf(item.id);
            if (now is! MediaPlaybackState$Active) return;
            _seekTo(item.id, now.fractionOf(total) + by);
          }
        : null;
    String? clockAt(double by) => switch (playback) {
      final MediaPlaybackState$Active state when stepOf(by) != null =>
        (clock ?? const MediaRowClock()).textOf(
          MediaPlaybackState.active(
            state.phase,
            position:
                (state.duration ?? total ?? Duration.zero) *
                (state.fractionOf(total) + by).clamp(0.0, 1.0),
            duration: state.duration,
          ),
          total: total,
        ),
      _ => null,
    };
    return Semantics(
      container: true,
      label: label,
      button: plays ? true : null,
      toggled: plays
          ? playback is MediaPlaybackState$Active &&
                playback.phase != MediaPlaybackPhase.paused
          : null,
      value: plays && playback is MediaPlaybackState$Active
          ? clock?.textOf(playback, total: total) ?? clockAt(0)
          : null,
      increasedValue: clockAt(_seekStep),
      decreasedValue: clockAt(-_seekStep),
      onIncrease: stepOf(_seekStep),
      onDecrease: stepOf(-_seekStep),
      onTap: () => _activate(
        MediaHitPart(
          item.id,
          part: hidden
              ? MediaPart.spoiler
              : plays
              ? MediaPart.control
              : MediaPart.content,
        ),
        _rectOf(item.id),
      ),
      customSemanticsActions: {
        if (!hidden &&
            (icon == MediaStatusIcon.download ||
                icon == MediaStatusIcon.cancel))
          CustomSemanticsAction(
            label: icon == MediaStatusIcon.download
                ? strings.downloadAction
                : strings.cancelDownloadAction,
          ): () => _activate(
            MediaHitPart(item.id, part: MediaPart.status),
            _rectOf(item.id),
          ),
        if ((_speedRectOf(item.id), strings.speedAction, playback) case (
          _?,
          final action?,
          MediaPlaybackState$Active(:final speed),
        ))
          CustomSemanticsAction(label: action(speed)): () => _activate(
            MediaHitPart(item.id, part: MediaPart.speed),
            _speedRectOf(item.id),
          ),
        if (_transcriptActionOf(block, cell, strings) case final action?)
          CustomSemanticsAction(label: action): () => _activate(
            MediaHitPart(item.id, part: MediaPart.transcriptButton),
            null,
          ),
        if (affordance != null && onItemMenu != null)
          CustomSemanticsAction(label: strings.optionsAction): () {
            if (_box case final box?) {
              onItemMenu(
                MediaHitPart(item.id, part: MediaPart.options),
                _toGlobal(box, affordance.hitRect),
              );
            }
          },
      },
      child: ExcludeSemantics(child: child),
    );
  }

  // What a screen reader is offered of the transcribe button of [cell].
  String? _transcriptActionOf(
    MediaBlock block,
    MediaCell cell,
    MediaStrings strings,
  ) => switch (switch (block) {
    MediaBlock$Round(:final transcript) => transcript,
    _ => _fileRowOf(block, cell)?.transcript,
  }) {
    null => null,
    MediaTranscript(isOpen: true) => strings.closeTranscriptAction,
    _ => strings.transcribeAction,
  };

  // --- Transcripts --------------------------------------------------------

  Iterable<Widget> _transcriptViews(BuildContext context) sync* {
    final look = widget.policy.rows.transcript;
    final direction = Directionality.of(context);
    for (final (block, row, box) in _transcriptBoxes) {
      final text = row.transcript?.text;
      final item = widget.items[row.itemId];
      if (text == null || item == null) continue;
      if (box.keepsTop) {
        // What opens under this line does not move the row from it.
        yield Positioned(
          left: 0,
          top: box.rect.top,
          child: const ChatTailFold(),
        );
      }
      final selects = switch (look.selection) {
        MediaTranscriptSelection.none => false,
        MediaTranscriptSelection.menuPreview => widget.chromeContext.preview,
        MediaTranscriptSelection.inPlace => true,
      };
      yield Positioned.fromRect(
        key: ValueKey(('transcript', row.itemId)),
        rect: box.rect.translate(box.shiftIn(block.rect, direction), 0),
        child: MediaTranscriptClip(
          shown: box.shownIn(block.rect, direction),
          child: MediaTranscriptView(
            text: text,
            look: look,
            type: MediaLayoutText.of(context),
            state: MediaPlaybackSelect.stateOf(context, row.itemId),
            held: _seek.isHeld,
            tint:
                widget.fileRowColors?.seekPlayed ??
                widget.fileRowColors?.disc ??
                ChromeThemeScope.paletteOf(context).accent,
            selection: selects ? widget.selection : null,
            messageId: widget.messageId,
            comesIn: _opened.contains(row.itemId),
          ),
        ),
      );
    }
  }

  // --- Build --------------------------------------------------------------

  Widget _hover(MediaCell cell, Widget child) {
    final look = _gestures.hover;
    if (look == null || widget.selection == null) return child;
    final radii = cell.radii;
    return Stack(
      clipBehavior: Clip.none,
      children: [
        child,
        Positioned.fill(
          child: IgnorePointer(
            child: AnimatedOpacity(
              opacity: _hovered == cell.itemId ? 1 : 0,
              duration: look.duration,
              child: ClipRRect(
                borderRadius: BorderRadius.only(
                  topLeft: Radius.circular(radii.topLeft),
                  topRight: Radius.circular(radii.topRight),
                  bottomLeft: Radius.circular(radii.bottomLeft),
                  bottomRight: Radius.circular(radii.bottomRight),
                ),
                child: ColoredBox(color: look.color),
              ),
            ),
          ),
        ),
      ],
    );
  }

  // A cell on its way out stands in a block of its own.
  MediaBlock _leavingBlock(MediaCell cell) {
    final rect = cell.rect;
    if (cell.kind.isPicture)
      return MediaBlock.mosaic(rect: rect, cells: [cell]);
    if (cell.kind == MediaItemKind.round && rect.width == rect.height) {
      return MediaBlock.round(
        rect: rect,
        cell: cell,
        geometry: MediaRoundGeometry(
          look: widget.policy.rows.round.look,
          idle: rect.width,
          grown: rect.width,
          growth: 0,
          standsRight: false,
          hasButton: false,
        ),
      );
    }
    return MediaBlock.fileStack(rect: rect, cells: [cell]);
  }

  Widget _decorate(MediaBlock block, MediaCell cell, Widget built) =>
      _node(block, cell, _hover(cell, built));

  @override
  Widget build(BuildContext context) {
    final stack = Stack(
      clipBehavior: Clip.none,
      children: [
        for (final (block, cell) in _cells)
          if (block is! MediaBlock$LinkPreview)
            widget.cellBuilder(context, block, cell, _decorate),
        ..._transcriptViews(context),
        if (_cardBlock
            case final MediaBlock$LinkPreview block &&
                MediaBlock$LinkPreview(card: final card?))
          _card(context, block, card),
        if (widget.leavingCard
            case final MediaBlock$LinkPreview block &&
                MediaBlock$LinkPreview(card: final card?))
          Positioned.fromRect(
            rect: card.rect,
            child: IgnorePointer(
              child: ExcludeSemantics(
                child: Opacity(
                  opacity: widget.leavingCardOpacity,
                  child: LinkPreviewCardView(
                    block: block,
                    card: card,
                    policy: widget.policy.linkPreview,
                    colors: widget.linkPreviewColors,
                    pressable: false,
                  ),
                ),
              ),
            ),
          ),
        // A cell on its way out is no part any more: drawn bare.
        for (final cell in widget.layout.exiting)
          widget.cellBuilder(context, _leavingBlock(cell), cell, _bare),
      ],
    );
    final rows = MediaRowHoldScope(
      hold: _seek.hold,
      child: MediaRoundScanScope(scan: _scan.state, child: stack),
    );
    if (widget.selection == null) return rows;
    return Listener(
      behavior: HitTestBehavior.translucent,
      onPointerDown: (event) => _pointer = event.kind,
      child: MouseRegion(
        cursor: _cursor,
        opaque: false,
        onHover: _onHover,
        onExit: _onExit,
        child: rows,
      ),
    );
  }

  static Widget _bare(MediaBlock block, MediaCell cell, Widget built) => built;

  // --- Link preview card --------------------------------------------------

  Widget _card(
    BuildContext context,
    MediaBlock$LinkPreview block,
    LinkPreviewCard card,
  ) {
    final page = block.page;
    final strings = ChromeStringsScope.mediaOf(context);
    final selection = widget.selection;
    final messageId = widget.messageId;
    final inSelection = _inSelection && selection != null && messageId != null;
    VoidCallback? tapOf(LinkPreviewZone zone) => switch (selection) {
      final selection? when inSelection =>
        selection.isSelectable(messageId)
            ? () => selection.toggle(messageId)
            : null,
      _ => switch (_cardPart(zone)) {
        final part? => () => _activateCard(part),
        null => null,
      },
    };
    final media = switch (block.media) {
      final cell? => widget.cellBuilder(
        context,
        block,
        cell,
        _decorate,
        origin: card.rect.topLeft,
      ),
      null => null,
    };
    final view = LinkPreviewCardView(
      key: _cardKey,
      block: block,
      card: card,
      policy: widget.policy.linkPreview,
      colors: widget.linkPreviewColors,
      media: media,
      pressable: !_inSelection,
      correlation: widget.correlation,
    );
    return Positioned.fromRect(
      key: const ValueKey('linkPreviewCard'),
      rect: card.rect,
      child: Opacity(
        opacity: widget.cardOpacity,
        child: Stack(
          clipBehavior: Clip.none,
          children: [
            Positioned.fill(
              child: Semantics(
                container: true,
                label: strings.cardLabel(
                  title: page.title,
                  text: page.description.plain,
                ),
                onTap: tapOf(LinkPreviewZone.body),
              ),
            ),
            view,
            if (card.button case final button?)
              Positioned.fromRect(
                rect: button.rect.shift(-card.rect.topLeft),
                child: Semantics(
                  container: true,
                  button: true,
                  label: button.label,
                  onTap: tapOf(LinkPreviewZone.button),
                ),
              ),
          ],
        ),
      ),
    );
  }
}
