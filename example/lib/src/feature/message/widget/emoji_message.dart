import 'package:chat_scroll_view/chat_scroll_view.dart';
import 'package:chat_scroll_view_example/src/common/l10n/l10n_context.dart';
import 'package:chat_scroll_view_example/src/feature/message/model/message_body_context.dart';
import 'package:chat_scroll_view_example/src/feature/message/model/message_tokens.dart';
import 'package:chat_scroll_view_example/src/feature/message/widget/emoji_message/emoji_chrome.dart';
import 'package:chat_scroll_view_example/src/feature/message/widget/emoji_message/emoji_header_panel.dart';
import 'package:chat_scroll_view_example/src/feature/message/widget/emoji_message/emoji_meta_pill.dart';
import 'package:chat_scroll_view_example/src/feature/message/widget/emoji_message/emoji_service_colors.dart';
import 'package:chat_scroll_view_example/src/feature/message/widget/emoji_message/emoji_surface_parts.dart';
import 'package:chat_scroll_view_example/src/feature/message/widget/emoji_message/gif_badge.dart';
import 'package:chat_scroll_view_example/src/feature/message/widget/message_reactions.dart';
import 'package:chat_scroll_view_example/src/feature/message/widget/message_tokens_scope.dart';
import 'package:chat_ui/chat_ui.dart' show ReactionChips, ReactionChipsGeometry;
import 'package:content_model/content_model.dart' show EmojiOnly, Reaction;
import 'package:flutter/material.dart';

/// How strongly a desktop tints a selected emoji-only message at full
/// selection, with the selected fill of a bubble
/// ([MessageBubbleTokens.selectedFill]): the message has none of its own.
const double _kSelectedOverlayAlpha = 0.45;

/// An emoji-only message: the viewport's [ChatEmojiBody] without a bubble,
/// with the chrome the platform's family puts around it.
///
/// The three families differ almost completely (`ChatEmojiPolicy`,
/// [EmojiChrome]): where the pill sits and what shape it is, whether the time
/// is always shown, where a reply goes (above the text and beside the sticker,
/// beside both, or beside when it fits), the ticks' glyphs, the reactions row,
/// what a right-to-left chat mirrors and how selection shows.
///
/// The widget asks the body for its geometry, reserves the strip the platform
/// wants under it, then places the pill, header and reactions by pure geometry
/// ([EmojiChrome.layout]) in one box.
///
/// A message that is a sticker or a GIF of its own takes the sticker layout at
/// the size of the host's media size policy (`MessageBodyContext.mediaOf`,
/// `MessageBodyContext.mediaSizes`).
///
/// The host decides what the viewport does not: how the sticker plays
/// (`MessageBodyContext.playbackFor`) and what the open chat already played
/// (`MessageBodyContext.plays`, the body's ledger), and whether the row is shown to
/// the user (the ticker mode of the subtree: a covered route turns it off).
class EmojiMessage extends StatefulWidget {
  /// Shows [emojiOnly] as the body of message [messageId].
  const EmojiMessage({
    required this.messageId,
    required this.emojiOnly,
    required this.selection,
    required this.host,
    required this.createdAt,
    required this.isOutgoing,
    this.edited = false,
    this.header,
    this.reactions,
    this.views,
    this.sendState,
    this.isLastOwn = false,
    this.hovered = false,
    this.policy,
    this.wallpaper,
    super.key,
  });

  /// The message this is the body of.
  final int messageId;

  /// The emoji of the message (`ChatMessage$User.emojiOnly`).
  final EmojiOnly emojiOnly;

  /// The selection facade the body registers with.
  final ChatSelectionController selection;

  /// The chat screen's seams to the asset cache and its sticker decisions.
  final MessageBodyContext host;

  /// Send time, for the pill.
  final DateTime createdAt;

  /// Whether the message is the user's: it aligns to the end edge and its pill
  /// carries the delivery state.
  final bool isOutgoing;

  /// Whether the time says the message was edited (`edited 09:05`, one string).
  final bool edited;

  /// A reply or forward header, or null.
  final EmojiHeaderData? header;

  /// The reactions under the message; null for one that cannot have any.
  final MessageRowReactions? reactions;

  /// The views of a channel post, or null.
  final int? views;

  /// The delivery state of an outgoing message; read when null. Ignored for an
  /// incoming message.
  final EmojiSendState? sendState;

  /// Whether this is the user's last message: desktop shows its time then.
  final bool isLastOwn;

