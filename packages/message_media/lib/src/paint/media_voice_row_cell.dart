import 'dart:math' as math;

import 'package:chrome_foundation/chrome_foundation.dart';
import 'package:content_assets/content_assets.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:message_media/src/layout/media_file_row.dart';
import 'package:message_media/src/layout/media_layout_text.dart';
import 'package:message_media/src/layout/media_transcript.dart';
import 'package:message_media/src/layout/media_voice_parts.dart';
import 'package:message_media/src/motion/media_waveform_frame.dart';
import 'package:message_media/src/outgoing/media_send_state.dart';
import 'package:message_media/src/paint/media_box_cell.dart';
import 'package:message_media/src/paint/media_cell_builders.dart';
import 'package:message_media/src/paint/media_level_view.dart';
import 'package:message_media/src/paint/media_play_morph_view.dart';
import 'package:message_media/src/paint/media_playback_select.dart';
import 'package:message_media/src/paint/media_row_cell.dart';
import 'package:message_media/src/paint/media_row_hold.dart';
import 'package:message_media/src/paint/media_transcript_button.dart';
import 'package:message_media/src/paint/media_waveform_view.dart';
import 'package:message_media/src/playback/media_playback_state.dart';
import 'package:message_media/src/policy/media_file_stack_policy.dart';
import 'package:message_media/src/policy/row/media_row_policy.dart';
import 'package:message_media/src/policy/row/media_voice_row_look.dart';
import 'package:message_media/src/policy/row/media_voice_row_policy.dart';
import 'package:message_media/src/policy/row/media_voice_row_slots.dart';
import 'package:message_media/src/state/message_media_state_scope.dart';
import 'package:mpx_core/mpx_core.dart';

/// The default cell of a voice message: its play control, its waveform and
/// its time.
///
/// | Part | What it shows |
/// | --- | --- |
/// | control | the disc with play, pause, or the download where all of the item is needed (`MediaRowPolicy.controlOf`); the level behind it while it plays; the mark of an item heard once |
/// | waveform | [MediaWaveformView], flat without peaks |
/// | time | `MediaVoiceRowPolicy.clock`; the bytes that came, where the policy says so |
/// | dot | an item nobody heard yet (`MediaCellData.contentOpened`) |
/// | speed button | the speed, where the policy puts it on the row, while the item is a slot's |
/// | transcribe button | on the items the layout's input names |
///
/// The parts are where the file stack laid them out ([MediaFileRow.voice]).
/// Each can be a builder of the host's (`MediaVoiceRowPolicy.slots`). A
/// position tick repaints the waveform, and rebuilds the time when its text
/// changes and nothing else.
///
/// Nothing here takes a tap: a press is shown, and its tap is the media
/// view's body part hit.
class MediaVoiceRowCell extends StatelessWidget {
  /// The row of [data], laid out as [row] by [policy].
  const MediaVoiceRowCell({
    required this.data,
    required this.row,
    required this.policy,
    this.round,
    super.key,
  });

  /// The [MediaCellBuilder] of the default voice row; a plain file row where
  /// the stack's policy has no voice form (`MediaFileStackPolicy.voice`).
  static Widget builder(BuildContext context, MediaCellData data) =>
      switch ((data.fileStack, MediaRowCell.rowOf(context, data))) {
        (
          MediaFileStackPolicy(voice: _?) && final policy,
          MediaFileRow(voice: _?) && final row,
        ) =>
          MediaVoiceRowCell(data: data, row: row, policy: policy),
        _ => MediaRowCell.builder(context, data),
      };

  /// The cell drawn.
  final MediaCellData data;

  /// The row's laid-out geometry.
  final MediaFileRow row;

  /// The file rows' policy, its voice form with it.
  final MediaFileStackPolicy policy;

  /// The round video whose row this is, its picture already in the disc; null
  /// for a voice message.
  final MediaVoiceRowRound? round;

