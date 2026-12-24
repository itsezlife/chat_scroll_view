import 'dart:math' as math;

import 'package:chat_scroll_view/chat_scroll_view.dart';
import 'package:chat_scroll_view_example/src/common/constant/demo_config.dart';
import 'package:chat_scroll_view_example/src/features/chat/data/chat_received_link_preview.dart';
import 'package:chat_scroll_view_example/src/features/chat/outbox/demo_delivery.dart';
import 'package:chat_scroll_view_example/src/features/chat/outbox/demo_status_motion.dart';
import 'package:chat_scroll_view_example/src/features/chat/utils/chat_media_host.dart';
import 'package:chat_scroll_view_example/src/features/chat/widgets/demo_error_badge.dart';
import 'package:chat_scroll_view_example/src/features/chat/widgets/demo_message_meta.dart';
import 'package:chat_ui/chat_ui.dart' show ReactionChips, ReactionChipsGeometry;
import 'package:chrome_foundation/chrome_foundation.dart' show ChromeWidthClass;
import 'package:content_model/content_model.dart';
import 'package:content_model/markdown.dart' show RichTextMarkdown;
import 'package:flutter/material.dart';
import 'package:message_media/message_media.dart';

/// The bubble of a message with media or a link preview: its items laid out
/// by the chat's message media policy, its caption (the message's text
/// body), its header and its time, composed by `MessageMediaBubbleLayout`.
///
/// The link preview comes from the message's payload through
/// [ChatReceivedLinkPreview.read]: a page the sender attached is drawn as it
/// came, a field without a page is looked up through the chat's resolver
/// ([ChatMediaHost.lookUp]) and drawn once it loads.
///
/// The host measures the caption (its plain text in the bubble's style), so
/// a policy that widens media to its caption gets the width
/// (`MediaLayoutInput.captionWidth`).
///
/// The user's own message shows its [delivery] in the time pill, moving
/// between statuses as the platform does (`DemoDeliveryMeta`), and the
/// media its send state: an upload's ring and cross while sending, no
/// status control once failed. A failed message's error badge sits where
/// its platform puts it ([errorBadge]: beside the time, or beside the
/// bubble); wherever it is, it answers through the media's own hit order
/// (`chromeHitAt`), since the media is the message's one non-text body.
class DemoMediaBubble extends StatefulWidget {
  /// The bubble of the message [messageId].
  const DemoMediaBubble({
    required this.messageId,
    required this.items,
    required this.payload,
    required this.body,
    required this.host,
    required this.createdAt,
    required this.isOutgoing,
    required this.color,
    required this.metaColor,
    required this.textStyle,
    required this.borderRadius,
    required this.textPadding,
    this.edited = false,
    this.caption,
    this.header,
    this.selection,
    this.delivery,
    this.onRetry,
    this.errorBadge = const DemoErrorBadgeStyle.android(),
    this.reactionsBuilder,
    this.hasReactions = false,
    this.quickReaction,
    super.key,
  });

  /// How a failed message looks: its badge in the time (over the media or
  /// beside the time under it) or beside the bubble.
  final DemoErrorBadgeStyle errorBadge;

  /// What the time pill of the user's own message shows; null for
  /// another's.
  final DemoDelivery? delivery;

  /// Sends a failed message again: its error badge's retry action.
  final VoidCallback? onRetry;

  /// The message's id.
  final int messageId;

  /// The message's media items.
  final List<MediaItem> items;

  /// The message's wire fields beside its body (its link preview,
  /// `invertMedia`).
  final Map<String, Object?> payload;

  /// The message's markdown body: the caption's text, and the links a link
  /// preview is looked up from.
  final String body;

  /// The chat's media seams.
  final ChatMediaHost host;

  /// When the message was sent.
  final DateTime createdAt;

  /// Whether the message was edited.
  final bool edited;

  /// Whether the message is the user's.
  final bool isOutgoing;

  /// The bubble's fill.
  final Color color;

  /// The time's colour beside text.
  final Color metaColor;

  /// The caption's text style, which the caption is measured in.
  final TextStyle textStyle;

  /// The bubble's corners.
  final BorderRadius borderRadius;

  /// The space around the caption and the header.
  final EdgeInsets textPadding;

  /// The caption: the message's registered text body; null without text.
  final Widget? caption;

  /// The sender's name above the media; null without one.
  final Widget? header;

  /// The chat's selection facade: the media registers as the message's
  /// non-text body with it.
  final ChatSelectionController? selection;

  /// Whether the message has reactions now.
  final bool hasReactions;

  /// Puts the quick reaction control at the bubble; none without it.
  final Widget Function(Widget bubble)? quickReaction;

