import 'dart:async';
import 'dart:ui' as ui show Image;

import 'package:chat_ui/src/media_viewer/chat_media_gallery.dart';
import 'package:chat_ui/src/media_viewer/chat_media_history.dart';
import 'package:chat_ui/src/media_viewer/chat_media_origins.dart';
import 'package:chat_ui/src/media_viewer/chat_media_viewer.dart';
import 'package:chat_ui/src/media_viewer/chat_viewer_chrome.dart';
import 'package:chat_ui/src/view_once/skin/view_once_hint.dart';
import 'package:chat_ui/src/view_once/skin/view_once_picture_row.dart';
import 'package:chat_ui/src/view_once/skin/view_once_scope.dart';
import 'package:chat_ui/src/view_once/skin/view_once_seal.dart';
import 'package:chat_ui/src/view_once/skin/view_once_slots.dart';
import 'package:chat_ui/src/view_once/skin/view_once_style.dart';
import 'package:chat_ui/src/view_once/spent_media_words.dart';
import 'package:chat_ui/src/view_once/view_once_controller.dart';
import 'package:chat_ui/src/view_once/view_once_request.dart';
import 'package:chat_ui/src/view_once/view_once_state.dart';
import 'package:chrome_foundation/chrome_foundation.dart';
import 'package:content_model/content_model.dart' show MediaLifetime$Seconds;
import 'package:flutter/foundation.dart' show ValueListenable;
import 'package:flutter/widgets.dart';
import 'package:message_media/message_media.dart' show MediaViewerRequest;
import 'package:mpx_core/mpx_core.dart'
    show
        AssetCacheProvider,
        AssetViewSkin,
        MediaLoadingStyle,
        MediaLoadingStyleScope;
import 'package:mpx_player/mpx_player.dart'
    show PlayerLease, PlayerPhase, PlayerState, PlayerView;
import 'package:mpx_ui/mpx_ui.dart';

/// The viewer a photo or a video opened once is looked at in: the chat's
/// media viewer on that one item, with its own zoom, drag and player, and
/// nothing to do with the item but look.
///
/// It says what the item is and its caption, never who sent it. A mark in its
/// bar says that it is seen once; a press on it brings the words, which also
/// come by themselves as `ViewOncePictureRules.hint` says. When the item is
/// opened and when its content goes is the [ViewOnceController]'s.
///
/// Spent, the picture leaves the way it was dragged; one that keeps its
/// content (the user sent it, or its seconds are not over) goes back to its
/// row.
///
/// What stays for some seconds has their countdown for a mark, which takes no
/// press; the viewer closes at its end.
///
/// ```dart
/// ViewOncePictureSurface.open(
///   context,
///   once: once,
///   request: ViewOnceRequest(entry: entry, peerName: 'Ada'),
///   tap: viewerRequest,
///   chat: viewerContext,
///   style: ViewOnceStyle.of(platform),
///   onRefused: denials.show,
/// );
/// ```
abstract final class ViewOncePictureSurface {
  /// The key of the mark in the viewer's bar.
  static const ValueKey<String> markKey = ValueKey('view-once-mark');

  /// Opens [request], the tap [tap] on its cell, by [once]; completes once
  /// the viewer has gone. A second call while one is open does nothing.
  ///
  /// [chat] is what the chat's own viewer opens with: its media state, its
  /// players and where it shows its messages. Its lists and its actions are
  /// not used. [row] tells what the cell draws over the picture now, or null
  /// once it is gone: the picture leaves and lands with it. [onRefused] hears why the item did not open.
  static Future<void> open(
    BuildContext context, {
    required ViewOnceController once,
    required ViewOnceRequest request,
    required MediaViewerRequest tap,
    required ChatMediaViewerContext chat,
    required ViewOnceStyle style,
    ValueGetter<ViewOncePictureRow?>? row,
    ViewOnceSlots slots = const ViewOnceSlots(),
    ValueChanged<ViewOnceRefusal>? onRefused,
  }) async {
    // What the cell draws looks as in the chat.
    final themes = InheritedTheme.capture(
      from: context,
      to: Navigator.of(context).context,
    );
    switch (await once.open(request)) {
      case ViewOnceOpening$Ignored():
        return;
      case ViewOnceOpening$Refused(:final reason):
        return onRefused?.call(reason);
      case ViewOnceOpening$Opened():
        break;
    }
    if (once.isDisposed || once.value is ViewOnceState$Closed) return;
    if (!context.mounted) {
      once
        ..close()
        ..left();
      return;
    }
    // The keyboard is the user's: the viewer closes it, and nothing brings it
    // back.
    FocusManager.instance.primaryFocus?.unfocus();
    await Navigator.of(context).push<void>(
      PageRouteBuilder<void>(
        opaque: false,
        transitionDuration: Duration.zero,
        reverseTransitionDuration: Duration.zero,
        pageBuilder: (_, _, _) => ChromeTextRoot(
          child: _Viewer(
            once: once,
            request: request,
            tap: tap,
            chat: chat,
            style: style,
            slots: slots,
            row: row,
            themes: themes,
          ),
        ),
      ),
    );
  }
}

