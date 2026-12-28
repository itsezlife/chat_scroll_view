import 'dart:math' as math;

import 'package:chrome_foundation/chrome_foundation.dart';
import 'package:content_assets/content_assets.dart';
import 'package:content_model/content_model.dart'
    show MediaItemId, MediaLifetime;
import 'package:flutter/foundation.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/widgets.dart';
import 'package:message_media/src/chrome/media_veil.dart';
import 'package:message_media/src/layout/media_corner_radii.dart';
import 'package:message_media/src/layout/media_layout.dart';
import 'package:message_media/src/layout/media_round_geometry.dart';
import 'package:message_media/src/layout/media_transcript.dart';
import 'package:message_media/src/motion/media_round_motion.dart';
import 'package:message_media/src/motion/media_round_wait.dart';
import 'package:message_media/src/outgoing/media_send_state.dart';
import 'package:message_media/src/paint/media_box_cell.dart';
import 'package:message_media/src/paint/media_cell_builders.dart';
import 'package:message_media/src/paint/media_once_mark_view.dart';
import 'package:message_media/src/paint/media_picture_view.dart';
import 'package:message_media/src/paint/media_playback_select.dart';
import 'package:message_media/src/paint/media_round_clock.dart';
import 'package:message_media/src/paint/media_round_painters.dart';
import 'package:message_media/src/paint/media_round_scan_view.dart';
import 'package:message_media/src/paint/media_row_cell.dart';
import 'package:message_media/src/paint/media_row_hold.dart';
import 'package:message_media/src/paint/media_stillness_view.dart';
import 'package:message_media/src/paint/media_transcript_button.dart';
import 'package:message_media/src/paint/media_voice_row_cell.dart';
import 'package:message_media/src/playback/media_item_playback.dart';
import 'package:message_media/src/playback/media_playback_state.dart';
import 'package:message_media/src/policy/row/media_round_row_look.dart';
import 'package:message_media/src/policy/row/media_round_row_policy.dart';
import 'package:message_media/src/policy/row/media_round_row_slots.dart';
import 'package:message_media/src/policy/row/media_row_policy.dart';
import 'package:message_media/src/policy/row/media_voice_row_look.dart'
    show MediaOnceMark;
import 'package:mpx_core/mpx_core.dart';

/// The default cell of a round video message.
///
/// | Its item | What it shows |
/// | --- | --- |
/// | rests | the silent loop, the length, and a control only where it does not loop or is not here (`MediaRowPolicy.roundMarkOf`) |
/// | is a slot's | the loop held on its last frame until the player has a picture ([MediaItemPlayback.pictureOf]), that picture over it; the ring, the time; grown where the layout grew it |
/// | leaves the slot | the loop again, the ring on its way out |
/// | goes once it is opened | its still picture under a spoiler's cover, a play control with the mark of one seen once |
/// | has its transcript open | a voice row ([MediaVoiceRowCell]) with the picture in its disc and its time at the length |
///
/// Where nothing plays pictures (`MediaItemPlayback.playsPictures`) the loop
/// runs on under the ring.
///
/// The parts are where the block laid them out ([MediaRoundGeometry]), and
/// each can be a builder of the host's (`MediaRoundRowPolicy.slots`). One
/// ticker moves all of it (`MediaRoundMotion`) and repaints; it runs while
/// the item plays and until the last change has settled.
///
/// Nothing here takes a touch: a press is shown, and its tap, its drag and
/// its hold are the media view's body part hits.
class MediaRoundCell extends StatefulWidget {
  /// The cell of [data], in [block].
  const MediaRoundCell({required this.data, required this.block, super.key});

  /// The [MediaCellBuilder] of the default round; a plain file row where the
  /// layout step has no round form.
  static Widget builder(BuildContext context, MediaCellData data) =>
      switch (data.block) {
        final MediaBlock$Round block => MediaRoundCell(
          data: data,
          block: block,
        ),
        _ => MediaRowCell.builder(context, data),
      };