  /// Builds the row of the message's reaction chips, for what the message is
  /// and with the time that goes after them; null for a message that cannot
  /// have any.
  ///
  /// They are under everything else in the bubble, or, for media without a
  /// caption where the platform says so, under the bubble.
  final Widget Function(
    ReactionMessageKind kind, {
    Widget? time,
    EdgeInsetsDirectional padding,
    bool resizes,
  })?
  reactionsBuilder;

  /// The narrowest the line of the chips and the time is laid out.
  static const double _minReactionsWidth = 160;

  @override
  State<DemoMediaBubble> createState() => _DemoMediaBubbleState();
}

class _DemoMediaBubbleState extends State<DemoMediaBubble> {
  /// Where the error badge answers, for the media to ask first.
  final DemoErrorBadgeHitArea _badgeHits = DemoErrorBadgeHitArea();

  ChatReceivedLinkPreview _received = ChatReceivedLinkPreview.none;
  LinkPreviewRequest? _lookup;
  MediaLayoutInput? _input;
  MediaLayout? _layout;

  @override
  void initState() {
    super.initState();
    _read();
  }

  @override
  void didUpdateWidget(DemoMediaBubble oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.payload != widget.payload ||
        oldWidget.body != widget.body ||
        oldWidget.messageId != widget.messageId ||
        !identical(oldWidget.host, widget.host)) {
      _lookup?.removeListener(_onLookup);
      _lookup = null;
      _read();
    }
  }

  @override
  void dispose() {
    // The host owns the lookup: a bubble scrolled away leaves it running.
    _lookup?.removeListener(_onLookup);
    super.dispose();
  }

  void _read() {
    _received = ChatReceivedLinkPreview.read(
      widget.payload,
      body: RichTextMarkdown.decode(widget.body),
      resolveWithoutField: DemoConfig.resolveHistoryLinkPreviews,
      scrollId: '${widget.messageId}',
    );
    if (_received case ChatReceivedLinkPreview$Resolve(:final candidates)) {
      _lookup = widget.host.lookUp(widget.messageId, candidates)
        ..addListener(_onLookup);
    }
  }

  void _onLookup() {
    if (mounted) setState(() {});
  }

  // The page the card shows and the sender's options, or null for no card.
  MediaLinkPreviewInput? _cardOf(TextDirection direction) {
    final (page, options) = switch (_received) {
      ChatReceivedLinkPreview$Show(
        preview: MessageLinkPreview(:final page?, :final options),
      ) =>
        (page, options),
      ChatReceivedLinkPreview$Resolve(:final options) =>
        switch (_lookup?.value) {
          LinkPreviewState$Loaded(:final page) => (page, options),
          _ => (null, null),
        },
      _ => (null, null),
    };
    return switch (page) {
      final page? => MediaLinkPreviewInput(
        page: page,
        messageId: '${widget.messageId}',
        options: options,
        textDirection: direction,
      ),
      null => null,
    };
  }

  // The caption's laid-out width in the bubble's style, wrapped at
  // [maxWidth], with its padding.
  double? _captionWidthOf(double maxWidth) {
    if (widget.caption == null) return null;
    final text = RichTextMarkdown.decode(widget.body).plain;
    if (text.isEmpty) return null;
    final painter = TextPainter(
      text: TextSpan(text: text, style: widget.textStyle),
      textDirection: Directionality.of(context),
      textScaler: MediaQuery.textScalerOf(context),
    )..layout(maxWidth: maxWidth - widget.textPadding.horizontal);
    final width = painter.width + widget.textPadding.horizontal;
    painter.dispose();
    return width;
  }

  // The time pill's content width: the meta as it lays out (the time, and
  // "edited" when shown) and its status. A placement that keeps a slot of
  // its own for an outgoing message's status
  // (`MediaTimePillPlacement.outgoingExtraWidth`) has the glyph, or a
  // failed message's [badge], drawn in that slot; otherwise the glyph is in
  // the meta and the badge follows it at its drawn size. The badge's
  // larger press square never widens the pill.
  double _timeWidthOf(BuildContext context, {DemoErrorBadgeStyle? badge}) {
    final meta = DemoMessageMeta.sizeOf(
      context,
      createdAt: widget.createdAt,
      delivery: widget.delivery,
      edited: widget.edited,
    );
    final slot = widget.isOutgoing
        ? widget.host.policy.chrome.timePill.outgoingExtraWidth
        : 0.0;
    if (slot > 0) {
      return meta.width -
          (DemoMessageMeta.showsStatus(widget.delivery)
              ? DemoMessageMeta.statusWidth
              : 0);
    }
    return meta.width +
        switch (badge) {
          final badge? => DemoMessageMeta.statusGap + badge.size,
          null => 0,
        };
  }

  // The layout of [input], laid out again only when the input changes.
  MediaLayout _layoutOf(MediaLayoutInput input) {
    if (_layout case final layout? when input == _input) return layout;
    _input = input;
    return _layout = widget.host.policy.layout(input);
  }

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, constraints) {
      final direction = Directionality.of(context);
      final screen = MediaQuery.sizeOf(context);
      final rowWidth = constraints.hasBoundedWidth
          ? constraints.maxWidth
          : screen.width;
      final invertMedia = LinkPreviewWire.readInvertMedia(widget.payload);
      final chipPolicy = ReactionChipsGeometry.policyOf(context);
      // A link preview's card is under a text; media without words is alone.
      final kind = switch ((widget.items.isEmpty, widget.caption)) {
        (true, _) => ReactionMessageKind.text,
        (false, _?) => ReactionMessageKind.caption,
        (false, null) => ReactionMessageKind.media,
      };
      final inBubble = chipPolicy.inBubble(kind);
      final reactionsInside = inBubble && widget.hasReactions;
      final composition = MediaBubbleComposition(
        invertMedia: invertMedia,
        hasCaption: widget.caption != null,
        hasHeader: widget.header != null,
        reactionsBelow: reactionsInside,
      );
      final correlation = ChatCorrelation(
        chatId: widget.host.chatId,
        scrollId: '${widget.messageId}',
      );
      final errorBadge = widget.errorBadge;
      final failedBadge = switch ((
        widget.delivery,
        widget.selection,
        widget.onRetry,
      )) {
        (DemoDelivery.notSent, final selection?, final onRetry?) =>
          DemoErrorBadge(
            messageId: widget.messageId,
            selection: selection,
            onRetry: onRetry,
            style: errorBadge,
            hitArea: _badgeHits,
          ),
        _ => null,
      };
      // The badge in the time; one beside the bubble is placed below, and
      // the bubble gives up its width.
      final badge = switch (errorBadge.placement) {
        DemoErrorBadgePlacement.time => failedBadge,
        DemoErrorBadgePlacement.besideBubble => null,
      };
      final maxWidth = switch ((failedBadge, errorBadge.placement)) {
        (_?, DemoErrorBadgePlacement.besideBubble) =>
          rowWidth - errorBadge.gap - errorBadge.hitSize,
        _ => rowWidth,
      };
      final card = _cardOf(direction);
      final input = composition.inputFor(
        MediaLayoutInput(
          text: MediaLayoutText.of(context),
          items: widget.items,
          availableWidth: screen.width,
          displaySize: screen,
          widthClass: ChromeWidthClass.of(context),
          maxContentWidth: maxWidth,
          captionWidth: _captionWidthOf(maxWidth),
          linkPreview: card,
          isOutgoing: widget.isOutgoing,
          showsAvatar: !widget.isOutgoing,
          chrome: MediaLayoutChrome(
            timeWidth: _timeWidthOf(
              context,
              badge: switch (badge) {
                _? => errorBadge,
                null => null,
              },
            ),
            // Under a card the time is the meta's own line; over media its
            // pill is as tall as the platform's (the placement's default
            // text height), not the meta's.
            timeHeight: card == null ? 0 : 13,
            bubbleRadius: widget.borderRadius.topLeft.x,
            // Each corner as the bubble draws it: its group pins the
            // corners on the sender's side, and the media there follows.
            bubbleCorners: MediaCornerRadii(
              topLeft: widget.borderRadius.topLeft.x,
              topRight: widget.borderRadius.topRight.x,
              bottomLeft: widget.borderRadius.bottomLeft.x,
              bottomRight: widget.borderRadius.bottomRight.x,
            ),
          ),
          correlation: correlation,
        ),
      );
      final layout = _layoutOf(input);
      final time = DemoDeliveryMeta(
        createdAt: widget.createdAt,
        color: widget.metaColor,
        delivery: widget.delivery,
        edited: widget.edited,
      );
      // The badge sits beside the time, mirrored with the chat's direction.
      final meta = switch (badge) {
        final badge? => DemoErrorBadgeAfterTime(time: time, badge: badge),
        null => time,
      };
      final placement = MediaBubbleTime.of(layout, input);
      Widget pill() => _TimePill(
        createdAt: widget.createdAt,
        delivery: widget.delivery,
        edited: widget.edited,
        look: _TimePillLook.of(widget.host.policy.family),
        padding: widget.host.policy.chrome.timePill.paddingFor(input.chrome),
        badge: badge,
        badgeSize: errorBadge.size,
      );
      final caption = switch ((widget.caption, placement)) {
        (final caption?, MediaBubbleTime.inText) => Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            caption,
            // The row of chips has the time while there is one: this line
            // closes as that one opens.
            TweenAnimationBuilder<double>(
              tween: Tween(end: reactionsInside ? 0 : 1),
              duration: ReactionChips.animatesIn(context)
                  ? ChatMessageChangeParams.duration
                  : Duration.zero,
              curve: ChatMessageChangeParams.curve,
              builder: (context, shown, meta) => shown == 0
                  ? const SizedBox.shrink()
                  : ClipRect(
                      child: Align(
                        alignment: AlignmentDirectional.topEnd,
                        heightFactor: shown,
                        child: Opacity(opacity: shown, child: meta),
                      ),
                    ),
              child: meta,
            ),
          ],
        ),
        (final caption, _) => caption,
      };
      final content = MessageMediaBubbleLayout(
        layout: layout,
        items: widget.items,
        policy: widget.host.policy,
        composition: composition,
        caption: caption,
        captionRevision: widget.body,
        header: widget.header,
        time: switch (placement) {
          // The pill is over the media: it goes with the cells' overlays
          // while the viewer shows one of the items.
          MediaBubbleTime.overMedia => switch (MessageMediaStateScope.maybeOf(
            context,
          )) {
            final state? => MediaViewerFade(
              state: state,
              items: [for (final item in widget.items) item.id],
              child: pill(),
            ),
            null => pill(),
          },
          MediaBubbleTime.underCard => Align(
            alignment: AlignmentDirectional.bottomEnd,
            child: meta,
          ),
          MediaBubbleTime.inLastFileRow || MediaBubbleTime.inText => null,
        },
        textPadding: widget.textPadding,
        downloadContext: widget.host.downloadContext,
        correlation: correlation,
        selection: widget.selection,
        messageId: widget.messageId,
        sendState: switch (widget.delivery) {
          DemoDelivery.sending => MediaSendState.sending,
          DemoDelivery.notSent => MediaSendState.failed,
          DemoDelivery.sent || DemoDelivery.read || null => MediaSendState.none,
        },
        chromeHitAt: failedBadge == null ? null : _badgeHits.inlineHitAt,
        onOpenViewer: switch (widget.host.onOpenViewer) {
          final open? => (request) => open(context, request, widget.items),
          null => null,
        },
        onItemMenu: switch (widget.host.onItemMenu) {
          final menu? => (part, rect) => menu(
            context,
            widget.messageId,
            part,
            rect,
          ),
          null => null,
        },
        onLinkPreview: switch (widget.host.onLinkPreview) {
          final open? => (part, page) => open(widget.messageId, part, page),
          null => null,
        },
        linkPreviewColors: LinkPreviewCardColors(
          accent: widget.isOutgoing
              ? const Color(0xFFFFFFFF)
              : const Color(0xFF64B5F6),
          text: widget.textStyle.color,
          outgoing: widget.isOutgoing,
        ),
        // On the accent bubble the disc takes the text's colour and its icon
        // the bubble's; an incoming row keeps the accent disc.
        fileRowColors: switch ((widget.isOutgoing, widget.textStyle.color)) {
          (true, final text?) => MediaFileRowColors(
            disc: text,
            discIcon: widget.color,
            back: text.withValues(alpha: 0.15),
          ),
          _ => null,
        },
      );
      final bubble = DecoratedBox(
        decoration: BoxDecoration(
          color: widget.color,
          borderRadius: widget.borderRadius,
          boxShadow: const <BoxShadow>[
            BoxShadow(
              color: Color(0x33000000),
              blurRadius: 4,
              offset: Offset(0, 1),
            ),
          ],
        ),
        // One shape with or without the row, so the media stays mounted as
        // reactions come and go.
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Stack(
              children: [
                content,
                // The last file row keeps room for the time at its end.
                if (placement == MediaBubbleTime.inLastFileRow)
                  PositionedDirectional(end: 10, bottom: 8, child: meta),
              ],
            ),
            if (widget.reactionsBuilder case final chips? when inBubble)
              SizedBox(
                width: widget.hasReactions
                    ? math.max(
                        layout.size.width,
                        DemoMediaBubble._minReactionsWidth,
                      )
                    : layout.size.width,
                child: chips(
                  kind,
                  time: meta,
                  resizes: true,
                  padding: EdgeInsetsDirectional.fromSTEB(
                    widget.textPadding.left,
                    // The gap counts from the caption, whose own padding is
                    // above the row already.
                    math.max(
                      0,
                      chipPolicy.gapAbove(kind) -
                          (kind == ReactionMessageKind.media
                              ? 0
                              : widget.textPadding.bottom),
                    ),
                    widget.textPadding.right,
                    widget.textPadding.bottom,
                  ),
                ),
              ),
          ],
        ),
      );
      final marked = switch (widget.selection) {
        final controller? => ChatMessageSurfaceBounds(
          controller: controller,
          messageId: widget.messageId,
          shape: RoundedRectangleBorder(borderRadius: widget.borderRadius),
          child: bubble,
        ),
        null => bubble,
      };
      final surface = widget.quickReaction?.call(marked) ?? marked;
      final below = switch (widget.reactionsBuilder) {
        final chips? when !inBubble && widget.hasReactions => Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: widget.isOutgoing
              ? CrossAxisAlignment.end
              : CrossAxisAlignment.start,
          children: [
            surface,
            SizedBox(height: chipPolicy.gapAbove(kind)),
            chips(kind),
          ],
        ),
        _ => surface,
      };
      // Beside the bubble the badge still answers through the media's hit
      // order: the message's row is where a press is looked up.
      return switch ((failedBadge, errorBadge.placement)) {
        (final badge?, DemoErrorBadgePlacement.besideBubble) =>
          DemoErrorBadgeBeside(bubble: below, badge: badge),
        _ => below,
      };
    },
  );
}

