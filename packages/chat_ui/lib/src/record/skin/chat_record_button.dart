import 'dart:async';

import 'package:chat_ui/src/record/chat_record_press_area.dart';
import 'package:chat_ui/src/record/skin/chat_record_kind_hint.dart';
import 'package:chat_ui/src/record/skin/chat_record_kind_menu.dart';
import 'package:chat_ui/src/record/skin/chat_record_side_hint.dart';
import 'package:chat_ui/src/record/skin/chat_record_skin.dart';
import 'package:chat_ui/src/record/skin/chat_record_style.dart';
import 'package:chat_ui/src/record/skin/chat_record_transcript.dart';
import 'package:chat_ui/src/record/skin/record_frames.dart';
import 'package:chat_ui/src/record/skin/record_moment.dart';
import 'package:chat_ui/src/record/skin/record_painters.dart';
import 'package:chat_ui/src/record/skin/record_preview_painters.dart';
import 'package:chrome_foundation/chrome_foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:mpx_core/mpx_core.dart' show RecordInputClass, RecordWidthClass;

/// Builds one part of the record control from its [skin].
///
/// The part repaints itself: it listens to the skin, or draws with a painter
/// that does.
typedef ChatRecordPartBuilder =
    Widget Function(BuildContext context, ChatRecordSkin skin);

/// The composer's record button with everything that comes over it: the
/// circle, the lock, and a cancelled recording on its way into the bin.
///
/// It goes around the button the composer draws, where a bare
/// [ChatRecordPressArea] would (it has one inside):
///
/// ```dart
/// ActionDescriptor(
///   id: 'record',
///   onPointer: record.onPointer,
///   wrap: (context, button) => ChatRecordButton(skin: skin, child: button),
///   …
/// )
/// ```
///
/// The parts are in the overlay, over the page and under every route pushed
/// later. Each is drawn around the middle of the button, in the middle of a
/// box of [extent], and a host replaces it with a builder.
class ChatRecordButton extends StatefulWidget {
  /// A record button of [skin] around the composer's own [child].
  const ChatRecordButton({
    required this.skin,
    required this.child,
    this.circleBuilder,
    this.lockBuilder,
    this.leaveBuilder,
    this.dropBuilder,
    this.flightBuilder,
    this.onceBuilder,
    this.sideHintBuilder,
    this.kindHintBuilder,
    this.transcriptBuilder,
    this.kindMenuLook,
    this.kindMenuEntries,
    this.onOfferKinds,
    this.onFocusHighlight,
    super.key,
  });

  /// What is drawn.
  final ChatRecordSkin skin;

  /// The composer's button.
  final Widget child;

  /// The circle with its waves and glyph; null for the stock one.
  final ChatRecordPartBuilder? circleBuilder;

  /// The lock; null for the stock one. A tap on it while it is the pause is
  /// this widget's to hear.
  final ChatRecordPartBuilder? lockBuilder;

  /// What outlives the row as the recording leaves: the dot of a sent one, the
  /// grains and the bin of a cancelled one; null for the stock ones.
  final ChatRecordPartBuilder? leaveBuilder;

  /// The circle of a paused recording on its way into the send button and the
  /// trim line, drawn by `skin.drop`; null for the stock one.
  final ChatRecordPartBuilder? dropBuilder;

  /// The circle of a sent recording on its way into its row, drawn by
  /// `skin.flightFrame`; null for the stock one.
  final ChatRecordPartBuilder? flightBuilder;

  /// The button over the pause that lets the recording be opened only once,
  /// there while `skin.offersOnce`; null for the stock one. A tap on it is this
  /// widget's to hear.
  final ChatRecordPartBuilder? onceBuilder;

  /// The hint beside these buttons, `skin.sideHint`; null for the stock box.
  final ChatRecordPartBuilder? sideHintBuilder;

  /// The hint after a tap that tells what holding and tapping the button does;
  /// null for the stock box.
  final ChatRecordPartBuilder? kindHintBuilder;

