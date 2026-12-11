import 'package:chat_ui/src/chat_list/chat_avatar.dart';
import 'package:chat_ui/src/notice/notification_strings_words.dart';
import 'package:chrome_foundation/chrome_foundation.dart';
import 'package:content_model/content_model.dart';
import 'package:flutter/widgets.dart';

/// The in-app notice banner's geometry and drag rules: one preset per look.
///
/// | Value | [ios] |
/// | --- | --- |
/// | [maxWidth] | 440 (the window's width below it) |
/// | [sideInset] | 8 each side |
/// | [height] | 64 |
/// | [cornerRadius] | 24 |
/// | [avatarSize], [avatarStart] | 40, at 12 |
/// | [textStart], [textEnd] | 62, 10 from the end |
/// | [titleSize], [bodySize] | 15 semibold, 15 regular |
/// | [bodyLines], [titleGap] | 2, 1 |
/// | top | see [topOf] |
/// | [holdAfter] | a drag past 4 stops the timer |
/// | [dismissDistance], [dismissVelocity] | let go 5 up, or flung up faster than 200 / s: gone |
/// | [openDistance], [openVelocity] | let go 20 down, or flung down faster than 300 / s: opened |
/// | [pullLimit], [pullFactor] | a pull down rubber-bands towards 50 |
@immutable
final class InAppNoticeBannerMetrics {
  /// Metrics with these values; see the class table for the preset's.
  const InAppNoticeBannerMetrics({
    this.maxWidth = 440,
    this.sideInset = 8,
    this.height = 64,
    this.cornerRadius = 24,
    this.avatarSize = 40,
    this.avatarStart = 12,
    this.avatarTextSize = 20,
    this.textStart = 62,
    this.textEnd = 10,
    this.titleSize = 15,
    this.bodySize = 15,
    this.bodyLines = 2,
    this.titleGap = 1,
    this.holdAfter = 4,
    this.dismissDistance = 5,
    this.dismissVelocity = 200,
    this.openDistance = 20,
    this.openVelocity = 300,
    this.pullLimit = 50,
    this.pullFactor = 0.55,
  });

  /// The reference's iPhone banner.
  static const InAppNoticeBannerMetrics ios = InAppNoticeBannerMetrics();

  /// The widest the card's box gets; a narrower window gives its width.
  final double maxWidth;

  /// The gap between the box's sides and the card.
  final double sideInset;

  /// The card's height: the words never resize it.
  final double height;

  /// The card's corners.
  final double cornerRadius;

  /// The chat's picture, across.
  final double avatarSize;

  /// The picture's distance from the card's start.
  final double avatarStart;

  /// The picture's initials, when it has no image.
  final double avatarTextSize;

  /// The words' distance from the card's start.
  final double textStart;

  /// The words' distance from the card's end.
  final double textEnd;

  /// The title's size (semibold, one line).
  final double titleSize;

  /// The body's size (regular).
  final double bodySize;

  /// The body's most lines.
  final int bodyLines;

  /// The gap between the title and the body.
  final double titleGap;

  /// How far a drag goes before it stops the banner's timer.
  final double holdAfter;

  /// How far up a drag let go dismisses the banner.
  final double dismissDistance;

  /// How fast up a fling dismisses it, in logical px a second.
  final double dismissVelocity;

  /// How far down a pull let go opens the chat.
  final double openDistance;

  /// How fast down a fling opens it, in logical px a second.
  final double openVelocity;

  /// The farthest a pull down moves the card.
  final double pullLimit;

  /// How stiff the pull is.
  final double pullFactor;

  /// The card's top under a status bar [statusBar] high.
  ///
  /// A phone's tall status bar (a notch, 44 and up) puts the card just under
  /// its top edge's curve: 42, or 37 for a 39 to 43 bar; a bar past 50 (a
  /// camera island) the card sits 6 under; a short bar (a phone without a
  /// notch, a desktop window, Android's) the card sits 8 below.
  double topOf(double statusBar) => switch (statusBar) {
    > 50 => statusBar + 6,
    >= 44 => 42,
    >= 39 => 37,
    _ => statusBar + 8,
  };

  /// Where a drag of [delta] (down positive) puts the card: up follows the
  /// finger, down rubber-bands towards [pullLimit].
  double offsetOf(double delta) => delta <= 0
      ? delta
      : pullLimit * (1 - 1 / (delta * pullFactor / pullLimit + 1));
}

/// The in-app notice banner's look: a glass card with the chat's picture,
/// a title and the message's words, the way the reference phone draws it.
///
/// Draws only; the host (`InAppNoticeHost`) places, moves and times it.
/// The title and body are [NoticeText.of] the notice in [form], worded by
/// the chrome strings. A host draws the picture its own way with
/// [avatarBuilder].
class InAppNoticeBanner extends StatelessWidget {
  /// The banner of [notice].
  const InAppNoticeBanner({
    required this.notice,
    this.metrics = InAppNoticeBannerMetrics.ios,
    this.form = NoticeTitleForm.apple,
    this.avatarBuilder,
    super.key,
  });

  /// What it shows.
  final MessageNotice notice;

  /// Its geometry.
  final InAppNoticeBannerMetrics metrics;

  /// How the title and body are put together.
  final NoticeTitleForm form;

  /// Draws the chat's picture [metrics.avatarSize] across; a [ChatAvatar]
  /// of the chat when null.
  final Widget Function(BuildContext context, MessageNotice notice)?
  avatarBuilder;

  @override
  Widget build(BuildContext context) {
    final text = NoticeText.of(
      notice,
      strings: NotificationStringsWords.of(ChromeStringsScope.of(context)),
      form: form,
    );
    final color = ChromeThemeScope.paletteOf(context).onSurface;
    final base = ChromeTypography.of(context).copyWith(color: color);
    final title = base.copyWith(
      fontSize: metrics.titleSize,
      fontWeight: FontWeight.w600,
    );
    final body = base.copyWith(fontSize: metrics.bodySize);
    return GlassSurface(
      material: GlassMaterial.panel,
      cornerRadius: metrics.cornerRadius,
      child: SizedBox(
        height: metrics.height,
        child: Row(
          children: [
            SizedBox(width: metrics.avatarStart),
            SizedBox.square(
              dimension: metrics.avatarSize,
              child:
                  avatarBuilder?.call(context, notice) ??
                  ChatAvatar(
                    chat: notice.chat,
                    title: switch (notice.chatKind) {
                      ChatKind.direct => notice.sender.name,
                      ChatKind.group || ChatKind.channel => notice.chatTitle,
                    },
                    size: metrics.avatarSize,
                    textSize: metrics.avatarTextSize,
                    avatarVersion: notice.chatKind == ChatKind.direct
                        ? notice.sender.avatarVersion
                        : null,
                  ),
            ),
            SizedBox(
              width:
                  metrics.textStart - metrics.avatarStart - metrics.avatarSize,
            ),
            Expanded(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    text.title,
                    style: title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                  SizedBox(height: metrics.titleGap),
                  Text(
                    // Paragraph breaks would waste one of two lines.
                    text.body.replaceAll('\n\n', ' '),
                    style: body,
                    maxLines: metrics.bodyLines,
                    overflow: TextOverflow.ellipsis,
                  ),
                ],
              ),
            ),
            SizedBox(width: metrics.textEnd),
          ],
        ),
      ),
    );
  }
}
