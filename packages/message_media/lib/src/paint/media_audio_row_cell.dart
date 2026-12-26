import 'package:chrome_foundation/chrome_foundation.dart';
import 'package:content_assets/content_assets.dart';
import 'package:content_model/content_model.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:message_media/src/layout/media_file_row.dart';
import 'package:message_media/src/layout/media_layout_text.dart';
import 'package:message_media/src/outgoing/media_send_state.dart';
import 'package:message_media/src/paint/media_box_cell.dart';
import 'package:message_media/src/paint/media_cell_builders.dart';
import 'package:message_media/src/paint/media_playback_select.dart';
import 'package:message_media/src/paint/media_row_cell.dart';
import 'package:message_media/src/paint/media_row_hold.dart';
import 'package:message_media/src/paint/media_seek_bar.dart';
import 'package:message_media/src/paint/middle_elided_text.dart';
import 'package:message_media/src/playback/media_playback_state.dart';
import 'package:message_media/src/policy/media_file_stack_policy.dart';
import 'package:message_media/src/policy/row/media_audio_row_policy.dart';
import 'package:message_media/src/policy/row/media_row_policy.dart';
import 'package:mpx_core/mpx_core.dart';

/// The default cell of an audio item: a file row whose control plays the
/// track, with its title and performer for the name and the size.
///
/// | Part | What it shows |
/// | --- | --- |
/// | control | the disc, or the track's cover under a scrim; play, pause, or the download where all of the file is needed (`MediaRowPolicy.controlOf`) |
/// | name | `MediaAudioRowPolicy.nameOf` |
/// | info line | `MediaAudioRowPolicy.infoOf`; the bytes while a line that tells the size downloads; the clock where the policy puts it there |
/// | seek line | [MediaSeekBar] in the info line's place, or beside the clock (`MediaSeekLine`) |
/// | time line | the clock, where the policy gives it a line of its own |
///
/// The parts are where the file stack laid them out ([MediaFileRow]). The
/// playback is the nearest `MediaItemPlaybackScope`'s: a position tick
/// repaints the bar, and rebuilds a clock when its text changes and nothing
/// else.
///
/// The control takes no tap: its press is shown and its tap is the media
/// view's body part hit (`MediaPart.control`), as is the seek line's.
class MediaAudioRowCell extends StatelessWidget {
  /// The row of [data], laid out as [row] by [policy].
  const MediaAudioRowCell({
    required this.data,
    required this.row,
    required this.policy,
    super.key,
  });

  /// The [MediaCellBuilder] of the default audio row; a plain file row where
  /// the stack's policy has no audio form (`MediaFileStackPolicy.audio`).
  static Widget builder(BuildContext context, MediaCellData data) =>
      switch (data.fileStack) {
        final policy? when policy.audio != null => MediaAudioRowCell(
          data: data,
          row: MediaRowCell.rowOf(context, data),
          policy: policy,
        ),
        _ => MediaRowCell.builder(context, data),
      };

  /// The cell drawn.
  final MediaCellData data;

  /// The row's laid-out geometry.
  final MediaFileRow row;

  /// The file rows' policy, its audio form with it.
  final MediaFileStackPolicy policy;

  /// The content a track's cover is drawn from: its own cover, or the file's
  /// thumbnail where the policy takes one; null for neither.
  static ContentKey? coverOf(MediaItem item, MediaAudioRowPolicy audio) {
    if (!audio.cover) return null;
    if (item.audio case AudioDetails$Track(:final cover?)) return cover;
    return item.descriptor.thumbnail != null &&
            audio.music.coversOf(item).contains(MusicCoverSource.thumbnail)
        ? item.descriptor.key
        : null;
  }