  /// Whether a mouse is on the message's row (`EmojiRowHover`): desktop shows
  /// the time then. The row, not this widget, knows it: the pointer is as much
  /// on the message on the empty side of its row as over the emoji box.
  final bool hovered;

  /// The platform family's emoji policy; the running platform's when null.
  final ChatEmojiPolicy? policy;

  /// The average colour of the chat's wallpaper, which the service colour of
  /// the pill and the headers derives from; null takes
  /// [EmojiServiceTokens.wallpaper]. This chat has no wallpaper.
  final Color? wallpaper;

  @override
  State<EmojiMessage> createState() => _EmojiMessageState();
}

class _EmojiMessageState extends State<EmojiMessage> {
  /// The reactions in the order drawn, as the chips row orders them: the
  /// chrome is placed before the row is built.
  List<Reaction> _drawn = const [];

  /// Where the row of chips last was, for its last chip to leave from.
  Rect? _reactionsAt;

  /// Whether the last build came with other reactions: only then does the
  /// message go to its new size along the change.
  bool _reactionsChanged = false;

  @override
  void didUpdateWidget(EmojiMessage oldWidget) {
    super.didUpdateWidget(oldWidget);
    _reactionsChanged =
        oldWidget.reactions?.reactions != widget.reactions?.reactions;
  }

  /// A primary mouse click on the pill, which the pill's tap barrier keeps from
  /// the viewport: on desktop, a click on the date: select the
  /// message when nothing is selected, toggle it in message selection. The
  /// facade's toggle does both, and drops a live text selection as a click on
  /// the row would.
  void _selectFromStatus() => widget.selection.toggle(widget.messageId);