  /// The words of the recording over the row, `skin.transcript`; null for the
  /// stock field. It is as wide as its place and grows upwards.
  final ChatRecordPartBuilder? transcriptBuilder;

  /// How the menu of what to record looks, where a click records; null for
  /// [ChatRecordKindMenu.stockLook].
  final ChromeMenuLook? kindMenuLook;

  /// The rows of that menu; null for [ChatRecordKindMenu.entriesOf].
  final ChatRecordKindEntries? kindMenuEntries;

  /// Offers the kinds in place of that menu; null for the menu.
  final ChatRecordKindsPresenter? onOfferKinds;

  /// Hears whether the keyboard's focus is to be shown on the button.
  final ValueChanged<bool>? onFocusHighlight;

  /// The box the parts are drawn in, the button's middle in its middle. They
  /// may draw past it.
  static const Size extent = Size(400, 520);

  @override
  State<ChatRecordButton> createState() => _ChatRecordButtonState();
}

class _ChatRecordButtonState extends State<ChatRecordButton> {
  late ChatRecordStyle _style;
  final LayerLink _link = LayerLink();
  final OverlayPortalController _portal = OverlayPortalController();

  ChatRecordSkin get _skin => widget.skin;

  @override
  void initState() {
    super.initState();
    _attach();
    if (_isShown) _portal.show();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _tellWindow();
  }

  // The button is there before anything is recorded, the rows are not.
  void _tellWindow() => _skin
    ..speed = ChromeMotionScope.of(context).speed
    ..width = switch (ChromeWidthClass.of(context)) {
      ChromeWidthClass.compact => RecordWidthClass.narrow,
      _ => RecordWidthClass.wide,
    }
    ..input = switch (ChromeInputClass.of(context)) {
      ChromeInputClass.touch => RecordInputClass.touch,
      ChromeInputClass.mouse => RecordInputClass.mouse,
    };