  @override
  Widget build(BuildContext context) {
    final voice = policy.voice ?? MediaVoiceRowPolicy.android;
    final parts = row.voice;
    if (parts == null) return MediaRowCell.builder(context, data);
    final item = data.item;
    final direction = Directionality.of(context);
    final mirrored = row.mirrorsInRtl && direction == TextDirection.rtl;
    final width = data.cell.rect.width;
    Widget at(Rect rect, Widget child, {MediaVoiceSlotBuilder? slot}) =>
        Positioned.fromRect(
          rect: row.placed(rect, width: width, direction: direction),
          child: slot?.call(context, data, child) ?? child,
        );
    final colors = data.fileRowColors;
    final disc = colors?.disc ?? ChromeThemeScope.paletteOf(context).accent;
    final played = colors?.seekPlayed ?? disc;
    final state = MediaPlaybackSelect.stateOf(context, item.id);
    final look = voice.look;
    final slots = voice.slots;
    final transcript = policy.transcript;
    return SizedBox.fromSize(
      size: data.cell.rect.size,
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          if (look.level case final level?
              when round == null && voice.level.source != MediaLevelSource.none)
            at(
              row.control,
              MediaLevelView(
                item: item,
                state: state,
                level: voice.level,
                look: level,
                color: disc,
              ),
              slot: slots.level,
            ),
          at(
            row.control,
            _VoiceControl(
              data: data,
              extent: row.control.shortestSide,
              look: look,
              disc: round?.scrim ?? disc,
              once: parts.once,
              preset: round?.preset ?? MediaRowCell.presetOf(row),
            ),
            slot: slots.control,
          ),
          if (parts.once)
            at(
              Rect.fromCircle(
                center: row.control.center + look.once.shift,
                radius: look.once.radius,
              ),
              _OnceMark(mark: look.once, disc: disc, color: _iconOf(data)),
              slot: slots.onceMark,
            ),
          at(
            parts.waveform,
            MediaWaveformView(
              bars: voice.bars,
              waveform: MediaWaveformHeights.waveformOf(item),
              state: MediaRowHoldScope.barOf(
                context,
                item.id,
                total: item.descriptor.duration,
              ),
              total: item.descriptor.duration,
              played: played,
              rest:
                  colors?.seekTrack ??
                  played.withValues(alpha: played.a * look.tints.rest),
              unlistened: !data.contentOpened && !data.isOutgoing,
              appears:
                  MessageMediaStateScope.maybeOf(context)?.takeSent(item.id) ??
                  false,
              working: row.transcript?.isLoading ?? false,
              mirrored: mirrored,
              motion: look.motion,
            ),
            slot: slots.waveform,
          ),
          Positioned.fill(
            child: _VoiceClock(
              data: data,
              row: row,
              parts: parts,
              policy: policy,
              voice: voice,
              dot: played,
              mirrored: mirrored,
              round: round,
            ),
          ),
          if (parts.speed case final speed?)
            at(
              speed,
              _SpeedButton(
                data: data,
                state: state,
                look: look,
                radius: transcript?.radius ?? 0,
                color: played,
              ),
              slot: slots.speedButton,
            ),
          if ((parts.transcriptButton, transcript) case (
            final button?,
            final transcript?,
          ))
            at(
              button,
              _RowButton(
                color: played,
                radius: transcript.radius,
                tints: look.tints,
                pressable: data.pressable,
                child: MediaTranscriptGlyph(
                  transcript: row.transcript ?? const MediaTranscript(),
                  look: transcript,
                  color: played,
                ),
              ),
              slot: slots.transcriptButton,
            ),
        ],
      ),
    );
  }

  static Color _iconOf(MediaCellData data) =>
      data.fileRowColors?.discIcon ?? const Color(0xFFFFFFFF);
}

