import 'dart:async';

import 'package:chat_ui/src/view_once/skin/view_once_button.dart';
import 'package:chat_ui/src/view_once/skin/view_once_dust.dart';
import 'package:chat_ui/src/view_once/skin/view_once_dust_view.dart';
import 'package:chat_ui/src/view_once/skin/view_once_frame.dart';
import 'package:chat_ui/src/view_once/skin/view_once_hint.dart';
import 'package:chat_ui/src/view_once/skin/view_once_round.dart';
import 'package:chat_ui/src/view_once/skin/view_once_round_row.dart';
import 'package:chat_ui/src/view_once/skin/view_once_scope.dart';
import 'package:chat_ui/src/view_once/skin/view_once_slots.dart';
import 'package:chat_ui/src/view_once/skin/view_once_style.dart';
import 'package:chat_ui/src/view_once/view_once_controller.dart';
import 'package:chat_ui/src/view_once/view_once_request.dart';
import 'package:chat_ui/src/view_once/view_once_state.dart';
import 'package:chrome_foundation/chrome_foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:message_media/message_media.dart' show MediaItemPlaybackScope;

/// Builds the message on a view-once surface: a voice message's bubble, or a
/// round video's still picture, which the surface cuts to a circle.
///
/// It is built from what the message was as it opened: the host may have
/// mapped it again without its content by then.
typedef ViewOnceMessageBuilder =
    Widget Function(BuildContext context, ViewOnceScope once);

/// The surface a view-once item plays on, over the whole app: a route of the
/// chrome's boxes, under a chrome text root.
///
/// The message comes out of its row, plays, and goes back to it or, spent, to
/// dust. How it looks is a [ViewOnceStyle], its single parts [ViewOnceSlots];
/// what it does is the [ViewOnceController]'s.
///
/// ```dart
/// // In the chat, the row leaves its place while the item is away.
/// ViewOnceRow(once: once, itemId: item.id, part: voiceShape, child: bubble);
///
/// // On a tap on the row:
/// ViewOnceSurface.open(
///   context,
///   once: once,
///   request: ViewOnceRequest(entry: entry, peerName: 'Ada'),
///   style: ViewOnceStyle.of(platform),
///   anchor: () => ViewOnceAnchor.between(rowBox, chatBox, part: voiceRect()),
///   message: (context, surface) => VoiceBubble(
///     message,
///     policy: ViewOnceMedia.over(chatPolicy, surface.style),
///   ),
///   onRefused: denials.show,
/// );
/// ```
///
/// A `BackdropSnapshotSource` around the app's navigator gives it the blurred
/// chat behind the message; without one it dims the chat.
abstract final class ViewOnceSurface {
  /// The key of the button that closes it.
  static const ValueKey<String> closeKey = ValueKey('view-once-close');

  /// Opens [request] by [once]; completes once the surface has gone. A second
  /// call while one is open does nothing.
  ///
  /// [anchor] tells where the message is in the chat, exactly as [message]
  /// draws it (`ViewOnceAnchor.between(part:)`), or null while it is not
  /// on the screen; it is asked on each frame of the way back, so the message
  /// goes to where its row is then. [round] is what else the row of a round
  /// video draws, which leaves and lands with it. [onRefused] hears why the item did not
  /// open, or could not go on, once the surface has gone. [overlay] lays the
  /// host's notices over the surface.
  static Future<void> open(
    BuildContext context, {
    required ViewOnceController once,
    required ViewOnceRequest request,
    required ViewOnceStyle style,
    required ValueGetter<ViewOnceAnchor?> anchor,
    required ViewOnceMessageBuilder message,
    ViewOnceRoundRow? round,
    ViewOnceSlots slots = const ViewOnceSlots(),
    ValueChanged<ViewOnceRefusal>? onRefused,
    TransitionBuilder? overlay,
  }) async {
    // Its text looks as in the row, whatever the row's own is.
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
    final look = style.backdrop;
    final palette = ChromeThemeScope.paletteOf(context);
    final tone = look.toneOf(palette.brightness);
    final still = BackdropSnapshot.capture(
      context,
      downscale: look.downscale,
      blurRadius: look.blur,
      background: palette.surfaceDim,
      tone: BackdropSnapshot.toneMatrix(
        saturation: tone.saturation,
        brightness: tone.brightness,
      ),
    );
    ViewOnceRefusal? late;
    try {
      await ChromeBoxLayer.open<void>(
        context,
        barrierColor: const Color(0x00000000),
        barrierDismissible: false,
        // The surface moves its own parts, each in its time.
        transitionDuration: Duration.zero,
        overlay: overlay,
        builder: (context) => ChromeTextRoot(
          child: _Surface(
            once: once,
            request: request,
            style: style,
            slots: slots,
            anchor: anchor,
            message: (context, once) => themes.wrap(
              Builder(builder: (context) => message(context, once)),
            ),
            round: round,
            still: still,
            onRefused: (refusal) => late = refusal,
          ),
        ),
      );
    } finally {
      still?.dispose();
    }
    if (late case final late?) onRefused?.call(late);
  }
}

