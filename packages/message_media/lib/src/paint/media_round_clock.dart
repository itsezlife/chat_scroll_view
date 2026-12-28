import 'package:chrome_foundation/chrome_foundation.dart';
import 'package:content_model/content_model.dart' show MediaItem;
import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:message_media/src/motion/media_round_motion.dart';
import 'package:message_media/src/paint/media_playback_select.dart';
import 'package:message_media/src/paint/media_round_painters.dart';
import 'package:message_media/src/paint/media_row_hold.dart';
import 'package:message_media/src/playback/media_playback_state.dart';
import 'package:message_media/src/policy/row/media_round_row_policy.dart';

/// The time of a round video in its pill, and the mark after it: what a round
/// row shows, for a surface that draws the round itself.
///
/// The time is that of the playback around it.
class MediaRoundClock extends StatelessWidget {
  /// The time of [item] by [policy].
  const MediaRoundClock({
    required this.item,
    required this.contentOpened,
    required this.policy,
    required this.motion,
    super.key,
  });

  /// The round video.
  final MediaItem item;

  /// Whether somebody saw it; until then it has a dot.
  final bool contentOpened;

  /// Its clock, and the look of the pill.
  final MediaRoundRowPolicy policy;

  /// How far the bars have taken the dot's place, and how far they moved.
  final ValueListenable<MediaRoundMotion> motion;

  @override
  Widget build(BuildContext context) {
    final look = policy.look.clock;
    final total = item.descriptor.duration;
    final muted = MediaPlaybackSelect(
      state: MediaRowHoldScope.controlOf(context, item.id),
      select: (state) =>
          policy.mutedMark &&
          !(state is MediaPlaybackState$Active &&
              state.phase == MediaPlaybackPhase.playing),
      builder: (context, muted) => !muted
          ? const SizedBox.shrink()
          : SizedBox(
              width: look.markRoom,
              height: look.height,
              child: Center(
                child: ChromeIcon(
                  ChromeIconId.muted,
                  key: const ValueKey('round-muted'),
                  size: look.mutedSize,
                  color: look.color,
                ),
              ),
            ),
    );
    final marks = look.bars != null || !contentOpened;
    return DecoratedBox(
      key: const ValueKey('round-clock'),
      decoration: BoxDecoration(
        color: look.background,
        borderRadius: BorderRadius.circular(look.radius),
      ),
      child: Padding(
        padding: EdgeInsets.only(left: look.textLeft, right: look.trailing),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Padding(
              padding: EdgeInsets.only(top: look.textTop),
              child: MediaPlaybackSelect(
                state: MediaRowHoldScope.clockOf(
                  context,
                  item.id,
                  total: total,
                ),
                select: (state) => policy.clock.textOf(state, total: total),
                builder: (context, text) => Text(
                  text,
                  maxLines: 1,
                  softWrap: false,
                  textScaler: TextScaler.noScaling,
                  style: ChromeTypography.of(context).copyWith(
                    fontSize: look.textSize,
                    height: 1.17,
                    color: look.color,
                  ),
                ),
              ),
            ),
            if (marks)
              CustomPaint(
                key: contentOpened
                    ? const ValueKey('round-bars')
                    : const ValueKey('round-dot'),
                size: Size(look.markRoom, look.height),
                painter: MediaRoundMarkPainter(
                  motion: motion,
                  look: look,
                  hasDot: !contentOpened,
                ),
              ),
            muted,
          ],
        ),
      ),
    );
  }
}