class _Viewer extends StatefulWidget {
  const _Viewer({
    required this.once,
    required this.request,
    required this.tap,
    required this.chat,
    required this.style,
    required this.slots,
    required this.row,
    required this.themes,
  });

  final ViewOnceController once;
  final ViewOnceRequest request;
  final MediaViewerRequest tap;
  final ChatMediaViewerContext chat;
  final ViewOnceStyle style;
  final ViewOnceSlots slots;
  final ValueGetter<ViewOncePictureRow?>? row;
  final CapturedThemes themes;

  @override
  State<_Viewer> createState() => _ViewerState();
}

class _ViewerState extends State<_Viewer> with SingleTickerProviderStateMixin {
  final ViewerController _viewer = ViewerController();
  final GlobalKey _mark = GlobalKey();
  late final ChatMediaEntry _entry = _entryOf(widget.request, widget.chat);
  late final ChatMediaGallery _gallery = ChatMediaGallery(
    chatId: widget.chat.chatId,
    anchor: _entry,
    message: [_entry],
    downloadContext: widget.chat.downloadContext,
  );
  late final ChatMediaOrigins _origins = ChatMediaOrigins(
    gallery: _gallery,
    state: widget.chat.state,
    request: widget.tap,
    visibleBand: widget.chat.visibleBand,
    landsOverlays: () => _row != null,
  );
  late final _OnceOrigins _bridge = _OnceOrigins(
    _origins,
    staysAway: () => _wasOpen && widget.once.spendsAtClose,
    onLeaves: _leaveRow,
  );

  // How far the picture is from its cell: it starts with the viewer's own
  // flight, there and back, and keeps its time.
  late final AnimationController _away = AnimationController(vsync: this);
  late ViewerPolicy _policy;

  // How media loads outside of the viewer.
  late MediaLoadingStyle _look;
  late AssetViewSkin _skin;
  ViewOncePictureRow? _row;
  bool _hasLeft = false;

  late final _VideoEnd _video = _VideoEnd(
    lease: () => _viewer.videoLease,
    cover: _cover,
  );
  bool _wasOpen = false;
  bool _isGoing = false;
  ValueListenable<PlayerState>? _player;

  @override
  void initState() {
    super.initState();
    _row = widget.row?.call();
    unawaited(_gallery.open());
    _viewer.addListener(_onViewer);
    widget.once.addListener(_onOnce);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _look = MediaLoadingStyleScope.resolve(context);
    _skin = MediaLoadingStyleScope.skinOf(context) ?? AssetViewSkin.stock;
    final base = ViewerPolicyScope.resolve(context);
    final own = base.copyWith(
      plainCloseSlides: true,
      video: base.video.copyWith(loops: ViewerVideoRules.loopNever),
    );
    _policy = widget.style.pictureMotion?.over(own) ?? own;
  }

  void _leaveRow() {
    if (_hasLeft) return;
    _hasLeft = true;
    unawaited(
      _away.animateTo(
        1,
        duration: _policy.openDuration,
        curve: _policy.openCurve,
      ),
    );
  }

  // What it lands in is the cell as it is now: its time may run.
  void _goHome() {
    if (_bridge.originOf(_gallery.state.data.anchorIndex) == null) return;
    setState(() => _row = widget.row?.call() ?? _row);
    unawaited(
      _away.animateTo(
        0,
        duration: _policy.closeDuration,
        curve: _policy.openCurve,
      ),
    );
  }

  // Over the picture and over what plays in its place. What it draws loads by
  // the look outside: it is no picture of the viewer's.
  Widget _cover() => Builder(
    builder: (_) => switch (_row) {
      final row? => widget.themes.wrap(
        MediaLoadingStyleScope(
          style: (_) => _look,
          skin: _skin,
          child: ViewOncePictureCover(row: row, away: _away),
        ),
      ),
      null => const SizedBox.shrink(),
    },
  );

  @override
  void dispose() {
    _away.dispose();
    _follow(null);
    _viewer.removeListener(_onViewer);
    final once = widget.once..removeListener(_onOnce);
    // The viewer above it in the tree still tells the bridge and the gallery
    // that it goes, and the rows cannot change while the tree is locked.
    scheduleMicrotask(() {
      if (!once.isDisposed && once.value is! ViewOnceState$Closed) {
        once
          ..close()
          ..left();
      }
      _origins.release();
      _viewer.dispose();
      _gallery.dispose();
    });
    super.dispose();
  }

