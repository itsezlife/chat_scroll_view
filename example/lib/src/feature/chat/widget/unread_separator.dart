import 'package:chat_scroll_view_example/src/common/l10n/l10n_context.dart';
import 'package:chat_scroll_view_example/src/feature/message/model/message_tokens.dart';
import 'package:chat_scroll_view_example/src/feature/message/widget/message_tokens_scope.dart';
import 'package:flutter/material.dart';

/// Unread-messages bar for the demo chat, built by
/// `ChatScrollView.unreadSeparatorBuilder` above the first unread incoming
/// message.
///
/// A fixed 40 px cell: a full-width strip below a small top gap, a centered
/// label on top of it, and a down arrow at the strip's right edge.
/// The label is one line at a fixed logical size that ignores the ambient
/// text scale and text style, so no font scale, width, or ambient theme can
/// grow the row or shift the label. A label wider than the cell ends in an
/// ellipsis.
///
/// Colors come from the message tokens ([UnreadSeparatorTokens]).
class UnreadSeparator extends StatelessWidget {
  /// Builds the bar. The label carries no count.
  const UnreadSeparator({super.key});

  /// Row-chrome extent the viewport stacks between the date separator and
  /// the message body.
  static const double _cellHeight = 40;

  /// Gap between the cell top and the strip.
  static const double _stripTop = 7;

  /// Strip extent: [_stripFillHeight] of fill plus a [_stripShadeHeight]
  /// shade line along its bottom edge.
  static const double _stripHeight = _stripFillHeight + _stripShadeHeight;
  static const double _stripFillHeight = 26;
  static const double _stripShadeHeight = 1;

  /// Horizontal inset of the label box from each cell edge.
  static const double _labelSideMargin = 32;

  /// Bottom padding of the label box; the box centers in the cell, so the
  /// line sits half of this above the cell center.
  static const double _labelBottomPadding = 1;

  static const double _labelFontSize = 14;

  static const double _arrowIconSize = 24;

  /// Top padding of the arrow box; the padded box centers in the strip.
  static const double _arrowTopPadding = 2;

  /// Gap between the arrow box and the strip's right edge. The chevron glyph
  /// ends 6 inside its box, so the glyph itself sits 10 from the edge.
  static const double _arrowRightMargin = 4;

  @override
  Widget build(BuildContext context) {
    final colors = MessageTokensScope.of(context).unread;
    final ambient = DefaultTextStyle.of(context).style;
    return SizedBox(
      height: _cellHeight,
      width: double.infinity,
      child: Stack(
        children: <Widget>[
          Positioned(
            top: _stripTop,
            left: 0,
            right: 0,
            height: _stripHeight,
            child: Stack(
              children: <Widget>[
                Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: <Widget>[
                    SizedBox(
                      height: _stripFillHeight,
                      child: ColoredBox(color: colors.stripFill),
                    ),
                    SizedBox(
                      height: _stripShadeHeight,
                      child: ColoredBox(color: colors.shadeFill),
                    ),
                  ],
                ),
                Align(
                  alignment: Alignment.centerRight,
                  child: Padding(
                    padding: const EdgeInsets.only(
                      top: _arrowTopPadding,
                      right: _arrowRightMargin,
                    ),
                    child: Icon(
                      Icons.keyboard_arrow_down,
                      size: _arrowIconSize,
                      color: colors.arrow,
                    ),
                  ),
                ),
              ],
            ),
          ),
          Positioned.fill(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(
                _labelSideMargin,
                0,
                _labelSideMargin,
                _labelBottomPadding,
              ),
              child: Center(
                child: Text(
                  context.l10n.unreadMessages,
                  maxLines: 1,
                  softWrap: false,
                  overflow: TextOverflow.ellipsis,
                  textScaler: TextScaler.noScaling,
                  style: TextStyle(
                    inherit: false,
                    fontFamily: ambient.fontFamily,
                    fontFamilyFallback: ambient.fontFamilyFallback,
                    fontSize: _labelFontSize,
                    fontWeight: FontWeight.w500,
                    color: colors.text,
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