  @override
  void didUpdateWidget(ChatRecordButton oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (identical(oldWidget.skin, widget.skin)) return;
    _detach(oldWidget.skin);
    _attach();
    _tellWindow();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _onSkin();
    });
  }

  @override
  void dispose() {
    _detach(_skin);
    _wordsLeave?.cancel();
    super.dispose();
  }

  void _attach() {
    _style = _skin.style;
    _skin
      ..addListener(_onSkin)
      ..transcript.addListener(_onWords)
      ..placeButton(_rect)
      ..record.addRegion(_overCircle);
  }

  void _detach(ChatRecordSkin skin) => skin
    ..removeListener(_onSkin)
    ..transcript.removeListener(_onWords)
    ..placeButton(null)
    ..record.removeRegion(_overCircle);

  void _onSkin() {
    if (_skin.style != _style) setState(() => _style = _skin.style);
    final isShown = _isShown;
    if (isShown == _portal.isShowing) return;
    isShown ? _portal.show() : _portal.hide();
  }

  bool get _isShown =>
      _skin.moment.isShown ||
      _skin.preview.isShown ||
      _skin.transcript.value != null ||
      (_wordsLeave?.isActive ?? false);

  /// The words outlast the control while their last ones are waited for; then
  /// they have the time to leave.
  Timer? _wordsLeave;

  void _onWords() {
    _wordsLeave?.cancel();
    if (_skin.transcript.value == null) {
      const frames = Duration(milliseconds: 50);
      final leave = _skin.speed.scale(_skin.style.transcript.leave.duration);
      _wordsLeave = Timer(leave + frames, () {
        if (mounted) _onSkin();
      });
    }
    _onSkin();
  }

  Rect? _rect() => switch (context.findRenderObject()) {
    final RenderBox box when box.attached && box.hasSize =>
      box.localToGlobal(Offset.zero) & box.size,
    _ => null,
  };

  bool _overCircle(Offset position) {
    final middle = _rect()?.center;
    final moment = _skin.moment;
    if (middle == null || !moment.isShown || _skin.preview.isShown) {
      return false;
    }
    final frame = RecordCircleFrame.at(moment, _skin.style);
    return (position - middle - _mirrored(frame.centre)).distance <=
        frame.radius;
  }

  Offset _mirrored(Offset place) =>
      _skin.record.isMirrored ? Offset(-place.dx, place.dy) : place;

  Widget _overlay(BuildContext context) => Stack(
    children: [
      ChatRecordTranscriptPlace(
        skin: _skin,
        link: _link,
        child: Builder(
          builder: (context) =>
              widget.transcriptBuilder?.call(context, _skin) ??
              ChatRecordTranscript(skin: _skin),
        ),
      ),
      _control(context),
    ],
  );

  Widget _control(BuildContext context) => Positioned(
    left: 0,
    top: 0,
    child: CompositedTransformFollower(
      link: _link,
      targetAnchor: Alignment.center,
      followerAnchor: Alignment.center,
      showWhenUnlinked: false,
      child: SizedBox.fromSize(
        size: ChatRecordButton.extent,
        child: ChromeTextRoot(
          child: Stack(
            clipBehavior: Clip.none,
            children: [
              if (_style.lock != null) _part(widget.lockBuilder, _stockLock),
              _part(widget.circleBuilder, _stockCircle),
              if (_style.preview.drop != null)
                _part(widget.dropBuilder, _stockDrop),
              _part(widget.leaveBuilder, _stockLeave),
              if (_style.flight != null)
                _part(widget.flightBuilder, _stockFlight),
              if (_style.preview.once != null && _style.lock != null)
                _part(null, _once),
              if (_style.lock != null)
                Positioned.fill(
                  child: ChatRecordSideHint(
                    skin: _skin,
                    builder: widget.sideHintBuilder,
                  ),
                ),
              Positioned.fill(
                child: _Taps(skin: _skin, mirrored: _mirrored),
              ),
            ],
          ),
        ),
      ),
    ),
  );

  Widget _part(ChatRecordPartBuilder? builder, ChatRecordPartBuilder stock) =>
      Positioned.fill(
        child: IgnorePointer(
          child: ExcludeSemantics(
            child: RepaintBoundary(
              child: Builder(
                builder: (context) => (builder ?? stock)(context, _skin),
              ),
            ),
          ),
        ),
      );

  Widget _once(BuildContext context, ChatRecordSkin skin) => ListenableBuilder(
    listenable: skin,
    builder: (context, _) => skin.offersOnce
        ? (widget.onceBuilder ?? _stockOnce)(context, skin)
        : const SizedBox.shrink(),
  );

  static Widget _stockOnce(BuildContext context, ChatRecordSkin skin) =>
      switch ((skin.style.preview.once, skin.style.lock)) {
        (final spec?, final lock?) => CustomPaint(
          size: Size.infinite,
          painter: RecordOncePainter(
            skin: skin,
            spec: spec,
            lock: lock,
            tokens: ChromeThemeScope.recordOf(context),
            icons: ChromeIconScope.of(context),
            isMirrored: Directionality.of(context) == TextDirection.rtl,
          ),
        ),
        _ => const SizedBox.shrink(),
      };

  static Widget _stockFlight(BuildContext context, ChatRecordSkin skin) =>
      CustomPaint(
        painter: RecordFlightPainter(
          skin: skin,
          tokens: ChromeThemeScope.recordOf(context),
          icons: ChromeIconScope.of(context),
          isMirrored: Directionality.of(context) == TextDirection.rtl,
        ),
      );

  static Widget _stockDrop(BuildContext context, ChatRecordSkin skin) =>
      CustomPaint(
        painter: RecordDropPainter(
          skin: skin,
          tokens: ChromeThemeScope.recordOf(context),
          icons: ChromeIconScope.of(context),
          isMirrored: Directionality.of(context) == TextDirection.rtl,
        ),
      );

  static Widget _stockLock(BuildContext context, ChatRecordSkin skin) =>
      switch (skin.style.lock) {
        final spec? => CustomPaint(
          painter: RecordLockPainter(
            skin: skin,
            spec: spec,
            tokens: ChromeThemeScope.recordOf(context),
            icons: ChromeIconScope.of(context),
            isMirrored: Directionality.of(context) == TextDirection.rtl,
          ),
        ),
        null => const SizedBox.shrink(),
      };

  static Widget _stockCircle(BuildContext context, ChatRecordSkin skin) =>
      CustomPaint(
        painter: RecordCirclePainter(
          skin: skin,
          tokens: ChromeThemeScope.recordOf(context),
          icons: ChromeIconScope.of(context),
          isMirrored: Directionality.of(context) == TextDirection.rtl,
        ),
      );

  static Widget _stockLeave(BuildContext context, ChatRecordSkin skin) =>
      CustomPaint(
        painter: RecordLeavePainter(
          skin: skin,
          tokens: ChromeThemeScope.recordOf(context),
          icons: ChromeIconScope.of(context),
          isMirrored: Directionality.of(context) == TextDirection.rtl,
        ),
      );

  @override
  Widget build(BuildContext context) => OverlayPortal(
    controller: _portal,
    overlayChildBuilder: _overlay,
    child: CompositedTransformTarget(
      link: _link,
      child: ChatRecordKindHint(
        skin: _skin,
        builder: widget.kindHintBuilder,
        child: ChatRecordKindMenu(
          skin: _skin,
          look: widget.kindMenuLook,
          entries: widget.kindMenuEntries,
          onOffer: widget.onOfferKinds,
          child: ChatRecordPressArea(
            controller: _skin.record,
            onFocusHighlight: widget.onFocusHighlight,
            child: RecordButtonFade(
              skin: _skin,
              frameOf: (moment) => switch (_skin.drop) {
                // The circle fades over it at the end.
                final drop? => RecordButtonFrame(
                  alpha: drop.circleAlpha < 1 ? 1 : 0,
                ),
                // A take that leaves leaves it to the composer.
                null when _skin.preview.leaving != null =>
                  const RecordButtonFrame(),
                null => RecordButtonFrame.record(moment, _skin.style),
              },
              child: widget.child,
            ),
          ),
        ),
      ),
    ),
  );
}