  static ChatMediaEntry _entryOf(
    ViewOnceRequest request,
    ChatMediaViewerContext chat,
  ) {
    final item = request.entry.item;
    final id = request.entry.messageId;
    for (final entry in chat.entriesOf(id)) {
      if (entry.id == item.id) return entry;
    }
    return ChatMediaEntry(
      messageId: id,
      item: item,
      sender: '',
      date: DateTime.fromMillisecondsSinceEpoch(0),
    );
  }

  void _onViewer() {
    if (!mounted) return;
    if (_viewer.isOpen) {
      _wasOpen = true;
      _lookForPicture();
      // It ended before the viewer could close.
      if (widget.once.value is ViewOnceState$Leaving) _onOnce();
    } else if (_wasOpen && !_isGoing) {
      _isGoing = true;
      _goHome();
      // It begins to close, whoever asked: the row turns under it.
      widget.once.close();
    }
  }

  /// A photo is there once the viewer is open; a video, once its player shows
  /// a frame, so that one that cannot be played is not spent.
  void _lookForPicture() {
    if (widget.request.kind != ViewOnceKind.video ||
        widget.chat.players == null) {
      return widget.once.arrived();
    }
    _follow(_viewer.videoLease?.state);
    _onPlayer();
  }

  // At its end a video closes or starts again, as the controller says.
  void _onPlayer() {
    final player = _player?.value;
    if (!mounted || player == null) return;
    if (player.firstFrameRendered) widget.once.arrived();
    if (player.phase != PlayerPhase.ended) return;
    widget.once.playedThrough();
    if (widget.once.value is ViewOnceState$Shown) _viewer.videoLease?.play();
  }

  // The countdown is no button.
  Widget _barButton(BuildContext context, ViewerBarButton button) =>
      widget.request.isTimed && button.label == _markLabel
      ? SizedBox.square(dimension: button.extent, child: button.child)
      : ChatViewerChrome.inkBarButton(context, button);

  String get _markLabel {
    final strings = ChromeStringsScope.viewOnceOf(context);
    return switch (widget.request.entry.item.lifetime) {
      MediaLifetime$Seconds(:final seconds) => strings.veiled.seconds(seconds),
      _ => ViewOnceHint.textOf(strings, widget.request),
    };
  }

  void _follow(ValueListenable<PlayerState>? player) {
    if (identical(player, _player)) return;
    _player?.removeListener(_onPlayer);
    _player = player?..addListener(_onPlayer);
  }

  void _onOnce() {
    if (!mounted) return;
    if (widget.once.value is ViewOnceState$Leaving) unawaited(_viewer.close());
  }

  void _onClosed() {
    widget.once.left();
    if (mounted) Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    final strings = ChromeStringsScope.viewOnceOf(context);
    final caption = _entry.caption;
    return ViewOnceScope(
      controller: widget.once,
      request: widget.request,
      style: widget.style,
      slots: widget.slots,
      open: kAlwaysCompleteAnimation,
      ringOpen: kAlwaysCompleteAnimation,
      child: Stack(
        fit: StackFit.expand,
        children: [
          MediaLoadingStyleScope(
            style: (_) => _look,
            skin: AssetViewSkin(
              reveal: (_, _, picture) =>
                  Stack(fit: StackFit.expand, children: [picture, _cover()]),
            ).over(_skin),
            child: MediaViewer(
              source: _gallery,
              initialIndex: _gallery.state.data.anchorIndex,
              bridge: _bridge,
              policy: _policy,
              videoHost: _video,
              scope: AssetCacheProvider.maybeOf(context),
              players: widget.chat.players,
              controller: _viewer,
              flightLink: widget.chat.flightLink,
              onClosed: _onClosed,
              chrome: ViewerChrome(
                barButton: _barButton,
                title: (_, _, _) => Text(
                  VeiledMediaWords.ofItem(
                    widget.request.entry.item.kind,
                    strings.veiled,
                  ),
                ),
                caption: (_, _, _) => switch (caption) {
                  final caption? when caption.isNotEmpty => Text(caption),
                  _ => null,
                },
                actions: (_, _) => [
                  ViewerAction(
                    label: _markLabel,
                    icon: KeyedSubtree(
                      key: ViewOncePictureSurface.markKey,
                      child: ViewOnceSeal(key: _mark),
                    ),
                    inBar: true,
                    onSelected: (_) => widget.once.toggleHint(),
                  ),
                ],
                backIcon: const ChromeIcon(ChromeIconId.back),
                settingsIcon: const ChromeIcon(ChromeIconId.settings),
                playIcon: const ChromeIcon(ChromeIconId.play),
                pauseIcon: const ChromeIcon(ChromeIconId.pause),
                playPauseIcon: (context, {required playing}) =>
                    AnimatedChromeGlyph(
                      glyph: ChatViewerChrome.playPauseGlyph,
                      state: playing
                          ? ChromePlayPauseGlyphState.pause
                          : ChromePlayPauseGlyphState.play,
                    ),
              ),
            ),
          ),
          if (!widget.request.isTimed)
            _HintLayer(viewer: _viewer, once: widget.once, mark: _mark),
        ],
      ),
    );
  }
}

