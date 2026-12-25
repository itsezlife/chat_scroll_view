import 'package:chat_scroll_view/chat_scroll_view.dart'
    show ChatMessageTapBarrier;
import 'package:chat_scroll_view_example/src/common/l10n/generated/app_localizations.dart';
import 'package:chat_scroll_view_example/src/feature/message/widget/emoji_message/emoji_chrome.dart';
import 'package:chat_scroll_view_example/src/feature/message/widget/emoji_message/emoji_glyphs.dart';
import 'package:chat_scroll_view_example/src/feature/message/widget/emoji_message/emoji_service_colors.dart';
import 'package:chat_scroll_view_example/src/feature/message/widget/message_meta.dart';
import 'package:flutter/gestures.dart' show PointerDeviceKind;
import 'package:flutter/widgets.dart';

/// The pill: a translucent service-coloured shape holding the views, the time
/// and the delivery state, laid out by [layout] (the platform's).
///
/// A mouse press on it is not a message press ([ChatMessageTapBarrier]): the
/// pill is the status of the message, not the message, so no drag-select, no
/// text selection and no sticker tap starts under it. What a primary click on
/// it does instead is the host's, [onClick] (on desktop it selects the
/// message). A secondary click still opens the message's menu, and
/// touch never reaches the pill's own handling: a tap on it is a message tap.
class EmojiMetaPill extends StatelessWidget {
  /// Draws [time] (and [views]) in a pill shaped by [layout].
  const EmojiMetaPill({
    required this.chrome,
    required this.layout,
    required this.colors,
    required this.time,
    this.views,
    this.onClick,
    super.key,
  });

  /// The time string of the pill: `09:05`, or `edited 09:05` for an edited
  /// message, in [l10n]'s language. The edited mark is not a separate element
  /// on any platform: it is part of the one string, so it counts in the pill's
  /// width.
  static String timeLabel(
    DateTime createdAt, {
    required bool edited,
    required AppLocalizations l10n,
  }) => edited
      ? l10n.messageEditedAt(MessageMeta.formatTime(createdAt))
      : MessageMeta.formatTime(createdAt);

  /// The compact count of views: `999`, `1.2K`, `3.4M`.
  static String viewsLabel(int views) {
    String compact(double value, String suffix) {
      final text = value.toStringAsFixed(1);
      return '${text.endsWith('.0') ? text.substring(0, text.length - 2) : text}$suffix';
    }

    if (views >= 1000000) return compact(views / 1000000, 'M');
    if (views >= 1000) return compact(views / 1000, 'K');
    return '$views';
  }

  /// The text style of the pill under [chrome], in [color]; without one, to
  /// measure in.
  static TextStyle textStyle(EmojiChrome chrome, [Color? color]) => TextStyle(
    color: color,
    fontSize: chrome.metaFontSize,
    height: 1.17,
    fontWeight: FontWeight.w400,
    decoration: TextDecoration.none,
  );

  /// Measures one line of [text] in [style], rounded up to a whole pixel as the
  /// time width is.
  static Size measureLine(
    String text,
    TextStyle style,
    TextDirection direction,
  ) {
    final painter = TextPainter(
      text: TextSpan(text: text, style: style),
      textDirection: direction,
      textScaler: TextScaler.noScaling,
      maxLines: 1,
    )..layout();
    final size = Size(painter.width.ceilToDouble(), painter.height);
    painter.dispose();
    return size;
  }

  /// The measured text of a pill.
  static EmojiMetaMetrics measure({
    required EmojiChrome chrome,
    required String time,
    required int? views,
    required TextDirection direction,
  }) {
    final style = textStyle(chrome);
    final timeSize = measureLine(time, style, direction);
    return EmojiMetaMetrics(
      timeWidth: timeSize.width,
      timeHeight: timeSize.height,
      viewsWidth: views == null
          ? null
          : measureLine(viewsLabel(views), style, direction).width,
    );
  }

  /// The platform's chrome.
  final EmojiChrome chrome;

  /// Where the parts of the pill are.
  final EmojiPillLayout layout;

  /// The service colours.
  final EmojiServiceColors colors;

  /// The time string.
  final String time;

  /// The views count, or null.
  final int? views;

  /// What a primary mouse or trackpad click on the pill does, or null for
  /// nothing. A barred press never reaches the viewport's tap, so the pill
  /// answers it itself.
  final VoidCallback? onClick;

  @override
  Widget build(BuildContext context) {
    final style = textStyle(chrome, colors.text);
    final size = layout.size;
    final status = layout.status;
    final icon = layout.viewsIcon;
    final count = layout.viewsCountOrigin;
    final pill = SizedBox.fromSize(
      size: size,
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: colors.pill,
          borderRadius: BorderRadius.circular(chrome.pillRadius(size.height)),
        ),
        child: Stack(
          clipBehavior: Clip.none,
          children: <Widget>[
            if (icon != null)
              Positioned.fromRect(
                rect: icon,
                child: CustomPaint(
                  painter: EmojiViewsIconPainter(color: colors.text),
                ),
              ),
            if (count != null && views != null)
              Positioned(
                left: count.dx,
                top: count.dy,
                child: Text(
                  viewsLabel(views!),
                  style: style,
                  maxLines: 1,
                  softWrap: false,
                  textScaler: TextScaler.noScaling,
                ),
              ),
            Positioned(
              left: layout.timeOrigin.dx,
              top: layout.timeOrigin.dy,
              child: Text(
                time,
                style: style,
                maxLines: 1,
                softWrap: false,
                textScaler: TextScaler.noScaling,
              ),
            ),
            if (status != null)
              Positioned.fromRect(
                rect: status,
                child: CustomPaint(
                  painter: EmojiTicksPainter(
                    state: layout.state,
                    color: colors.text,
                    vector: chrome.usesVectorTicks,
                    errorColor: colors.tokens.failed,
                    errorMark: colors.tokens.onFailed,
                  ),
                ),
              ),
          ],
        ),
      ),
    );
    return ChatMessageTapBarrier(
      child: onClick == null
          ? pill
          // Inside the barrier, so it wins the arena as the barrier's contract
          // says. Mouse and trackpad only: a touch tap is the viewport's, which
          // toggles the row in message selection and opens the idle chrome
          // otherwise. A secondary button is not this recognizer's either, so
          // the message menu still opens.
          : GestureDetector(
              behavior: HitTestBehavior.opaque,
              supportedDevices: const <PointerDeviceKind>{
                PointerDeviceKind.mouse,
                PointerDeviceKind.trackpad,
              },
              onTap: onClick,
              child: pill,
            ),
    );
  }
}