  @override
  Widget build(BuildContext context) {
    final audio = policy.audio ?? MediaAudioRowPolicy.android;
    final item = data.item;
    final width = data.cell.rect.width;
    final direction = Directionality.of(context);
    final mirrored = row.mirrorsInRtl && direction == TextDirection.rtl;
    Rect place(Rect rect) =>
        row.placed(rect, width: width, direction: direction);
    final type = MediaLayoutText.of(context);
    final color =
        DefaultTextStyle.of(context).style.color ?? const Color(0xFF000000);
    final faint = color.withValues(alpha: color.a * 0.6);
    final nameStyle = policy.audioText.nameOver(type.style);
    final align = mirrored ? TextAlign.right : TextAlign.left;
    final total = item.descriptor.duration;
    final state = MediaRowHoldScope.barOf(context, item.id, total: total);
    final time = MediaRowHoldScope.clockOf(context, item.id, total: total);
    Widget line(String text, TextStyle style) => Text(
      text,
      style: style.copyWith(color: faint),
      maxLines: 1,
      softWrap: false,
      overflow: TextOverflow.ellipsis,
      textAlign: align,
      textScaler: type.scaler,
    );
    return SizedBox.fromSize(
      size: data.cell.rect.size,
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          Positioned.fromRect(
            rect: place(row.control),
            child: _AudioControl(data: data, row: row, audio: audio),
          ),
          Positioned.fromRect(
            rect: place(row.name),
            child: audio.look.elidesMiddle
                ? MiddleElidedText(
                    row.nameText,
                    style: nameStyle.copyWith(color: color),
                    maxLines: row.nameLines,
                    textAlign: align,
                    tooltipWhenElided: policy.tooltipWhenElided,
                    textScaler: type.scaler,
                  )
                : Text(
                    row.nameText,
                    style: nameStyle.copyWith(color: color),
                    maxLines: row.nameLines,
                    overflow: TextOverflow.ellipsis,
                    textAlign: align,
                    textScaler: type.scaler,
                  ),
          ),
          Positioned.fromRect(
            rect: place(row.info),
            child: _SwappedInfo(
              state: state,
              line: audio.seekLine,
              alignment: mirrored
                  ? Alignment.centerRight
                  : Alignment.centerLeft,
              child: AssetLoadStateBuilder(
                content: item.descriptor.key.mediaKey,
                preset: MediaRowCell.presetOf(row),
                scope: ContentAssetProvider.maybeOf(context)?.media,
                downloadContext: data.downloadContext,
                builder: (context, load, _) => MediaPlaybackSelect(
                  state: time,
                  select: (state) => audio.clockReplacesInfo(state)
                      ? audio.clock?.textOf(state, total: total)
                      : null,
                  builder: (context, clock) => line(
                    clock ?? _infoOf(audio, load, type.strings),
                    policy.audioText.infoOver(type.style),
                  ),
                ),
              ),
            ),
          ),
          if (row.time case final timeLine?)
            Positioned.fromRect(
              rect: place(timeLine),
              child: MediaPlaybackSelect(
                state: time,
                select: (state) =>
                    audio.clock?.textOf(state, total: total) ?? '',
                builder: (context, clock) =>
                    line(clock, policy.audioTimeOver(type.style)),
              ),
            ),
          if ((row.seek, audio.seekLine) case (final seek?, final seekLine?))
            Positioned.fromRect(
              rect: place(seek),
              child: _bar(context, seekLine, state, mirrored: mirrored),
            ),
        ],
      ),
    );
  }

  Widget _bar(
    BuildContext context,
    MediaSeekLine line,
    ValueListenable<MediaPlaybackState> state, {
    required bool mirrored,
  }) {
    final colors = data.fileRowColors;
    final played =
        colors?.seekPlayed ??
        colors?.disc ??
        ChromeThemeScope.paletteOf(context).accent;
    final bar = MediaSeekBar(
      line: line,
      state: state,
      itemId: data.item.id,
      hold: MediaRowHoldScope.maybeOf(context),
      total: data.item.descriptor.duration,
      mirrored: mirrored,
      played: played,
      buffered:
          colors?.seekBuffered ?? played.withValues(alpha: played.a * 0.5),
      track: colors?.seekTrack ?? played.withValues(alpha: played.a * 0.3),
    );
    return MediaPlaybackSelect(
      state: state,
      select: line.shows,
      builder: (context, shown) => AnimatedOpacity(
        key: const ValueKey('audio-seek'),
        opacity: shown ? 1 : 0,
        duration: _swapOf(context, line),
        child: bar,
      ),
    );
  }

  String _infoOf(
    MediaAudioRowPolicy audio,
    AssetLoadState load,
    MediaStrings strings,
  ) => switch (load.transfer) {
    AssetTransfer$Receiving(:final received, total: final total?)
        when audio.infoTellsSize(data.item) =>
      strings.fileProgress(strings.size(received), strings.size(total)),
    _ => row.infoText,
  };

  static Duration _swapOf(BuildContext context, MediaSeekLine line) =>
      MediaQuery.maybeDisableAnimationsOf(context) ?? false
      ? Duration.zero
      : line.swap;
}

/// The info line, leaving while the seek line has its place.
class _SwappedInfo extends StatelessWidget {
  const _SwappedInfo({
    required this.state,
    required this.line,
    required this.alignment,
    required this.child,
  });