/// Leaves the end of a video to the surface: the viewer would go back to its
/// first frame and show the controls. What its cell draws lies over the player
/// too.
final class _VideoEnd implements ViewerVideoHost {
  const _VideoEnd({required this.lease, required this.cover});

  final ValueGetter<PlayerLease?> lease;

  /// What lies over the picture on its way.
  final ValueGetter<Widget> cover;

  static final Listenable _never = Listenable.merge(const []);

  @override
  Listenable get changes => _never;

  @override
  bool leads(GalleryItem item) => true;

  @override
  bool usesEffects(GalleryItem item) => false;

  @override
  bool hasTimeline(GalleryItem item) => false;

  @override
  ViewerVideoHold? holdOf(GalleryItem item) => null;

  @override
  Widget? buildPicture(BuildContext context, GalleryItem item) =>
      switch (lease()) {
        final lease? when item.poster == null => Stack(
          fit: StackFit.expand,
          children: [
            PlayerView(lease: lease, fit: BoxFit.cover),
            cover(),
          ],
        ),
        _ => null,
      };

  @override
  bool back() => false;
}

/// The words under the mark, while the viewer's bar shows.
class _HintLayer extends StatefulWidget {
  const _HintLayer({
    required this.viewer,
    required this.once,
    required this.mark,
  });

  final ViewerController viewer;
  final ViewOnceController once;
  final GlobalKey mark;

  @override
  State<_HintLayer> createState() => _HintLayerState();
}

class _HintLayerState extends State<_HintLayer> {
  // Where the mark is; found once a frame has laid it out, and again when the
  // window changes.
  Rect? _target;

  @override
  void initState() {
    super.initState();
    widget.once.addListener(_find);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    MediaQuery.sizeOf(context);
    MediaQuery.paddingOf(context);
    WidgetsBinding.instance.addPostFrameCallback((_) => _find());
  }

  @override
  void dispose() {
    widget.once.removeListener(_find);
    super.dispose();
  }

  void _find() {
    if (!mounted || widget.once.value is! ViewOnceState$Shown) return;
    final mark = widget.mark.currentContext;
    if (mark == null || !mark.mounted) return;
    final box = mark.findRenderObject();
    final layer = context.findRenderObject();
    if (box is! RenderBox || layer is! RenderBox) return;
    if (!box.hasSize || !layer.hasSize) return;
    final target = box.localToGlobal(Offset.zero, ancestor: layer) & box.size;
    if (target != _target) setState(() => _target = target);
  }

  @override
  Widget build(BuildContext context) {
    final target = _target;
    if (target == null) return const SizedBox.expand();
    final once = ViewOnceScope.of(context);
    final hint = ViewOnceHint(
      target: target,
      width: MediaQuery.sizeOf(context).width,
      isBelow: true,
    );
    return ListenableBuilder(
      listenable: widget.viewer,
      builder: (context, child) {
        final shows = widget.viewer.controlsVisible;
        return IgnorePointer(
          ignoring: !shows,
          child: AnimatedOpacity(
            opacity: shows ? 1 : 0,
            duration: ChromeMotionScope.of(
              context,
            ).speed.scale(once.style.seal.hides),
            child: child,
          ),
        );
      },
      child: once.slots.hint?.call(context, once, hint) ?? hint,
    );
  }
}

/// The chat's origins, but for an item that is spent as the viewer closes: its
/// row has turned by then, and the picture has nowhere to go back to.
final class _OnceOrigins implements OriginBridge {
  const _OnceOrigins(
    this._chat, {
    required this.staysAway,
    required this.onLeaves,
  });

  final ChatMediaOrigins _chat;
  final ValueGetter<bool> staysAway;

  /// Called as the picture leaves its cell, in the call that starts the flight.
  final VoidCallback onLeaves;

  @override
  GalleryOrigin? originOf(int index) =>
      staysAway() ? null : _chat.originOf(index);

  @override
  Future<void> reveal(int index) => _chat.reveal(index);

  @override
  void setHidden(int index, {required bool hidden}) {
    _chat.setHidden(index, hidden: hidden);
    if (hidden) onLeaves();
  }

  @override
  void setCovered(int index, {required bool covered}) =>
      _chat.setCovered(index, covered: covered);

  @override
  void handBack(int index, Duration position) =>
      _chat.handBack(index, position);

  @override
  ui.Image? frameOf(int index) => _chat.frameOf(index);
}