class _Surface extends StatefulWidget {
  const _Surface({
    required this.once,
    required this.request,
    required this.style,
    required this.slots,
    required this.anchor,
    required this.message,
    required this.round,
    required this.still,
    required this.onRefused,
  });

  final ViewOnceController once;
  final ViewOnceRequest request;
  final ViewOnceStyle style;
  final ViewOnceSlots slots;
  final ValueGetter<ViewOnceAnchor?> anchor;
  final ViewOnceMessageBuilder message;
  final ViewOnceRoundRow? round;
  final BackdropSnapshot? still;
  final ValueChanged<ViewOnceRefusal> onRefused;

  @override
  State<_Surface> createState() => _SurfaceState();
}

class _SurfaceState extends State<_Surface> with TickerProviderStateMixin {
  late final AnimationController _open = AnimationController(vsync: this);
  late final AnimationController _ring = AnimationController(vsync: this);
  final GlobalKey _picture = GlobalKey();

  // The row's last known place, in the surface's coordinates.
  ViewOnceAnchor? _anchor;
  bool _hasBegun = false;

  // How it goes, once it does, and where the message stood then.
  ViewOnceLeave? _leave;
  Rect? _stood;

  // The question's own box, while it is asked.
  BuildContext? _question;
  bool _isAsking = false;

  ChromeMotionSpeed get _speed => ChromeMotionScope.of(context).speed;
  ViewOnceMotion get _motion =>
      widget.style.motionOf(isRound: widget.request.isRound);