  final ValueListenable<MediaPlaybackState> state;
  final MediaSeekLine? line;
  final Alignment alignment;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final line = this.line;
    if (line == null || line.besideClock) return child;
    final swap = MediaAudioRowCell._swapOf(context, line);
    return MediaPlaybackSelect(
      state: state,
      select: line.shows,
      builder: (context, gone) => AnimatedOpacity(
        key: const ValueKey('audio-info'),
        opacity: gone ? 0 : 1,
        duration: swap,
        child: AnimatedScale(
          scale: gone ? line.swapScale : 1,
          alignment: alignment,
          duration: swap,
          child: child,
        ),
      ),
    );
  }
}

/// The play control: the disc or the cover, and the status control over it.
class _AudioControl extends StatelessWidget {
  const _AudioControl({
    required this.data,
    required this.row,
    required this.audio,
  });

  final MediaCellData data;
  final MediaFileRow row;
  final MediaAudioRowPolicy audio;

  @override
  Widget build(BuildContext context) {
    final item = data.item;
    final colors = data.fileRowColors;
    final disc = colors?.disc ?? ChromeThemeScope.paletteOf(context).accent;
    final icon = colors?.discIcon ?? const Color(0xFFFFFFFF);
    final scope = ContentAssetProvider.maybeOf(context)?.media;
    final cover = MediaAudioRowCell.coverOf(item, audio);
    final extent = row.control.shortestSide;
    final control = AssetLoadStateBuilder(
      content: item.descriptor.key.mediaKey,
      preset: MediaRowCell.presetOf(row),
      scope: scope,
      downloadContext: data.downloadContext,
      builder: _status,
    );
    final face = cover == null
        ? _face(context, extent, disc: disc, icon: icon, control: control)
        : AssetLoadStateBuilder(
            content: cover.mediaKey,
            preset: _coverPreset(extent),
            scope: scope,
            downloadContext: data.downloadContext,
            builder: (context, load, _) => _face(
              context,
              extent,
              disc: disc,
              icon: icon,
              control: control,
              cover: cover,
              covered: load.stage != AssetStage.none,
            ),
          );
    return ChromeInk(
      color: icon.withValues(alpha: 0.2),
      circleRadius: extent / 2,
      onTap: null,
      yieldsTap: data.pressable,
      child: face,
    );
  }

  Widget _status(BuildContext context, AssetLoadState load, Widget? _) =>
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
          final stock = MediaStatusControl(
            status: status,
            diameter: row.control.shortestSide,
          );
          final skin = MediaBoxCell.skinOf(data, keepsFailed: true);
          return skin.status?.call(context, load, stock) ?? stock;
        },
      );

  // The control keeps its place in the tree whether a cover is drawn or
  // not: only the colours change when one arrives, so its icon does not
  // start over.
  Widget _face(
    BuildContext context,
    double extent, {
    required Color disc,
    required Color icon,
    required Widget control,
    ContentKey? cover,
    bool covered = false,
  }) {
    const clear = Color(0x00000000);
    const white = Color(0xFFFFFFFF);
    final outer = MediaLoadingStyleScope.resolve(context);
    final over = covered ? white : icon;
    return Stack(
      fit: StackFit.expand,
      children: [
        DecoratedBox(
          key: const ValueKey('audio-disc'),
          decoration: BoxDecoration(color: disc, shape: BoxShape.circle),
        ),
        if (cover != null)
          ClipOval(
            key: const ValueKey('audio-cover'),
            child: IgnorePointer(
              child: ContentAssetView(
                content: cover,
                preset: _coverPreset(extent),
                downloadContext: data.downloadContext,
              ),
            ),
          ),
        if (covered)
          DecoratedBox(
            key: const ValueKey('audio-scrim'),
            decoration: BoxDecoration(
              color: audio.look.coverScrim,
              shape: BoxShape.circle,
            ),
          ),
        IgnorePointer(
          key: const ValueKey('audio-control'),
          child: MediaLoadingStyleScope(
            style: (_) => outer.copyWith(
              status: outer.status.copyWith(
                discColor: clear,
                iconColor: over,
                arcColor: over,
              ),
            ),
            skin: MediaLoadingStyleScope.skinOf(context),
            child: control,
          ),
        ),
      ],
    );
  }

  static AssetPreset _coverPreset(double extent) => AssetPreset(
    size: Size.square(extent),
    spec: AssetSpec(
      pixelWidth: (extent * 3).round(),
      pixelHeight: (extent * 3).round(),
    ),
    profile: const AssetProfile(fit: AssetFit.cover),
  );
}