/// The fill and corners of the time pill over media, per platform.
///
/// | | Fill | Corners |
/// | --- | --- | --- |
/// | Android | black at 0.24 | 8 |
/// | iOS | black at 0.3 | 9 |
/// | Desktop | black at 0.33 | half the pill's height |
@immutable
final class _TimePillLook {
  const _TimePillLook({required this.fill, this.radius});

  factory _TimePillLook.of(MessageMediaPlatform family) => switch (family) {
    // The media time fill (0x66 black) painted at 0.6 of its alpha; corners
    // at most 8, which the media's bottom corners always reach in a bubble.
    MessageMediaPlatform.android => const _TimePillLook(
      fill: Color(0x3D000000),
      radius: 8,
    ),
    // A stretchable 18 pt circle of the media status fill.
    MessageMediaPlatform.ios => const _TimePillLook(
      fill: Color(0x4D000000),
      radius: 9,
    ),
    // The date-over-image fill, a full pill.
    MessageMediaPlatform.desktop => const _TimePillLook(
      fill: Color(0x54000000),
    ),
  };

  final Color fill;

  /// The corners; null rounds them to half the pill's height.
  final double? radius;
}

/// The time over the media: the meta on a dark pill, laid out in the rect
/// the layout reports, [padding] in from its start, with a failed message's
/// [badge] after it.
class _TimePill extends StatelessWidget {
  const _TimePill({
    required this.createdAt,
    required this.delivery,
    required this.edited,
    required this.look,
    required this.padding,
    required this.badgeSize,
    this.badge,
  });