/// The glyph on a voice row's control: play, pause, a download, as the row's
/// [look] draws it.
class MediaVoiceStatusGlyph extends StatelessWidget {
  /// The glyph of [status] on a control [diameter] wide, in [color].
  const MediaVoiceStatusGlyph({
    required this.status,
    required this.look,
    required this.diameter,
    required this.color,
    super.key,
  });

  /// What the control shows.
  final MediaStatus status;

  /// The row's look.
  final MediaVoiceRowLook look;

  /// The control's side.
  final double diameter;

  /// The glyph's colour.
  final Color color;

  @override
  Widget build(BuildContext context) {
    final outer = MediaLoadingStyleScope.resolve(context);
    return MediaLoadingStyleScope(
      style: (_) => outer.copyWith(
        status: outer.status.copyWith(
          discColor: const Color(0x00000000),
          iconColor: color,
          arcColor: color,
        ),
      ),
      skin: MediaLoadingStyleScope.skinOf(context),
      child: switch (look.morph) {
        final morph? => MediaPlayMorphView(
          status: status,
          morph: morph,
          diameter: diameter,
          color: color,
        ),
        null => MediaStatusControl(status: status, diameter: diameter),
      },
    );
  }
}

/// What a round video with its transcript open brings to its row.
@immutable
final class MediaVoiceRowRound {
  /// A picture attached with [preset], under [scrim].
  const MediaVoiceRowRound({required this.preset, required this.scrim});

  /// The preset of the picture in the disc, which the control reads its
  /// transfer from.
  final AssetPreset preset;

  /// What the disc is filled with over the picture.
  final Color scrim;
}

/// The time, and the dot after it.
class _VoiceClock extends StatelessWidget {
  const _VoiceClock({
    required this.data,
    required this.row,
    required this.parts,
    required this.policy,
    required this.voice,
    required this.dot,
    required this.mirrored,
    required this.round,
  });

  final MediaCellData data;
  final MediaFileRow row;
  final MediaVoiceParts parts;
  final MediaFileStackPolicy policy;
  final MediaVoiceRowPolicy voice;
  final Color dot;
  final bool mirrored;
  final MediaVoiceRowRound? round;

  @override
  Widget build(BuildContext context) {
    final item = data.item;
    final type = MediaLayoutText.of(context);
    final ambient =
        DefaultTextStyle.of(context).style.color ?? const Color(0xFF000000);
    final style = policy
        .voiceTimeOver(type.style)
        .copyWith(
          color: ambient.withValues(alpha: ambient.a * voice.look.tints.clock),
        );
    final direction = Directionality.of(context);
    Rect place(Rect rect) =>
        row.placed(rect, width: data.cell.rect.width, direction: direction);
    Widget line(BuildContext context, String text) {
      // The box fits the widest time; a longer line (the bytes) runs on.
      final size = type.measureOf(TextSpan(text: text, style: style));
      final box = Rect.fromLTWH(
        parts.clock.left,
        parts.clock.top,
        math.max(parts.clock.width, size.width),
        parts.clock.height,
      );
      final stock = Text(
        text,
        style: style,
        maxLines: 1,
        softWrap: false,
        textAlign: mirrored ? TextAlign.right : TextAlign.left,
        textScaler: type.scaler,
      );
      final mark = DecoratedBox(
        key: const ValueKey('voice-dot'),
        decoration: BoxDecoration(color: dot, shape: BoxShape.circle),
      );
      return Stack(
        clipBehavior: Clip.none,
        children: [
          Positioned.fromRect(
            rect: place(box),
            child: voice.slots.clock?.call(context, data, stock) ?? stock,
          ),
          if (!data.contentOpened)
            Positioned.fromRect(
              rect: place(parts.dotAt(size.width)),
              child: voice.slots.dot?.call(context, data, mark) ?? mark,
            ),
        ],
      );
    }

    final clock = MediaPlaybackSelect(
      state: MediaRowHoldScope.clockOf(
        context,
        item.id,
        total: item.descriptor.duration,
      ),
      // A round's time stays at the length.
      select: (state) => voice.clock.textOf(
        round == null ? state : const MediaPlaybackState.idle(),
        total: item.descriptor.duration,
      ),
      builder: line,
    );
    if (!voice.clock.showsTransfer) return clock;
    return AssetLoadStateBuilder(
      content: item.descriptor.key.mediaKey,
      preset: round?.preset ?? MediaRowCell.presetOf(row),
      scope: ContentAssetProvider.maybeOf(context)?.media,
      downloadContext: data.downloadContext,
      builder: (context, load, _) => switch (load.transfer) {
        AssetTransfer$Receiving(:final received, total: final total?) => line(
          context,
          type.strings.fileProgress(
            type.strings.size(received),
            type.strings.size(total),
          ),
        ),
        _ => clock,
      },
    );
  }
}