  /// The preset the loop of [data] in [block] is attached with: decoded at
  /// the size at rest, whatever the circle has grown to, so growing binds
  /// nothing anew.
  static AssetPreset presetFor(
    MediaCellData data,
    MediaBlock$Round block, {
    required double devicePixelRatio,
  }) => ContentAssetPresets.roundVideo(
    diameter: math.max(1, block.geometry.idle),
    devicePixelRatio: devicePixelRatio,
    autoplay: data.autoplay,
  );

  /// The cell drawn.
  final MediaCellData data;

  /// Its block.
  final MediaBlock$Round block;

  @override
  State<MediaRoundCell> createState() => _MediaRoundCellState();
}

class _MediaRoundCellState extends State<MediaRoundCell>
    with SingleTickerProviderStateMixin {
  // A step that ends every motion there is.
  static const Duration _whole = Duration(seconds: 10);

  // How far past the player's last word its position is drawn on.
  static const Duration _ahead = Duration(milliseconds: 300);

  late final Ticker _ticker;
  Duration _ticked = Duration.zero;

  final ValueNotifier<MediaRoundMotion> _motion = ValueNotifier(
    MediaRoundMotion.rest,
  );
  final ValueNotifier<MediaRoundWait> _wait = ValueNotifier(
    MediaRoundWait.none,
  );

  ValueListenable<MediaPlaybackState>? _state;
  ValueListenable<MediaRowHold?>? _hold;
  MediaPlaybackState _last = const MediaPlaybackState.idle();
  Duration _since = Duration.zero;
  bool _animates = true;

  MediaRoundRowPolicy get _policy =>
      (widget.data.rows ?? const MediaRowPolicy.android()).round;

  MediaRoundRowLook get _look => _policy.look;

  MediaPlaybackState$Active? get _active => switch (_state?.value) {
    final MediaPlaybackState$Active active => active,
    _ => null,
  };

  bool get _showsBars =>
      _look.clock.bars != null &&
      (_active != null || widget.data.contentOpened);

  @override
  void initState() {
    super.initState();
    _ticker = createTicker(_onTick);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final first = _state == null;
    final wasAnimating = _animates;
    _animates = !MediaQuery.disableAnimationsOf(context);
    final item = widget.data.item;
    final state = MediaRowHoldScope.barOf(
      context,
      item.id,
      total: item.descriptor.duration,
    );
    _hold = MediaRowHoldScope.maybeOf(context);
    if (state != _state) {
      _state?.removeListener(_onState);
      _state = state..addListener(_onState);
      _last = state.value;
      _since = Duration.zero;
    }
    if (first) _advance(_whole);
    if (first || wasAnimating != _animates) _run();
  }

  @override
  void didUpdateWidget(MediaRoundCell oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.data.contentOpened != widget.data.contentOpened ||
        oldWidget.data.rows != widget.data.rows) {
      _run();
    }
  }

  @override
  void dispose() {
    _state?.removeListener(_onState);
    _ticker.dispose();
    _motion.dispose();
    _wait.dispose();
    super.dispose();
  }

  void _onState() {
    final now = _state!.value;
    if (now == _last) return;
    _last = now;
    _since = Duration.zero;
    _run();
  }

  void _run() {
    if (!_animates) {
      if (_ticker.isActive) _ticker.stop();
      _advance(_whole);
      return;
    }
    if (_settled || _ticker.isActive) return;
    _ticked = Duration.zero;
    _ticker.start();
  }

  void _onTick(Duration elapsed) {
    final dt = elapsed - _ticked;
    _ticked = elapsed;
    _since += dt;
    _advance(dt);
    if (_settled) _ticker.stop();
  }

  bool get _isHeld => switch (_hold?.value) {
    final hold? => hold.isHeld && hold.itemId == widget.data.item.id,
    null => false,
  };

  bool get _settled {
    final active = _active;
    return _motion.value.isSettled(
          _look.ring,
          isActive: active != null,
          isPaused: active?.phase == MediaPlaybackPhase.paused,
          progress: _progressOf(active),
          isHeld: _isHeld,
          showsBars: _showsBars,
          movesBars: true,
        ) &&
        _wait.value.isSettled(
          isWaiting: active?.phase == MediaPlaybackPhase.loading,
        );
  }

  // The position runs on between the player's own words, a little.
  double _progressOf(MediaPlaybackState$Active? active) {
    if (active == null) return 0;
    final total = active.duration ?? widget.data.item.descriptor.duration;
    if (active.phase != MediaPlaybackPhase.playing ||
        total == null ||
        total <= Duration.zero ||
        !_animates) {
      return active.fractionOf(widget.data.item.descriptor.duration);
    }
    final ahead = (_since < _ahead ? _since : _ahead) * active.speed;
    return ((active.position + ahead).inMicroseconds / total.inMicroseconds)
        .clamp(0.0, 1.0);
  }

  void _advance(Duration dt) {
    final active = _active;
    _motion.value = _motion.value.advance(
      dt,
      look: _look.ring,
      isActive: active != null,
      isPaused: active?.phase == MediaPlaybackPhase.paused,
      isHeld: _isHeld,
      progress: _progressOf(active),
      showsBars: _showsBars,
    );
    if (_motion.value.crossed) {
      ChromeCues.play(ChromeMoment.roundSeamCrossed);
    }
    _wait.value = _wait.value.advance(
      dt,
      buffering: _policy.buffering,
      isActive: active != null,
      isWaiting: active?.phase == MediaPlaybackPhase.loading,
    );
  }

  @override
  Widget build(BuildContext context) {
    final block = widget.block;
    final data = widget.data;
    final origin = data.cell.rect.topLeft;
    final circle = block.circle.shift(-origin);
    final slots = _policy.slots;
    final openness = block.openness;
    final row = block.row;
    final veiled = _policy.veils(data.item.lifetime);
    // One that stays for some seconds is not seen once.
    final mark = veiled && data.item.lifetime == MediaLifetime.once
        ? _look.once
        : null;
    Widget at(Rect rect, Widget child, {MediaRoundSlotBuilder? slot}) =>
        Positioned.fromRect(
          rect: rect,
          child: slot?.call(context, data, child) ?? child,
        );
    return SizedBox.fromSize(
      size: data.cell.rect.size,
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          Positioned.fromRect(
            key: const ValueKey('picture'),
            rect: block.picture.shift(-origin),
            child: () {
              final stock = _RoundPicture(data: data, block: block);
              return slots.picture?.call(context, data, stock) ?? stock;
            }(),
          ),
          if (openness < 1) ...[
            at(
              circle,
              ValueListenableBuilder(
                valueListenable: _motion,
                builder: (context, motion, _) => motion.isAtRest
                    ? const SizedBox.shrink()
                    : RepaintBoundary(
                        child: CustomPaint(
                          key: const ValueKey('round-ring'),
                          painter: MediaRoundRingPainter(
                            motion: _motion,
                            look: _look.ring,
                            opacity: 1 - openness,
                          ),
                        ),
                      ),
              ),
              slot: slots.ring,
            ),
            if (_look.pausedGlyph case final glyph?)
              at(
                Rect.fromCenter(
                  center: circle.center,
                  width: glyph.extent,
                  height: glyph.extent,
                ),
                _PausedGlyph(motion: _motion, glyph: glyph, look: _look),
                slot: slots.pausedGlyph,
              ),
            at(
              Rect.fromCenter(
                center: circle.center,
                width: _look.controlExtent,
                height: _look.controlExtent,
              ),
              Opacity(
                opacity: 1 - openness,
                child: _RoundControl(
                  data: data,
                  block: block,
                  wait: _wait,
                  extent: _look.controlExtent,
                  mark: mark,
                ),
              ),
            ),
            if (mark case final mark?)
              at(
                Rect.fromCircle(
                  center: circle.center + mark.shift,
                  radius: mark.radius,
                ),
                IgnorePointer(child: _RoundOnceMark(mark)),
              ),
            at(
              circle,
              MediaRoundScanView(itemId: data.item.id, look: _look.scan),
              slot: slots.scan,
            ),
            if (!veiled || _policy.timesViewOnce)
              Positioned(
                left: block.geometry.clockLeft + block.rect.left - origin.dx,
                top: block.geometry.clockTop + block.rect.top - origin.dy,
                height: _look.clock.height,
                child: Opacity(
                  opacity: 1 - openness,
                  child: () {
                    final stock = MediaRoundClock(
                      item: data.item,
                      contentOpened: data.contentOpened,
                      policy: _policy,
                      motion: _motion,
                    );
                    return slots.clock?.call(context, data, stock) ?? stock;
                  }(),
                ),
              ),
            if (block.button case final button?
                when block.geometry.buttonOpacity > 0)
              at(
                button.shift(-origin),
                Opacity(
                  opacity: block.geometry.buttonOpacity * (1 - openness),
                  child: _RoundButton(
                    data: data,
                    transcript: block.transcript ?? const MediaTranscript(),
                    look: _look.button,
                  ),
                ),
                slot: slots.transcriptButton,
              ),
          ],
          if ((row, data.fileStack) case (
            final row?,
            final stack?,
          ) when openness > 0)
            Positioned.fill(
              child: Opacity(
                opacity: openness,
                child: MediaVoiceRowCell(
                  data: data,
                  row: row,
                  policy: stack,
                  round: MediaVoiceRowRound(
                    preset: MediaRoundCell.presetFor(
                      data,
                      block,
                      devicePixelRatio: MediaQuery.devicePixelRatioOf(context),
                    ),
                    scrim: _look.discScrim,
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

/// The parts of a round video's row as it stands at rest, each alone: for a
/// surface that takes the message out of its row and gives it back, so that it
/// leaves with, and lands in, what the row draws.
///
/// ```dart
/// if (MediaRoundRest.of(mediaView.dataOf(item.id)) case final rest?)
///   SizedBox.square(dimension: rest.diameter, child: rest.veil),
/// ```
@immutable
final class MediaRoundRest {
  const MediaRoundRest._(this._data, this._block);

  /// The parts of the round of [data]; null when it is no round's.
  static MediaRoundRest? of(MediaCellData? data) => switch (data?.block) {
    final MediaBlock$Round block => MediaRoundRest._(data!, block),
    _ => null,
  };

  final MediaCellData _data;
  final MediaBlock$Round _block;

  MediaRoundRowPolicy get _policy =>
      (_data.rows ?? const MediaRowPolicy.android()).round;

  /// How wide the circle is in its row.
  double get diameter => _block.circle.shortestSide;

  /// The still picture, the same decode as the row's. It fills its box.
  Widget get still => Builder(
    builder: (context) => ContentAssetView(
      content: _data.item.descriptor.key,
      preset: MediaRoundCell.presetFor(
        _data,
        _block,
        devicePixelRatio: MediaQuery.devicePixelRatioOf(context),
      ),
      downloadContext: _data.downloadContext,
    ),
  );

  /// The cover over the picture of an item that goes once it is opened, for a
  /// box [diameter] wide; null where the row has none.
  Widget? get veil => _policy.veils(_data.item.lifetime)
      ? Builder(builder: (context) => _veilOf(context, _data, _block))
      : null;

  /// What stands in the circle's middle, the mark of one seen once with it, in
  /// a box as large as the control. It takes no touch.
  Widget get control {
    final look = _policy.look;
    final mark =
        _policy.veils(_data.item.lifetime) &&
            _data.item.lifetime == MediaLifetime.once
        ? look.once
        : null;
    final extent = look.controlExtent;
    return IgnorePointer(
      child: SizedBox.square(
        dimension: extent,
        child: Stack(
          clipBehavior: Clip.none,
          fit: StackFit.expand,
          children: [
            _RoundControl(
              data: _data,
              block: _block,
              wait: const AlwaysStoppedAnimation(MediaRoundWait.none),
              extent: extent,
              mark: mark,
              rests: true,
            ),
            if (mark case final mark?)
              Positioned.fromRect(
                rect: Rect.fromCircle(
                  center: Offset(extent / 2, extent / 2) + mark.shift,
                  radius: mark.radius,
                ),
                child: _RoundOnceMark(mark),
              ),
          ],
        ),
      ),
    );
  }

  static Widget _veilOf(
    BuildContext context,
    MediaCellData data,
    MediaBlock$Round block,
  ) => MediaBoxCell.veilOf(
    context,
    data,
    cell: data.cell.copyWith(
      rect: block.picture,
      radii: MediaCornerRadii.all(block.picture.shortestSide / 2),
    ),
  );
}

/// The mark of one seen once.
class _RoundOnceMark extends StatelessWidget {
  const _RoundOnceMark(this.mark);

  final MediaOnceMark mark;

  @override
  Widget build(BuildContext context) => MediaOnceMarkView(
    key: const ValueKey('once-mark'),
    mark: mark,
    disc: MediaLoadingStyleScope.resolve(context).status.discColor,
    color: const Color(0xFFFFFFFF),
  );
}

/// The picture in its circle: the loop, and the player's picture over it.
class _RoundPicture extends StatelessWidget {
  const _RoundPicture({required this.data, required this.block});

  final MediaCellData data;
  final MediaBlock$Round block;

  @override
  Widget build(BuildContext context) {
    final item = data.item;
    final round = (data.rows ?? const MediaRowPolicy.android()).round;
    final playsPictures =
        MediaItemPlaybackScope.maybeOf(context)?.playsPictures ?? false;
    final preset = MediaRoundCell.presetFor(
      data,
      block,
      devicePixelRatio: MediaQuery.devicePixelRatioOf(context),
    );
    // Held, not hidden: what it drew last stays until the player's picture
    // covers it.
    Widget loop({required bool stands}) => TickerMode(
      enabled: !stands,
      child: ContentAssetView(
        key: const ValueKey('round-loop'),
        content: item.descriptor.key,
        preset: preset,
        downloadContext: data.downloadContext,
        holdsWhileTickersOff: stands,
      ),
    );
    final picture = MediaStillnessView(
      item: item,
      stills: round.stills,
      builder: (context, {required stands}) => MediaPlaybackSelect(
        state: MediaPlaybackSelect.stateOf(context, item.id),
        select: (state) => playsPictures && state is MediaPlaybackState$Active,
        builder: (context, active) => MediaRowPictureGate(
          itemId: item.id,
          reports: active,
          builder: (context, {required hasPicture}) => _RowPicture(
            itemId: item.id,
            shows: active && hasPicture,
            outset: round.look.pictureOutset,
            loop: loop(stands: stands || active),
          ),
        ),
      ),
    );
    return ClipOval(
      child: round.veils(item.lifetime)
          ? Stack(
              fit: StackFit.expand,
              children: [picture, MediaRoundRest._veilOf(context, data, block)],
            )
          : picture,
    );
  }
}

/// The loop, and the player's picture over it while it [shows]; the loop is
/// one element whichever it is.
class _RowPicture extends StatelessWidget {
  const _RowPicture({
    required this.itemId,
    required this.shows,
    required this.outset,
    required this.loop,
  });

  final MediaItemId itemId;
  final bool shows;
  final double outset;
  final Widget loop;

  @override
  Widget build(BuildContext context) => Stack(
    fit: StackFit.expand,
    clipBehavior: Clip.none,
    children: [
      loop,
      if (shows)
        MediaPictureView(
          itemId: itemId,
          standIn: const SizedBox.expand(),
          outset: outset,
          pictureKey: const ValueKey('round-picture'),
        ),
    ],
  );
}

/// What stands in the middle of a round that does not simply loop or play.
class _RoundControl extends StatelessWidget {
  const _RoundControl({
    required this.data,
    required this.block,
    required this.wait,
    required this.extent,
    this.mark,
    this.rests = false,
  });

  final MediaCellData data;
  final MediaBlock$Round block;

  /// Whether it looks as if nothing played the item, whatever does.
  final bool rests;

  final ValueListenable<MediaRoundWait> wait;
  final double extent;

  /// The mark on it, which it leaves room for.
  final MediaOnceMark? mark;

  @override
  Widget build(BuildContext context) => IgnorePointer(
    child: AssetLoadStateBuilder(
      content: data.item.descriptor.key.mediaKey,
      preset: MediaRoundCell.presetFor(
        data,
        block,
        devicePixelRatio: MediaQuery.devicePixelRatioOf(context),
      ),
      scope: ContentAssetProvider.maybeOf(context)?.media,
      downloadContext: data.downloadContext,
      builder: (context, load, _) => MediaPlaybackSelect(
        state: rests
            ? MediaPlaybackSelect.idle
            : MediaRowHoldScope.controlOf(context, data.item.id),
        select: (state) =>
            (data.rows ?? const MediaRowPolicy.android()).roundMarkOf(
              data.sendState == MediaSendState.failed
                  ? MediaStatus.none
                  : load.status(),
              state,
              loops: data.autoplay,
            ),
        builder: (context, shown) => ValueListenableBuilder(
          valueListenable: wait,
          builder: (context, wait, _) {
            final (status, opacity) = switch (shown) {
              final shown? => (shown, 1.0),
              null => (const MediaStatus.progress(null), wait.opacity),
            };
            if (opacity == 0) return const SizedBox.shrink();
            final isFlame =
                status == const MediaStatus.icon(MediaStatusIcon.play) &&
                (data.rows ?? const MediaRowPolicy.android()).round.flames(
                  data.item.lifetime,
                );
            // The disc is the control's own; the mark lies over it here.
            var stock = isFlame
                ? SizedBox.square(
                    dimension: extent,
                    child: FittedBox(
                      child: MediaVeilDisc(
                        lifetime: MediaLifetime.none,
                        look: data.chrome?.veil ?? const MediaVeilLook(),
                      ),
                    ),
                  )
                : MediaStatusControl(status: status, diameter: extent);
            if (mark case final mark?) {
              stock = ClipPath(clipper: _MarkClipper(mark), child: stock);
            }
            return Opacity(
              key: const ValueKey('round-control'),
              opacity: opacity,
              child:
                  MediaBoxCell.skinOf(
                    data,
                    keepsFailed: true,
                  ).status?.call(context, load, stock) ??
                  stock,
            );
          },
        ),
      ),
    ),
  );
}

class _MarkClipper extends CustomClipper<Path> {
  const _MarkClipper(this.mark);

  final MediaOnceMark mark;

  @override
  Path getClip(Size size) => mark.cutFrom(
    Path()..addRect(Offset.zero & size),
    centre: size.center(Offset.zero),
  );

  @override
  bool shouldReclip(_MarkClipper oldClipper) => oldClipper.mark != mark;
}

/// The play glyph of a paused round.
class _PausedGlyph extends StatelessWidget {
  const _PausedGlyph({
    required this.motion,
    required this.glyph,
    required this.look,
  });

  final ValueListenable<MediaRoundMotion> motion;
  final MediaRoundPausedGlyph glyph;
  final MediaRoundRowLook look;

  @override
  Widget build(BuildContext context) => ValueListenableBuilder(
    valueListenable: motion,
    builder: (context, at, child) => at.pause == 0 || at.isAtRest
        ? const SizedBox.shrink()
        : Opacity(
            opacity: at.pause * at.opacity,
            child: Transform.scale(
              scale:
                  glyph.fromScale +
                  (1 - glyph.fromScale) * look.ring.pausedShareOf(at),
              child: child,
            ),
          ),
    child: CustomPaint(painter: MediaRoundPlayPainter(glyph.color)),
  );
}

/// The transcribe button beside the circle.
class _RoundButton extends StatelessWidget {
  const _RoundButton({
    required this.data,
    required this.transcript,
    required this.look,
  });

  final MediaCellData data;
  final MediaTranscript transcript;
  final MediaRoundButtonLook look;

  @override
  Widget build(BuildContext context) {
    final rows = data.rows ?? const MediaRowPolicy.android();
    final corners = BorderRadius.circular(look.radius);
    return ChromeInk(
      color: look.color.withValues(alpha: .2),
      borderRadius: corners,
      onTap: null,
      yieldsTap: data.pressable,
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: look.background,
          borderRadius: corners,
        ),
        child: MediaTranscriptGlyph(
          transcript: transcript,
          look: rows.transcript,
          color: look.color,
        ),
      ),
    );
  }
}
