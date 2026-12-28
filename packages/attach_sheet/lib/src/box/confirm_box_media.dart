import 'package:attach_model/attach_model.dart';
import 'package:attach_sheet/src/box/confirm_box_album.dart';
import 'package:attach_sheet/src/box/confirm_box_controls.dart';
import 'package:attach_sheet/src/box/confirm_box_marks.dart';
import 'package:attach_sheet/src/box/confirm_box_picture.dart';
import 'package:attach_sheet/src/box/confirm_box_slots.dart';
import 'package:attach_sheet/src/policy/confirm_box_group_styles.dart';
import 'package:chrome_foundation/chrome_foundation.dart';
import 'package:flutter/material.dart' hide RichText;

/// A picture that goes as media, [size] large at rest: under its cover when it
/// is a spoiler, with its marks. What tells of the send, not of the picture,
/// and the cover fade as [album] lifts it.
class ConfirmBoxMedia extends StatelessWidget {
  /// The picture of [item], [size] large at rest.
  const ConfirmBoxMedia({
    required this.item,
    required this.size,
    required this.slots,
    super.key,
    this.album,
  });

  /// The item.
  final AttachItem item;

  /// How large it is at rest.
  final Size size;

  /// The host's parts.
  final ConfirmBoxSlots slots;

  /// The group it is a picture of; null for one on its own.
  final ConfirmBoxAlbum? album;

  @override
  Widget build(BuildContext context) {
    final box = ConfirmBoxScope.of(context).box;
    final thumb = ConfirmBoxThumb(item: item, size: size, slots: slots);
    final spoiler = item.spoiler ? box.style.spoiler : null;
    return Stack(
      fit: StackFit.expand,
      children: [
        thumb,
        if (spoiler != null)
          ConfirmBoxLiftFade(
            album: album,
            child: ExcludeSemantics(
              child: ClipRect(
                key: ValueKey('confirm-box-cover-${item.id}'),
                child: switch (slots.spoiler) {
                  final build? => build(context, item, thumb),
                  // As large as at rest while a drag shrinks it: blurred once.
                  null => FittedBox(
                    fit: BoxFit.cover,
                    child: SizedBox.fromSize(
                      size: size,
                      child: MediaSpoilerVeil(
                        clock: ConfirmBoxScope.of(context).clock,
                        seed: item.id.hashCode,
                        look: spoiler,
                        child: thumb,
                      ),
                    ),
                  ),
                },
              ),
            ),
          ),
        ..._marks(context),
      ],
    );
  }

  List<Widget> _marks(BuildContext context) {
    final ConfirmBoxScope(:box, :colors) = ConfirmBoxScope.of(context);
    final marks = ConfirmBoxMarks.of(box, item);
    final strings = ChromeStringsScope.attachOf(context);
    final edited = marks.isEdited
        ? PositionedDirectional(
            start: box.style.mark.inset,
            bottom: box.style.mark.inset,
            child: const ConfirmBoxEditMark(),
          )
        : null;
    final style = box.style.badges;
    if (style == null) return [?edited];

    final face = ChromeTypography.of(context).copyWith(color: colors.onMark);
    final scaler = MediaQuery.textScalerOf(context);
    // Beside the mark of an edit, which stands in the same corner.
    final start = marks.isEdited
        ? box.style.mark.inset +
              2 * box.style.mark.padding +
              box.style.mark.iconSize
        : 0.0;

    Widget plate(
      ConfirmBoxPlateStyle style,
      String text, {
      ChromeIconId? icon,
    }) {
      final word = face.merge(style.text);
      return DecoratedBox(
        decoration: BoxDecoration(
          color: colors.mark,
          borderRadius: BorderRadius.circular(style.radius),
        ),
        child: Padding(
          padding: style.padding,
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (icon != null)
                ChromeIcon(
                  icon,
                  size: word.fontSize ?? kDefaultFontSize,
                  color: colors.onMark,
                ),
              Text(text, maxLines: 1, style: word),
            ],
          ),
        ),
      );
    }

    // One that tells of the send only on a picture with the room for it.
    Widget? info(String? text, {ChromeIconId? icon}) {
      if (text == null) return null;
      final word = face.merge(style.info.text);
      final painter = TextPainter(
        text: TextSpan(text: text, style: word),
        textDirection: TextDirection.ltr,
        textScaler: scaler,
        maxLines: 1,
      )..layout();
      final needed = style.info.padding.inflateSize(
        Size(
          painter.width +
              (icon == null ? 0 : word.fontSize ?? kDefaultFontSize),
          painter.height,
        ),
      );
      painter.dispose();
      final hasRoom =
          size.width >= needed.width * style.room &&
          size.height >= needed.height * style.room;
      return hasRoom ? plate(style.info, text, icon: icon) : null;
    }

    final length = info(switch (marks.length) {
      final length? => ChromeStringsScope.mediaOf(context).duration(length),
      null => null,
    });
    final quality = info(marks.quality);
    final timer = info(marks.timer, icon: ChromeIconId.timer);
    return [
      ?edited,
      if (marks.hasPlay && size.shortestSide >= style.play)
        Center(
          child: Container(
            key: ValueKey('confirm-box-play-${item.id}'),
            width: style.play,
            height: style.play,
            decoration: BoxDecoration(
              color: colors.mark,
              shape: BoxShape.circle,
            ),
            child: Center(
              child: ChromeIcon(
                ChromeIconId.play,
                size: style.playIcon,
                color: colors.onMark,
              ),
            ),
          ),
        ),
      if (marks.isHd)
        PositionedDirectional(
          key: ValueKey('confirm-box-hd-${item.id}'),
          start: start + style.kind.inset,
          bottom: style.kind.inset,
          child: plate(style.kind, strings.libraryHighQuality),
        ),
      if (marks.isGif)
        PositionedDirectional(
          key: ValueKey('confirm-box-gif-${item.id}'),
          end: style.kind.inset,
          bottom: style.kind.inset,
          child: plate(style.kind, strings.libraryGif),
        ),
      if (length != null)
        PositionedDirectional(
          key: ValueKey('confirm-box-length-${item.id}'),
          end: style.info.inset,
          bottom: style.info.inset,
          child: length,
        ),
      if (quality != null)
        PositionedDirectional(
          key: ValueKey('confirm-box-quality-${item.id}'),
          start: start + style.info.inset,
          bottom: style.info.inset,
          child: ConfirmBoxLiftFade(album: album, child: quality),
        ),
      if (timer != null)
        PositionedDirectional(
          key: ValueKey('confirm-box-timer-${item.id}'),
          start: style.info.inset,
          top: style.info.inset,
          child: ConfirmBoxLiftFade(
            album: album,
            child: Semantics(label: strings.setTimer, child: timer),
          ),
        ),
    ];
  }
}

/// [child], gone while the pictures of [album] are lifted.
class ConfirmBoxLiftFade extends StatelessWidget {
  /// [child] fading by [album], or as it is without one.
  const ConfirmBoxLiftFade({
    required this.album,
    required this.child,
    super.key,
  });

  /// The group it is a picture of; null for one on its own.
  final ConfirmBoxAlbum? album;

  /// What is drawn.
  final Widget child;

  @override
  Widget build(BuildContext context) => switch (album) {
    null => child,
    final album => ListenableBuilder(
      listenable: album,
      child: child,
      builder: (context, child) => IgnorePointer(
        ignoring: album.held != null,
        child: Opacity(opacity: 1 - album.lift, child: child),
      ),
    ),
  };
}