/// The disc and what stands on it.
class _VoiceControl extends StatelessWidget {
  const _VoiceControl({
    required this.data,
    required this.extent,
    required this.look,
    required this.disc,
    required this.once,
    required this.preset,
  });

  final MediaCellData data;
  final AssetPreset preset;
  final double extent;
  final MediaVoiceRowLook look;
  final Color disc;
  final bool once;

  @override
  Widget build(BuildContext context) {
    final icon = MediaVoiceRowCell._iconOf(data);
    final outer = MediaLoadingStyleScope.resolve(context);
    return ChromeInk(
      color: icon.withValues(alpha: icon.a * look.tints.press),
      circleRadius: extent / 2,
      onTap: null,
      yieldsTap: data.pressable,
      child: CustomPaint(
        key: const ValueKey('voice-disc'),
        painter: _DiscPainter(disc, mark: once ? look.once : null),
        child: IgnorePointer(
          key: const ValueKey('voice-control'),
          child: MediaLoadingStyleScope(
            style: (_) => outer.copyWith(
              status: outer.status.copyWith(
                discColor: const Color(0x00000000),
                iconColor: icon,
                arcColor: icon,
              ),
            ),
            skin: MediaLoadingStyleScope.skinOf(context),
            child: AssetLoadStateBuilder(
              content: data.item.descriptor.key.mediaKey,
              preset: preset,
              scope: ContentAssetProvider.maybeOf(context)?.media,
              downloadContext: data.downloadContext,
              builder: (context, load, _) => _status(context, load, icon),
            ),
          ),
        ),
      ),
    );
  }

  Widget _status(BuildContext context, AssetLoadState load, Color icon) =>
      MediaPlaybackSelect(
        state: MediaRowHoldScope.controlOf(context, data.item.id),
        select: (state) =>
            (data.rows ?? const MediaRowPolicy.android()).controlOf(
              data.item.kind,
              data.sendState == MediaSendState.failed
                  ? MediaStatus.none
                  : load.status(),
              state,
            ),
        builder: (context, status) {
          final stock = MediaVoiceStatusGlyph(
            status: status,
            look: look,
            diameter: extent,
            color: icon,
          );
          final skin = MediaBoxCell.skinOf(data, keepsFailed: true);
          return skin.status?.call(context, load, stock) ?? stock;
        },
      );
}

class _DiscPainter extends CustomPainter {
  const _DiscPainter(this.color, {this.mark});

  final Color color;
  final MediaOnceMark? mark;

  @override
  void paint(Canvas canvas, Size size) {
    final centre = size.center(Offset.zero);
    var disc = Path()
      ..addOval(Rect.fromCircle(center: centre, radius: size.shortestSide / 2));
    if (mark case final mark?) {
      disc = Path.combine(
        PathOperation.difference,
        disc,
        Path()..addOval(
          Rect.fromCircle(
            center: centre + mark.shift,
            radius: mark.radius + mark.clear,
          ),
        ),
      );
    }
    canvas.drawPath(disc, Paint()..color = color);
  }

