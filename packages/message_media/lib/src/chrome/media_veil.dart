import 'package:chrome_foundation/chrome_foundation.dart';
import 'package:content_model/content_model.dart';
import 'package:flutter/widgets.dart';
import 'package:mpx_core/mpx_core.dart' show MediaLoadingStyleScope;

/// Where a row marks a photo or a video that is opened once.
enum MediaVeilMark {
  /// In the corner, where a video has its length.
  corner,

  /// Small, at the lower right of the flame.
  disc,
}

/// How a photo or a video that goes after it is opened looks in its row
/// before that: under a spoiler's cover that no tap takes off, a flame in
/// place of the status control once its content is here, and what becomes of
/// it in the corner.
///
/// | | Android | iOS | Desktop |
/// | --- | --- | --- | --- |
/// | Opened once ([onceMark]) | the corner | the corner | the flame's edge |
/// | Stays some seconds | their count in the corner | the same | the same |
@immutable
final class MediaVeilLook {
  /// A look of the given parts; each defaults to Android's.
  const MediaVeilLook({
    this.onceMark = MediaVeilMark.corner,
    this.flameShare = 0.5,
    this.markSize = 15,
    this.discMarkSize = 14,
    this.discMarkOffset = const Offset(13, 13),
  });

  /// A small mark at the flame's edge, nothing in the corner.
  const MediaVeilLook.desktop() : this(onceMark: MediaVeilMark.disc);

  /// Where one that is opened once is marked.
  final MediaVeilMark onceMark;

  /// The flame's size as a share of the disc.
  final double flameShare;

  /// The size of the mark in the corner.
  final double markSize;

  /// The size of the mark at the flame's edge.
  final double discMarkSize;

  /// How far that mark's centre is from the disc's.
  final Offset discMarkOffset;

  @override
  bool operator ==(Object other) =>
      other is MediaVeilLook &&
      other.onceMark == onceMark &&
      other.flameShare == flameShare &&
      other.markSize == markSize &&
      other.discMarkSize == discMarkSize &&
      other.discMarkOffset == discMarkOffset;

  @override
  int get hashCode =>
      Object.hash(onceMark, flameShare, markSize, discMarkSize, discMarkOffset);
}

/// The flame over a covered photo or video whose content is here: the disc of
/// the status control it stands in for.
class MediaVeilDisc extends StatelessWidget {
  /// The disc of an item that stays for [lifetime].
  const MediaVeilDisc({required this.lifetime, required this.look, super.key});

  /// How long the item stays once opened.
  final MediaLifetime lifetime;

  /// Its look.
  final MediaVeilLook look;

  @override
  Widget build(BuildContext context) {
    final style = MediaLoadingStyleScope.resolve(context).status;
    final disc = style.diameter;
    return SizedBox.square(
      dimension: disc,
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: style.discColor,
          shape: BoxShape.circle,
        ),
        child: Stack(
          alignment: Alignment.center,
          children: [
            ChromeIcon(
              ChromeIconId.flame,
              size: disc * look.flameShare,
              color: _white,
            ),
            if (lifetime == MediaLifetime.once &&
                look.onceMark == MediaVeilMark.disc)
              Transform.translate(
                offset: look.discMarkOffset,
                child: ChromeIcon(
                  ChromeIconId.viewOnce,
                  size: look.discMarkSize,
                  color: _white,
                ),
              ),
          ],
        ),
      ),
    );
  }

  static const Color _white = Color(0xFFFFFFFF);
}

/// What becomes of a covered photo or video, in the corner of its row: a mark
/// for one opened once, the count of seconds for one that stays some.
class MediaVeilCorner extends StatelessWidget {
  /// The corner of an item that stays for [lifetime].
  const MediaVeilCorner({
    required this.lifetime,
    required this.look,
    super.key,
  });

  /// How long the item stays once opened.
  final MediaLifetime lifetime;

  /// Its look.
  final MediaVeilLook look;

  @override
  Widget build(BuildContext context) {
    final style = MediaLoadingStyleScope.resolve(context).badge;
    final color = style.textStyle.color ?? const Color(0xFFFFFFFF);
    final content = switch (lifetime) {
      MediaLifetime$Seconds(:final seconds) => Text(
        ChromeStringsScope.chatListOf(context).veiled.seconds(seconds),
        style: style.textStyle,
        maxLines: 1,
        softWrap: false,
      ),
      MediaLifetime$Once() when look.onceMark == MediaVeilMark.corner =>
        ChromeIcon(ChromeIconId.viewOnce, size: look.markSize, color: color),
      _ => null,
    };
    if (content == null) return const SizedBox.shrink();
    return DecoratedBox(
      decoration: BoxDecoration(
        color: style.background,
        borderRadius: BorderRadius.circular(style.radius),
      ),
      child: Padding(padding: style.padding, child: content),
    );
  }
}