  final DateTime createdAt;
  final DemoDelivery? delivery;
  final bool edited;
  final _TimePillLook look;
  final double padding;
  final Widget? badge;

  /// The badge's drawn side: the room it takes in the row. Its press square
  /// is larger and spills around it, so it does not widen the pill.
  final double badgeSize;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, constraints) => DecoratedBox(
      decoration: BoxDecoration(
        color: look.fill,
        borderRadius: BorderRadius.circular(
          look.radius ?? constraints.maxHeight / 2,
        ),
      ),
      child: Padding(
        padding: EdgeInsetsDirectional.symmetric(horizontal: padding),
        child: Align(
          alignment: AlignmentDirectional.centerStart,
          // The pill's width follows the layout's transition when the badge
          // comes or goes: its content shrinks to fit until the pill has
          // grown.
          child: FittedBox(
            fit: BoxFit.scaleDown,
            // The time is status chrome: a click on it is no tap of the
            // row. The badge is outside the barrier: a click on it is its
            // own.
            child: switch ((
              ChatMessageTapBarrier(
                child: DemoDeliveryMeta(
                  createdAt: createdAt,
                  color: const Color(0xFFFFFFFF),
                  delivery: delivery,
                  edited: edited,
                ),
              ),
              badge,
            )) {
              (final time, final badge?) => DemoErrorBadgeAfterTime(
                time: time,
                gap: DemoMessageMeta.statusGap,
                badge: SizedBox.square(
                  dimension: badgeSize,
                  child: OverflowBox(
                    maxWidth: double.infinity,
                    maxHeight: double.infinity,
                    child: badge,
                  ),
                ),
              ),
              (final time, null) => time,
            },
          ),
        ),
      ),
    ),
  );
}