  @override
  void initState() {
    super.initState();
    widget.once.addListener(_look);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_hasBegun) return;
    _hasBegun = true;
    _anchor = _findAnchor();
    _open.addListener(_tellRow);
    _tellRow();
    _open.animateTo(
      1,
      duration: _speed.scale(_motion.open),
      curve: _motion.openCurve,
    );
    _ring.animateTo(
      1,
      duration: _speed.scale(_motion.open * _motion.stretch),
      curve: _motion.openCurve,
    );
    // It may have ended before its first frame.
    scheduleMicrotask(_look);
  }

  @override
  void dispose() {
    final once = widget.once..removeListener(_look);
    _open.dispose();
    _ring.dispose();
    // The route went without asking: the item goes with it.
    if (!once.isDisposed && once.value is! ViewOnceState$Closed) {
      scheduleMicrotask(() {
        once
          ..close()
          ..left();
      });
    }
    super.dispose();
  }

  /// The row now, in the coordinates of the navigator the surface covers.
  ViewOnceAnchor? _findAnchor() {
    final anchor = widget.anchor();
    if (anchor == null) return null;
    final home = Navigator.of(context).context.findRenderObject();
    if (home is! RenderBox || !home.attached) return anchor;
    final shift = -home.localToGlobal(Offset.zero);
    return ViewOnceAnchor(
      rect: anchor.rect.shift(shift),
      viewport: anchor.viewport.shift(shift),
    );
  }

  // Whether the message is on a way between its row and here.
  bool get _travels => switch (_leave) {
    null => _motion.travels && _anchor != null,
    final leave => leave == ViewOnceLeave.toRow,
  };

  /// The rest of the row's bubble goes along with the message.
  void _tellRow() {
    if (widget.once.isDisposed) return;
    widget.once.moved(switch (_anchor) {
      final anchor? when _travels => ViewOnceAway(
        _open.value.clamp(0.0, 1.0),
        _frameIn(_windowOf(context)).message.topLeft - anchor.rect.topLeft,
      ),
      _ => ViewOnceAway.gone,
    });
  }

  void _look() {
    if (!mounted) return;
    switch (widget.once.value) {
      case ViewOnceState$Shown(:final isAsking):
        isAsking ? _ask() : _closeQuestion();
      case final ViewOnceState$Leaving state:
        _closeQuestion();
        if (_leave == null) unawaited(_go(state));
      case ViewOnceState$Closed():
        _closeQuestion();
        if (_leave == null) ChromeBoxLayer.closeBox(context);
    }
  }

  // --- The question ---

  Future<void> _ask() async {
    if (_isAsking) return;
    _isAsking = true;
    final strings = ChromeStringsScope.viewOnceOf(context);
    final isRound = widget.request.isRound;
    final answer = await ChromeAlert.open<bool>(
      context,
      barrierLabel: strings.goOn,
      builder: (context) {
        _question = context;
        return ChromeAlert(
          title: isRound ? strings.closeRoundTitle : strings.closeVoiceTitle,
          message: isRound ? strings.closeRoundText : strings.closeVoiceText,
          confirm: strings.delete,
          cancel: strings.goOn,
          onAnswer: (answer) => ChromeBoxLayer.closeBox(context, answer),
        );
      },
    );
    _question = null;
    _isAsking = false;
    if (!mounted) return;
    answer ?? false ? widget.once.close() : widget.once.keepPlaying();
  }

  void _closeQuestion() {
    final question = _question;
    _question = null;
    if (question != null && question.mounted) ChromeBoxLayer.closeBox(question);
  }

  // --- The way out ---

  Future<void> _go(ViewOnceState$Leaving state) async {
    if (state.refusal case final refusal?) widget.onRefused(refusal);
    final row = _findAnchor();
    final window = _windowOf(context);
    var leave = ViewOnceLeave.of(state, widget.style, hasRow: row != null);
    final stood = _messageRect(window);
    final isStill = _speed.isInstant;
    if (leave == ViewOnceLeave.toDust && (isStill || !_crumble(stood))) {
      leave = ViewOnceLeave.fades;
    }
    setState(() {
      _leave = leave;
      _stood = stood;
    });
    _tellRow();
    final isBack = leave == ViewOnceLeave.toRow;
    final motion = _motion;
    if (state.isSpent && motion.spentDelay > Duration.zero && !isStill) {
      await Future<void>.delayed(_speed.scale(motion.spentDelay));
      if (!mounted) return;
    }
    final time = _speed.scale(state.isSpent ? motion.spent : motion.back);
    unawaited(
      _ring.animateTo(
        0,
        duration: time * motion.stretch,
        curve: motion.backCurve,
      ),
    );
    await _open.animateTo(
      0,
      duration: time,
      curve: isBack || state.isSpent ? motion.backCurve : Curves.linear,
    );
    if (!mounted) return;
    widget.once.left();
    if (mounted) ChromeBoxLayer.closeBox(context);
  }

  /// Leaves the message's picture over the app to crumble, whatever is under
  /// it by then; false when there is no picture.
  bool _crumble(Rect stood) {
    final look = widget.style.dust;
    final overlay = Navigator.of(context).overlay;
    final box = _picture.currentContext?.findRenderObject();
    if (look == null || overlay == null || box is! RenderBox) return false;
    final picture = ViewOncePictured.of(
      _picture.currentContext,
      pixelRatio: View.of(context).devicePixelRatio,
    );
    if (picture == null) return false;
    late final OverlayEntry entry;
    entry = OverlayEntry(
      builder: (_) => Positioned(
        left: stood.left,
        top: stood.top,
        child: ViewOnceDustView(
          dust: ViewOnceDust(Size.copy(box.size), look),
          picture: picture,
          onDone: () => entry
            ..remove()
            ..dispose(),
        ),
      ),
    );
    overlay.insert(entry);
    return true;
  }

  // --- What is drawn ---

  static Size _windowOf(BuildContext context) => MediaQuery.sizeOf(context);

  ViewOnceAnchor _anchorIn(Size window) =>
      _anchor ??
      ViewOnceAnchor(
        rect: Rect.fromCenter(
          center: window.center(Offset.zero),
          width: (window.width * 0.7).clamp(0, 300),
          height: 60,
        ),
        viewport: Offset.zero & window,
      );

  ViewOnceFrame _frameIn(Size window) => ViewOnceFrame.at(
    _motion.travels && _anchor != null ? _open.value : 1,
    anchor: _anchorIn(window),
    window: window,
    bars: MediaQuery.viewPaddingOf(context),
    style: widget.style,
    isRound: widget.request.isRound,
  );

  Rect _messageRect(Size window) => _stood ?? _frameIn(window).message;

  /// How opaque the message is: it fades where it does not travel.
  double get _shown => switch (_leave) {
    ViewOnceLeave.toRow => 1,
    ViewOnceLeave.toDust => 0,
    ViewOnceLeave.fades => _open.value,
    null => _motion.travels && _anchor != null ? 1 : _open.value,
  };

  KeyEventResult _onKey(FocusNode node, KeyEvent event) {
    if (event.logicalKey == LogicalKeyboardKey.escape) {
      if (event is KeyDownEvent) widget.once.back();
      return KeyEventResult.handled;
    }
    return widget.once.policy.takesKeys
        ? KeyEventResult.handled
        : KeyEventResult.ignored;
  }

  void _resume() {
    if (widget.once.resume() case final refusal?) widget.onRefused(refusal);
  }

  @override
  Widget build(BuildContext context) {
    final window = _windowOf(context);
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) widget.once.back();
      },
      child: Focus(
        autofocus: true,
        onKeyEvent: _onKey,
        child: ViewOnceScope(
          controller: widget.once,
          request: widget.request,
          style: widget.style,
          slots: widget.slots,
          open: _open,
          ringOpen: _ring,
          child: MediaItemPlaybackScope(
            playback: widget.once.playback,
            child: SizedBox.expand(
              // A keyboard on its way down moves nothing here.
              child: OverflowBox(
                alignment: Alignment.topLeft,
                minWidth: window.width,
                maxWidth: window.width,
                minHeight: window.height,
                maxHeight: window.height,
                child: Builder(builder: (context) => _parts(context, window)),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _parts(BuildContext context, Size window) {
    final once = ViewOnceScope.of(context);
    final slots = widget.slots;
    final backdrop = _Backdrop(still: widget.still);
    final built = widget.message(context, once);
    final Widget content;
    if (widget.request.isRound) {
      final round = ViewOnceRound(
        still: built,
        row: widget.round,
        travels: _travels,
      );
      content = slots.round?.call(context, once, round) ?? round;
    } else {
      content = built;
    }
    final message = GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: _resume,
      child: ViewOncePictured(key: _picture, child: content),
    );
    const close = ViewOnceButton();
    final button = SafeArea(
      child: Align(
        alignment: Alignment.bottomCenter,
        child: Padding(
          padding: EdgeInsets.only(bottom: widget.style.button.bottom),
          child: KeyedSubtree(
            key: ViewOnceSurface.closeKey,
            child: slots.close?.call(context, once, close) ?? close,
          ),
        ),
      ),
    );
    return Stack(
      fit: StackFit.expand,
      children: [
        slots.backdrop?.call(context, once, backdrop) ?? backdrop,
        GestureDetector(
          behavior: HitTestBehavior.opaque,
          excludeFromSemantics: true,
          onTap: widget.once.pressOutside,
        ),
        AnimatedBuilder(
          animation: _open,
          builder: (context, child) {
            if (_leave == ViewOnceLeave.toRow) {
              _anchor = _findAnchor() ?? _anchor;
            }
            final frame = _frameIn(window);
            final rect = _leave == ViewOnceLeave.toRow
                ? frame.message
                : _messageRect(window);
            final isRound = widget.request.isRound;
            return ClipRect(
              clipper: _Clip(
                _leave == null || _leave == ViewOnceLeave.toRow
                    ? frame.clip
                    : Offset.zero & window,
              ),
              child: Stack(
                clipBehavior: Clip.none,
                children: [
                  Positioned(
                    left: rect.left,
                    top: rect.top,
                    width: rect.width,
                    height: isRound ? rect.height : null,
                    child: Opacity(opacity: _shown, child: child),
                  ),
                ],
              ),
            );
          },
          child: message,
        ),
        FadeTransition(opacity: _open, child: button),
        AnimatedBuilder(
          animation: _open,
          builder: (context, _) {
            final hint = ViewOnceHint(
              target: _messageRect(window),
              width: window.width,
            );
            return slots.hint?.call(context, once, hint) ?? hint;
          },
        ),
      ],
    );
  }
}

class _Backdrop extends StatelessWidget {
  const _Backdrop({required this.still});

  final BackdropSnapshot? still;

  @override
  Widget build(BuildContext context) {
    final once = ViewOnceScope.of(context);
    final look = once.style.backdrop;
    final still = this.still;
    if (still == null) {
      return FadeTransition(
        opacity: once.open,
        child: ColoredBox(color: look.bare),
      );
    }
    final palette = ChromeThemeScope.paletteOf(context);
    return Stack(
      fit: StackFit.expand,
      children: [
        BackdropSnapshotView(snapshot: still, opacity: once.open),
        FadeTransition(
          opacity: once.open,
          child: ColoredBox(color: look.dimOf(palette.brightness)),
        ),
      ],
    );
  }
}

class _Clip extends CustomClipper<Rect> {
  const _Clip(this.rect);

  final Rect rect;

  @override
  Rect getClip(Size size) => rect;

  @override
  bool shouldReclip(_Clip oldClipper) => oldClipper.rect != rect;
}