  @override
  Widget build(BuildContext context) {
    final policy = widget.policy ?? ChatEmojiPolicy.forPlatform();
    final chrome = EmojiChrome.of(policy);
    final tokens = MessageTokensScope.of(context);
    final colors = EmojiServiceColors.of(
      policy,
      tokens: tokens.emoji,
      wallpaper: widget.wallpaper,
    );
    final sticker = widget.host.stickerOf(widget.emojiOnly);
    final media = widget.host.mediaOf(widget.emojiOnly);
    final mediaSizes = widget.host.mediaSizes;
    final direction = Directionality.of(context);
    final viewport = MediaQuery.sizeOf(context);
    // `overlayProgress`, not `selectProgress`: the viewport freezes the latter
    // when selection mode closes (the check rides the mode collapse), so a
    // tint read from it alone would stay on the last message unselected and on
    // every message a clear or Esc leaves behind.
    final selected =
        ChatSelectionStateScope.maybeOf(context)?.overlayProgress ?? 0;

    return LayoutBuilder(
      builder: (context, constraints) {
        final rowWidth = constraints.hasBoundedWidth
            ? constraints.maxWidth
            : viewport.width;
        final outgoing = widget.isOutgoing;
        final state = outgoing
            ? (widget.sendState ?? EmojiSendState.read)
            : EmojiSendState.none;

        ChatEmojiGeometry geometry(double reserve, {required bool hasHeader}) =>
            ChatEmojiBody.geometryFor(
              emojiOnly: widget.emojiOnly,
              policy: policy,
              sticker: sticker,
              media: media,
              mediaSizes: mediaSizes,
              viewport: viewport,
              maxWidth: rowWidth,
              direction: direction,
              hasHeader: hasHeader,
              bottomReserve: reserve,
            );

        final kind = ChatEmojiBody.layoutKindFor(
          widget.emojiOnly,
          sticker: sticker,
        );
        final isSticker = kind == ChatEmojiLayoutKind.sticker;
        // A header narrows the wrap of the text layout by the policy's rule.
        final hasHeader = widget.header != null && !isSticker;
        final bare = geometry(0, hasHeader: hasHeader);

        final time = EmojiMetaPill.timeLabel(
          widget.createdAt,
          edited: widget.edited,
          l10n: context.l10n,
        );
        final metrics = EmojiMetaPill.measure(
          chrome: chrome,
          time: time,
          views: widget.views,
          direction: direction,
        );
        final pill = chrome.pill(
          metrics: metrics,
          outgoing: outgoing,
          kind: kind,
          state: state,
        );
        final reserve = chrome.bottomReserve(
          kind: kind,
          outgoing: outgoing,
          contentHeight: bare.content.height,
          pill: pill.size,
        );
        final body = geometry(reserve, hasHeader: hasHeader);

        final headerData = widget.header;
        final besideLimit = chrome.headerLineLimit(
          rowWidth: rowWidth,
          bodyWidth: body.size.width,
          isSticker: isSticker,
          outgoing: outgoing,
        );
        final headerAbove =
            headerData != null &&
            chrome.headerGoesAbove(beside: besideLimit, isSticker: isSticker);
        final headerMeasure = headerData == null
            ? null
            : EmojiHeaderMeasure.of(
                headerData,
                chrome,
                forwardedLabel: context.l10n.messageForwardedFrom,
                // A line may take what the row leaves, less the panel's own
                // padding; above the text it takes the row.
                maxLine: headerAbove
                    ? rowWidth - 24
                    : besideLimit.clamp(40, double.infinity),
                direction: direction,
              );
        final chips = switch (widget.reactions?.reactions) {
          final reactions? when !reactions.isEmpty => ReactionChipsGeometry.of(
            context,
            reactions,
            kind: widget.host.reactions.kind,
            message: ReactionMessageKind.emojiOnly,
            maxWidth: rowWidth,
            lastDrawn: _drawn,
          ),
          _ => null,
        };
        _drawn = chips?.drawn ?? const [];

        var layout = chrome.layout(
          EmojiChromeInput(
            body: body,
            outgoing: outgoing,
            rowWidth: rowWidth,
            pill: pill,
            headerShape: headerMeasure?.data.shape,
            header: headerMeasure?.size,
            reactions: chips?.size,
            headerAbove: headerAbove,
          ),
        );
        if (chrome.mirrorsInRtl && direction == TextDirection.rtl) {
          layout = layout.mirrored(rowWidth);
        }
        final bounds = layout.bounds;
        Rect inBox(Rect rect) => rect.shift(-bounds.topLeft);

        final showsMeta = chrome.showsMeta(
          outgoing: outgoing,
          kind: kind,
          emojiOnly: widget.emojiOnly,
          hovered: widget.hovered,
          isLastOwn: widget.isLastOwn,
          state: state,
        );

        Widget emojiBody = ConstrainedBox(
          constraints: BoxConstraints(maxWidth: rowWidth),
          child: ChatEmojiBody(
            controller: widget.selection,
            messageId: widget.messageId,
            emojiOnly: widget.emojiOnly,
            embedFactory: widget.host.embedFactory,
            sticker: sticker,
            media: media,
            mediaSizes: mediaSizes,
            mediaOverlay: widget.host.mediaOverlay,
            playback: isSticker
                ? widget.host.playbackFor(widget.emojiOnly.items.single.key)
                : null,
            playLedger: widget.host.plays,
            isActive: TickerMode.valuesOf(context).enabled,
            hasHeader: hasHeader,
            policy: policy,
            bottomReserve: reserve,
          ),
        );
        var pillColors = colors;
        if (chrome.selection == EmojiSelectionStyle.glyphRecolour &&
            selected > 0) {
          final tint = tokens.incoming.selectedFill.withValues(
            alpha: _kSelectedOverlayAlpha * selected,
          );
          emojiBody = ColorFiltered(
            colorFilter: ColorFilter.mode(tint, BlendMode.srcATop),
            child: emojiBody,
          );
          // The pill is the message's status and selects with it: its
          // selected service colour is painted there too.
          pillColors = colors.tinted(tint);
        }

        // On desktop, a click on the date selects the message.
        // A mobile selection policy has no such click: a tap on the row is the
        // idle chrome, and the viewport already toggles it in message
        // selection.
        final selectsOnStatusClick =
            !widget.selection.selectionPolicy.routesPrimaryTapToIdleMessage;

        final bodyRect = inBox(layout.body);
        final pillRect = layout.pill == null ? null : inBox(layout.pill!);
        final headerRect = layout.header == null ? null : inBox(layout.header!);
        final reactionsRect = layout.reactions == null
            ? null
            : inBox(layout.reactions!);

        // The row's edge the message keeps in place: its end for the user's
        // own (its box is at the row's end), its start otherwise.
        final fromRight =
            outgoing != (chrome.mirrorsInRtl && direction == TextDirection.rtl);
        final hadReactions = _reactionsAt != null;
        // Mounted with no chips too: the first one appears in it.
        final placedAt =
            reactionsRect ??
            _reactionsAt ??
            Offset(0, bounds.height) & Size(bounds.width, 0);
        if (reactionsRect != null) _reactionsAt = reactionsRect;
        final changeTime = _reactionsChanged
            ? ReactionChips.changeTimeIn(context)
            : Duration.zero;

        final message = ChatMessageSurfaceBounds(
          controller: widget.selection,
          messageId: widget.messageId,
          // The menu's scrim lights what the message paints, part by part,
          // not a bubble around the lot.
          shape: EmojiSurfaceParts.of(
            chrome: chrome,
            art: body.content.shift(bodyRect.topLeft),
            pill: showsMeta ? pillRect : null,
            header: headerRect,
            reactions: [
              if ((reactionsRect, chips) case (final rect?, final chips?))
                for (final chip in chips.chips) chip.shift(rect.topLeft),
            ],
          ),
          child: SizedBox.fromSize(
            size: bounds.size,
            child: Stack(
              clipBehavior: Clip.none,
              children: <Widget>[
                if (headerRect != null && headerMeasure != null)
                  Positioned.fromRect(
                    rect: headerRect,
                    child: EmojiHeaderPanel(
                      chrome: chrome,
                      colors: colors,
                      measure: headerMeasure,
                    ),
                  ),
                Positioned(
                  left: bodyRect.left,
                  top: bodyRect.top,
                  child: emojiBody,
                ),
                // A desktop labels a GIF under the pointer, and the user's own
                // last one.
                if (policy case ChatEmojiPolicy$Desktop()
                    when media?.kind == ChatMediaKind.gif &&
                        (widget.hovered || widget.isLastOwn))
                  Positioned.fromRect(
                    rect: body.content.shift(bodyRect.topLeft),
                    child: const Align(
                      alignment: AlignmentDirectional.topStart,
                      child: Padding(
                        padding: EdgeInsets.all(GifBadge.inset),
                        child: GifBadge(),
                      ),
                    ),
                  ),
                if (pillRect != null && showsMeta)
                  Positioned.fromRect(
                    rect: pillRect,
                    child: EmojiMetaPill(
                      chrome: chrome,
                      layout: pill,
                      colors: pillColors,
                      time: time,
                      views: widget.views,
                      onClick: selectsOnStatusClick ? _selectFromStatus : null,
                    ),
                  ),
                if (widget.reactions case final reactions?)
                  _ReactionsPlace(
                    rect: placedAt,
                    boxWidth: fromRight ? bounds.width : 0,
                    duration: hadReactions ? changeTime : Duration.zero,
                    child: MessageReactionChips(
                      of: reactions,
                      kind: ReactionMessageKind.emojiOnly,
                    ),
                  ),
              ],
            ),
          ),
        );
        // The list's room follows the row of chips; the message itself has
        // its new size at once, held at the edge that stays.
        return TweenAnimationBuilder<Size?>(
          tween: SizeTween(end: bounds.size),
          duration: changeTime,
          curve: ChatMessageChangeParams.curve,
          builder: (context, size, child) =>
              SizedBox.fromSize(size: size, child: child),
          child: OverflowBox(
            alignment: fromRight ? Alignment.topRight : Alignment.topLeft,
            minWidth: bounds.width,
            maxWidth: bounds.width,
            minHeight: bounds.height,
            maxHeight: bounds.height,
            child: widget.host.reactions.quickReaction(
              id: widget.messageId,
              own: widget.isOutgoing,
              bubble: message,
            ),
          ),
        );
      },
    );
  }
}

/// The row of chips at [rect] of the message's box, moving there from where
/// it was over [duration]. The row has its new size at once: its chips move
/// in it by themselves.
class _ReactionsPlace extends StatelessWidget {
  const _ReactionsPlace({
    required this.rect,
    required this.boxWidth,
    required this.duration,
    required this.child,
  });

  final Rect rect;

  /// The box's width for a message at its row's right, whose left edge moves
  /// with it: places count from the right then. 0 otherwise.
  final double boxWidth;

  final Duration duration;
  final Widget child;

  @override
  Widget build(BuildContext context) => TweenAnimationBuilder<Offset>(
    tween: Tween(end: rect.topLeft - Offset(boxWidth, 0)),
    duration: duration,
    curve: ChatMessageChangeParams.curve,
    child: child,
    builder: (context, at, child) => Positioned(
      left: at.dx + boxWidth,
      top: at.dy,
      width: rect.width,
      height: rect.height,
      child: child!,
    ),
  );
}