/// What a finger can do over the button once the recording is locked: send
/// with the whole circle, pause with the pill.
class _Taps extends StatelessWidget {
  const _Taps({required this.skin, required this.mirrored});

  final ChatRecordSkin skin;
  final Offset Function(Offset place) mirrored;

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: skin,
    builder: (context, _) {
      final moment = skin.moment;
      final middle = ChatRecordButton.extent.center(Offset.zero);
      final style = skin.style;
      final hasCircle =
          style.hasCircle && moment.isLocked && moment.leaving == null;
      final circle = hasCircle ? RecordCircleFrame.at(moment, style) : null;
      final lock = switch (style.lock) {
        final spec? when skin.lockMoment.isLocked => RecordLockFrame.at(
          skin.lockMoment,
          style,
          spec,
        ),
        _ => null,
      };
      final onceOver = switch (style.lock) {
        final spec? when skin.offersOnce && skin.onceMoment.isLocked =>
          RecordLockFrame.at(skin.onceMoment, style, spec),
        _ => null,
      };
      final strings = ChromeStringsScope.recordOf(context);
      final onPointer = skin.record.onPointer;
      return Stack(
        children: [
          if (circle != null)
            Positioned.fromRect(
              rect: Rect.fromCircle(
                center: middle + mirrored(circle.centre),
                radius: circle.radius,
              ),
              // The composer's button under it is the one that is spoken.
              child: ClipOval(
                child: Listener(
                  behavior: HitTestBehavior.opaque,
                  onPointerDown: onPointer,
                  onPointerMove: onPointer,
                  onPointerUp: onPointer,
                  onPointerCancel: onPointer,
                ),
              ),
            ),
          if (lock != null && lock.isPause)
            Positioned.fromRect(
              rect: lock.pill.shift(middle),
              child: _PillTap(
                label: skin.lockMoment.paused > 0
                    ? strings.resume
                    : strings.pause,
                onTap: skin.pause,
              ),
            ),
          if (onceOver != null && onceOver.isPause)
            Positioned.fromRect(
              rect: style.preview.once!.rectOver(onceOver.pill).shift(middle),
              child: _PillTap(
                label: strings.viewOnce,
                isToggled: skin.isOnce,
                onTap: skin.toggleOnce,
              ),
            ),
        ],
      );
    },
  );
}