  @override
  bool shouldRepaint(_DiscPainter oldDelegate) =>
      oldDelegate.color != color || oldDelegate.mark != mark;
}

class _OnceMark extends StatelessWidget {
  const _OnceMark({
    required this.mark,
    required this.disc,
    required this.color,
  });

  final MediaOnceMark mark;
  final Color disc;
  final Color color;

  @override
  Widget build(BuildContext context) => CustomPaint(
    key: const ValueKey('voice-once'),
    painter: _OncePainter(mark, disc: disc, color: color),
    child: Center(
      child: Text(
        '1',
        textScaler: TextScaler.noScaling,
        style: ChromeTypography.of(context).copyWith(
          fontSize: mark.textSize,
          height: 1,
          fontWeight: FontWeight.w700,
          color: color,
        ),
      ),
    ),
  );
}

class _OncePainter extends CustomPainter {
  const _OncePainter(this.mark, {required this.disc, required this.color});

  final MediaOnceMark mark;
  final Color disc;
  final Color color;

  // A gap is half as long again as a dash.
  static const double _gap = 1.5;

  @override
  void paint(Canvas canvas, Size size) {
    final centre = size.center(Offset.zero);
    canvas.drawCircle(centre, mark.radius, Paint()..color = disc);
    final ring = Rect.fromCircle(center: centre, radius: mark.ring);
    final stroke = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = mark.stroke
      ..strokeCap = StrokeCap.round;
    canvas.drawArc(ring, math.pi / 2, math.pi, false, stroke);
    final dash = math.pi / (mark.dashes + (mark.dashes + 1) * _gap);
    for (var index = 0; index < mark.dashes; index++) {
      canvas.drawArc(
        ring,
        -math.pi / 2 + dash * (_gap + index * (1 + _gap)),
        dash,
        false,
        stroke,
      );
    }
  }

  @override
  bool shouldRepaint(_OncePainter oldDelegate) =>
      oldDelegate.mark != mark ||
      oldDelegate.disc != disc ||
      oldDelegate.color != color;
}

class _SpeedButton extends StatelessWidget {
  const _SpeedButton({
    required this.data,
    required this.state,
    required this.look,
    required this.radius,
    required this.color,
  });

  final MediaCellData data;
  final ValueListenable<MediaPlaybackState> state;
  final MediaVoiceRowLook look;
  final double radius;
  final Color color;

  @override
  Widget build(BuildContext context) => MediaPlaybackSelect(
    state: state,
    select: (state) => switch (state) {
      MediaPlaybackState$Active(:final speed) => speed,
      _ => null,
    },
    builder: (context, speed) => speed == null
        ? const SizedBox.shrink()
        : _RowButton(
            color: color,
            radius: radius,
            tints: look.tints,
            pressable: data.pressable,
            child: Center(
              child: Text(
                '${speed == speed.roundToDouble() ? speed.round() : speed}×',
                textScaler: TextScaler.noScaling,
                style: ChromeTypography.of(context).copyWith(
                  fontSize: look.speed.textSize,
                  fontWeight: FontWeight.w600,
                  color: color,
                ),
              ),
            ),
          ),
  );
}

/// A small button of the row: its box faint in the colour of what is on it.
class _RowButton extends StatelessWidget {
  const _RowButton({
    required this.color,
    required this.radius,
    required this.tints,
    required this.pressable,
    required this.child,
  });

  final Color color;
  final double radius;
  final MediaVoiceRowTints tints;
  final bool pressable;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final corners = BorderRadius.circular(radius);
    return ChromeInk(
      color: color.withValues(alpha: color.a * tints.press),
      borderRadius: corners,
      onTap: null,
      yieldsTap: pressable,
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: color.withValues(alpha: color.a * tints.button),
          borderRadius: corners,
        ),
        child: child,
      ),
    );
  }
}