/// A finger on one of the pills over the button.
class _PillTap extends StatelessWidget {
  const _PillTap({required this.label, required this.onTap, this.isToggled});

  final String label;
  final bool? isToggled;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, constraints) => Semantics(
      container: true,
      button: true,
      toggled: isToggled,
      label: label,
      child: ChromeInk(
        color: ChromeThemeScope.recordOf(
          context,
        ).lockIcon.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(constraints.maxWidth / 2),
        onTap: onTap,
        child: const SizedBox.expand(),
      ),
    ),
  );
}

/// One of the composer's own buttons as a [RecordButtonFrame] has it. It
/// stays laid out and spoken while it is not seen.
class RecordButtonFade extends StatelessWidget {
  /// Shows [child] as [frameOf] has it.
  const RecordButtonFade({
    required this.skin,
    required this.frameOf,
    required this.child,
    super.key,
  });

  /// What is drawn.
  final ChatRecordSkin skin;

  /// The button at a moment.
  final RecordButtonFrame Function(RecordMoment moment) frameOf;

  /// The composer's button.
  final Widget child;

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: skin,
    child: child,
    builder: (context, child) {
      final frame = frameOf(skin.backMoment);
      final turn = skin.record.isMirrored ? -frame.turn : frame.turn;
      return Opacity(
        opacity: frame.alpha.clamp(0, 1),
        alwaysIncludeSemantics: true,
        child: Transform.scale(
          scale: frame.scale,
          child: Transform.rotate(
            angle: turn * RecordButtonFrame.radians,
            child: child,
          ),
        ),
      );
    },
  );
}

/// The composer's button at the start of the row, whose place the dot and
/// then the bin take: it goes as a recording begins and turns in as the bin
/// turns out.
///
/// The host puts it around that button; without it the button only sits
/// under the bin for a moment.
class ChatRecordLeading extends StatelessWidget {
  /// The leading [child] beside the control of [skin].
  const ChatRecordLeading({required this.skin, required this.child, super.key});

  /// What is drawn.
  final ChatRecordSkin skin;

  /// The composer's button.
  final Widget child;

  @override
  Widget build(BuildContext context) => RecordButtonFade(
    skin: skin,
    frameOf: (moment) =>
        RecordButtonFrame.leading(moment, skin.style, skin.binTimes),
    child: child,
  );
}

/// The composer's text beside the control: it fades in after the row has
/// gone, a little later when the recording was sent.
///
/// The host puts it around what the row takes the place of; without it the
/// text is simply there.
class ChatRecordField extends StatelessWidget {
  /// The composer's [child] beside the control of [skin].
  const ChatRecordField({required this.skin, required this.child, super.key});

  /// What is drawn.
  final ChatRecordSkin skin;

  /// The composer's text.
  final Widget child;

  @override
  Widget build(BuildContext context) => RecordButtonFade(
    skin: skin,
    frameOf: (moment) => RecordButtonFrame.field(
      moment,
      skin.style,
      skin.binTimes,
      freesRow: skin.preview.leaving == null ? null : skin.previewFreesRow,
    ),
    child: child,
  );
}
