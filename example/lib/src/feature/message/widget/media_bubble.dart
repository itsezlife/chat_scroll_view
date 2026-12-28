import 'dart:math' as math;

import 'package:chat_scroll_view/chat_scroll_view.dart';
import 'package:chat_scroll_view_example/src/feature/audio/widget/composer_record_slot.dart';
import 'package:chat_scroll_view_example/src/feature/audio/widget/once_opening.dart';
import 'package:chat_scroll_view_example/src/feature/message/model/chat_received_link_preview.dart';
import 'package:chat_scroll_view_example/src/feature/message/model/message_delivery.dart';
import 'package:chat_scroll_view_example/src/feature/message/model/message_media_binding.dart';
import 'package:chat_scroll_view_example/src/feature/message/model/message_sounds.dart';
import 'package:chat_scroll_view_example/src/feature/message/model/message_tokens.dart';
import 'package:chat_scroll_view_example/src/feature/message/widget/delivery_mark_motion.dart';
import 'package:chat_scroll_view_example/src/feature/message/widget/failed_badge.dart';
import 'package:chat_scroll_view_example/src/feature/message/widget/message_meta.dart';
import 'package:chat_scroll_view_example/src/feature/message/widget/message_reactions.dart';
import 'package:chat_scroll_view_example/src/feature/message/widget/message_tokens_scope.dart';
import 'package:chat_ui/chat_ui.dart'
    show
        ReactionChips,
        ReactionChipsGeometry,
        ViewOnceAnchor,
        ViewOncePictureRow,
        ViewOnceRoundRow,
        ViewOnceRow;
import 'package:chrome_foundation/chrome_foundation.dart' show ChromeWidthClass;
import 'package:content_model/content_model.dart';
import 'package:content_model/markdown.dart' show RichTextMarkdown;
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart' show OverflowBoxFit;
import 'package:message_media/message_media.dart';

/// The bubble of a message with media or a link preview: its items laid out
/// by the chat's message media policy, its caption (the message's text
/// body), its header and its time, composed by `MessageMediaBubbleLayout`.
///
/// The link preview comes from the message's payload through
/// [ChatReceivedLinkPreview.read]: a page the sender attached is drawn as it
/// came, a field without a page is looked up through the chat's resolver
/// ([MessageMediaBinding.lookUp]) and drawn once it loads.
///
/// The host measures the caption ([captionWidth]), so
/// a policy that widens media to its caption gets the width
/// (`MediaLayoutInput.captionWidth`).
///
/// The user's own message shows its [delivery] in the time pill, moving
/// between statuses as the platform does (`DeliveryMeta`), and the
/// media its send state: an upload's ring and cross while sending, no
/// status control once failed. A failed message's error badge sits where
/// its platform puts it ([errorBadge]: beside the time, or beside the
/// bubble); wherever it is, it answers through the media's own hit order
/// (`chromeHitAt`), since the media is the message's one non-text body.
class MediaBubble extends StatefulWidget {
  /// The bubble of the message [messageId].
  const MediaBubble({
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
    this.captionWidth,
    this.header,
    this.headerWidth,
    this.gutter = 0,
    this.capIn,
    this.selection,
    this.delivery,
    this.onRetry,
    this.errorBadge = const FailedBadgeStyle.android(),
    this.reactions,
    this.quickReaction,
    super.key,
  });

  /// How a failed message looks: its badge in the time (over the media or
  /// beside the time under it) or beside the bubble.
  final FailedBadgeStyle errorBadge;

  /// What the time pill of the user's own message shows; null for
  /// another's.
  final DeliveryGlyph? delivery;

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
  final MessageMediaBinding host;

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

  /// The width the [caption] takes at most `maxWidth` wide, without its
  /// padding; null measures the plain text of [body] in [textStyle].
  final double Function(BuildContext context, double maxWidth)? captionWidth;

  /// The width the whole [header] takes, without its padding.
  final double Function(BuildContext context)? headerWidth;

  /// The sender's name, for where the media's policy puts it; null without
  /// one.
  final Widget Function(MediaHeaderPlace place)? header;

  /// The room beside the bubble in its row, the avatar's, which is a part of
  /// this one's width: media that grows takes it.
  final double gutter;

  /// The bubble's cap in the width given; null caps it by that width less the
  /// [gutter].
  final double Function(double room)? capIn;

  /// The chat's selection facade: the media registers as the message's
  /// non-text body with it.
  final ChatSelectionController? selection;

  /// Puts the quick reaction control at the bubble; none without it.
  final Widget Function(Widget bubble)? quickReaction;

  /// The message's reactions; null for a message that cannot have any.
  ///
  /// They are under everything else in the bubble, or, for media without a
  /// caption where the platform says so, under the bubble.
  final MessageRowReactions? reactions;

  bool get _hasReactions => !(reactions?.isEmpty ?? true);

  /// The narrowest the line of the chips and the time is laid out.
  static const double _minReactionsWidth = 160;

  @override
  State<MediaBubble> createState() => _MediaBubbleState();
}

class _MediaBubbleState extends State<MediaBubble> {
  /// Where the error badge answers, for the media to ask first.
  final FailedBadgeHitArea _badgeHits = FailedBadgeHitArea();

  ChatReceivedLinkPreview _received = ChatReceivedLinkPreview.none;
  LinkPreviewRequest? _lookup;
  MediaLayoutInput? _input;

  /// The caption's width as last measured, and what it was measured of.
  (
    ({
      String body,
      TextStyle style,
      TextScaler scaler,
      TextDirection direction,
      double maxWidth,
    }),
    double,
  )?
  _measured;
  MediaLayout? _layout;

  @override
  void initState() {
    super.initState();
    _read();
    _followSounds();
  }

  @override
  void didUpdateWidget(MediaBubble oldWidget) {
    super.didUpdateWidget(oldWidget);
    oldWidget.host.sounds?.openedChanges.removeListener(_onOpened);
    _followSounds();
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
    widget.host.sounds?.openedChanges.removeListener(_onOpened);
    super.dispose();
  }

  void _read() {
    _received = ChatReceivedLinkPreview.read(
      widget.payload,
      body: RichTextMarkdown.decode(widget.body),
      resolveWithoutField: widget.host.resolveHistoryLinkPreviews,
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
    if (widget.captionWidth case final measure?) {
      final of = (
        body: widget.body,
        style: widget.textStyle,
        scaler: MediaQuery.textScalerOf(context),
        direction: Directionality.of(context),
        maxWidth: maxWidth - widget.textPadding.horizontal,
      );
      if (_measured case (final last, final width) when last == of) {
        return width;
      }
      final width =
          measure(context, math.max(0, of.maxWidth)) +
          widget.textPadding.horizontal;
      _measured = (of, width);
      return width;
    }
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

  // What the bubble of a text holds beside its [card]: the widest of the
  // text, the name, and the chips or the time that has a line of its own.
  double? _besideCardOf(
    double maxWidth, {
    required MediaLinkPreviewInput? card,
    required bool timeInText,
  }) {
    final text = _captionWidthOf(maxWidth);
    if (text == null) return null;
    final padding = widget.textPadding.horizontal;
    final time = MessageMeta.sizeOf(
      context,
      createdAt: widget.createdAt,
      delivery: widget.delivery,
      edited: widget.edited,
    );
    // A desktop card has the name end with it.
    final nameWidens =
        card == null ||
        widget.host.policy.family != MessageMediaPlatform.desktop;
    return math.min(
      maxWidth,
      [
        text,
        if (widget.headerWidth case final name? when nameWidens)
          name(context) + padding,
        if (widget.reactions case final of? when widget._hasReactions)
          math.max(
            MediaBubble._minReactionsWidth,
            ReactionChipsGeometry.of(
                  context,
                  of.reactions,
                  kind: of.chat.kind,
                  message: ReactionMessageKind.text,
                  maxWidth: math.max(0, maxWidth - padding),
                  time: time,
                ).size.width +
                padding,
          )
        else if (timeInText)
          time.width + padding,
      ].fold<double>(0, math.max),
    );
  }

  // The time pill's content width: the meta as it lays out (the time, and
  // "edited" when shown) and its status. A placement that keeps a slot of
  // its own for an outgoing message's status
  // (`MediaTimePillPlacement.outgoingExtraWidth`) has the glyph, or a
  // failed message's [badge], drawn in that slot; otherwise the glyph is in
  // the meta and the badge follows it at its drawn size. The badge's
  // larger press square never widens the pill.
  double _timeWidthOf(BuildContext context, {FailedBadgeStyle? badge}) {
    final slot = widget.isOutgoing
        ? widget.host.policy.chrome.timePill.outgoingExtraWidth
        : 0.0;
    return switch (slot > 0) {
      true =>
        _metaSizeOf(context).width -
            (MessageMeta.showsStatus(widget.delivery)
                ? MessageMeta.statusWidth
                : 0),
      false => _metaSizeOf(context, badge: badge).width,
    };
  }

  // The meta as it stands on a line of the bubble, a failed message's [badge]
  // after it.
  Size _metaSizeOf(BuildContext context, {FailedBadgeStyle? badge}) {
    final meta = MessageMeta.sizeOf(
      context,
      createdAt: widget.createdAt,
      delivery: widget.delivery,
      edited: widget.edited,
    );
    return switch (badge) {
      final badge? => Size(
        meta.width + MessageMeta.statusGap + badge.size,
        meta.height,
      ),
      null => meta,
    };
  }

  // The layout of [input], laid out again only when the input changes.
  MediaLayout _layoutOf(MediaLayoutInput input) {
    if (_layout case final layout? when input == _input) return layout;
    _input = input;
    return _layout = widget.host.policy.layout(input);
  }

  // Whether the message's content was opened: its mark goes without the row
  // being given another message.
  late bool _isOpened = _readOpened();

  // The time what stays for some seconds still has.
  MediaRunningCountdown? _countdown;

  // The message's items. Once they are gone the message has another row, and
  // the surface they were on still leaves with them.
  List<MediaItem> get _items => widget.items;

  final GlobalKey _bubbleKey = GlobalKey();

  void _openOnce(BuildContext context, MessageSounds sounds, MediaItem item) =>
      OnceOpening.open(
        context,
        sounds: sounds,
        item: item,
        policy: widget.host.policy,
        anchor: _onceAnchor,
        bubble: _onceBubble,
        round: _onceRound(context),
      );

  // What of the bubble goes to the surface: the round video's circle, or the
  // voice with the bubble's inset around it. The name and the caption stay.
  Rect? _oncePart() {
    final box = _bubbleKey.currentContext?.findRenderObject();
    final media = box is RenderMediaBubbleBox ? box.mediaRect : null;
    if (media == null) return null;
    return switch (_onceCircle) {
      final circle? => circle.shift(media.topLeft),
      null => media.inflate(widget.host.policy.corners.bubbleInset),
    };
  }

  Rect? get _onceCircle =>
      _layout?.blocks.whereType<MediaBlock$Round>().firstOrNull?.circle;

  // The voice's shape as it leaves the bubble. A round video has none around
  // it.
  RRect? _onceShape() => switch (_oncePart()) {
    final part? when _onceCircle == null => widget.borderRadius.toRRect(part),
    _ => null,
  };

  // Where that is now.
  ViewOnceAnchor? _onceAnchor() {
    final context = _bubbleKey.currentContext;
    final part = _oncePart();
    if (context == null || part == null) return null;
    RenderObject? chat;
    context.visitAncestorElements((element) {
      if (element.widget is! ChatScrollView) return true;
      chat = element.findRenderObject();
      return false;
    });
    return ViewOnceAnchor.between(context.findRenderObject(), chat, part: part);
  }

  MessageMediaView _mediaBy(MessageMediaPolicy policy, MediaLayout layout) =>
      MessageMediaView(
        layout: layout,
        items: _items,
        policy: policy,
        isOutgoing: widget.isOutgoing,
        contentOpened: _isOpened,
        fileRowColors: _fileRowColors,
        countdown: _countdown,
      );

  // What the row of a round video draws, as it stands now; null for a voice.
  OnceRound? _onceRound(BuildContext context) {
    final policy = widget.host.policy;
    final layout = _layout;
    final circle = _onceCircle;
    if (layout == null || circle == null) return null;
    final rest = MediaRoundRest.of(
      _mediaBy(policy, layout).dataOf(_items.first.id),
    );
    if (rest == null) return null;
    final pill = layout.timePill;
    return (
      still: rest.still,
      row: ViewOnceRoundRow(
        diameter: rest.diameter,
        veil: rest.veil,
        control: rest.control,
        time: pill == null ? null : _onceTime(context),
        timePlace: pill?.shift(-circle.topLeft),
      ),
    );
  }

  // What the cell of a photo or a video seen once draws over it now.
  ViewOncePictureRow? _oncePicture() {
    final layout = _layout;
    final item = _items.firstOrNull;
    if (!mounted || layout == null || item == null) return null;
    final rest = MediaPictureRest.of(
      _mediaBy(widget.host.policy, layout).dataOf(item.id),
    );
    if (rest == null) return null;
    final cell = layout.cells.firstWhere((cell) => cell.itemId == item.id).rect;
    final pill = layout.timePill;
    return ViewOncePictureRow(
      size: rest.size,
      veil: rest.veil,
      control: rest.control,
      corner: rest.corner,
      time: pill == null
          ? null
          : Stack(
              children: [
                Positioned.fromRect(
                  rect: pill.shift(-cell.topLeft),
                  child: _onceTime(context),
                ),
              ],
            ),
    );
  }

  // The time in its pill, as over the media.
  Widget _onceTime(BuildContext context) => _TimePill(
    createdAt: widget.createdAt,
    delivery: widget.delivery,
    edited: widget.edited,
    tokens: MessageTokensScope.of(context).media,
    family: widget.host.policy.family,
    padding: widget.host.policy.chrome.timePill.paddingFor(_input!.chrome),
    badgeSize: widget.errorBadge.size,
  );

  Widget _onceBubble(BuildContext context, MessageMediaPolicy policy) {
    final input = _input!;
    final layout = policy.layout(input);
    return DecoratedBox(
      decoration: BoxDecoration(
        color: widget.color,
        borderRadius: widget.borderRadius,
      ),
      child: Stack(
        children: [
          Padding(
            padding: EdgeInsets.all(policy.corners.bubbleInset),
            child: _mediaBy(policy, layout),
          ),
          // Under a caption the time is the caption's, and stays with it.
          if (MediaBubbleTime.of(layout, input) ==
              MediaBubbleTime.inLastFileRow)
            PositionedDirectional(
              end: 10,
              bottom: 8,
              child: DeliveryMeta(
                createdAt: widget.createdAt,
                color: widget.metaColor,
                delivery: widget.delivery,
                edited: widget.edited,
              ),
            ),
        ],
      ),
    );
  }

  // On the accent bubble the disc takes the text's colour and its icon the
  // bubble's; an incoming row keeps the accent disc.
  MediaFileRowColors? get _fileRowColors =>
      switch ((widget.isOutgoing, widget.textStyle.color)) {
        (true, final text?) => MediaFileRowColors(
          disc: text,
          discIcon: widget.color,
          back: text.withValues(alpha: 0.15),
        ),
        _ => null,
      };

  bool _readOpened() => widget.host.sounds?.isOpened(widget.messageId) ?? true;

  void _onOpened() {
    if (!mounted) return;
    final opened = _readOpened();
    final countdown = widget.host.sounds?.countdownOf(widget.messageId);
    if (opened == _isOpened && countdown == _countdown) return;
    setState(() {
      _isOpened = opened;
      _countdown = countdown;
    });
  }

  void _followSounds() {
    widget.host.sounds
      ?..shows(widget.messageId, _items)
      ..openedChanges.addListener(_onOpened);
    _isOpened = _readOpened();
    _countdown = widget.host.sounds?.countdownOf(widget.messageId);
  }

  @override
  Widget build(BuildContext context) => MediaTranscriptsBuilder(
    items: _items,
    message: widget.messageId,
    traits: switch (widget.delivery) {
      DeliveryGlyph.sending ||
      DeliveryGlyph.notSent => const {TranscriptionBar.unsent},
      _ => const {},
    },
    builder: (context, transcripts) => MediaPlayingBuilder(
      items: _items,
      builder: (context, playing) => _bubble(context, playing, transcripts),
    ),
  );

  Widget _bubble(
    BuildContext context,
    Set<MediaItemId> playing,
    Map<MediaItemId, MediaTranscript> transcripts,
  ) => LayoutBuilder(
    builder: (context, constraints) {
      final tokens = MessageTokensScope.of(context);
      final shownCaption = widget.caption;
      final direction = Directionality.of(context);
      final screen = MediaQuery.sizeOf(context);
      // All of the row, which growing media may take, and the bubble's part.
      final room = constraints.hasBoundedWidth
          ? constraints.maxWidth
          : screen.width;
      final rowWidth =
          widget.capIn?.call(room) ?? math.max(0, room - widget.gutter);
      final invertMedia = LinkPreviewWire.readInvertMedia(widget.payload);
      final chipPolicy = ReactionChipsGeometry.policyOf(context);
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
        (DeliveryGlyph.notSent, final selection?, final onRetry?) =>
          FailedBadge(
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
        FailedBadgePlacement.time => failedBadge,
        FailedBadgePlacement.besideBubble => null,
      };
      final besideWidth = switch ((failedBadge, errorBadge.placement)) {
        (_?, FailedBadgePlacement.besideBubble) =>
          errorBadge.gap + errorBadge.hitSize,
        _ => 0.0,
      };
      final maxWidth = rowWidth - besideWidth;
      final card = _cardOf(direction);
      final base = MediaLayoutInput(
        text: MediaLayoutText.of(context),
        items: _items,
        availableWidth: screen.width,
        gutter: widget.gutter,
        textDirection: direction,
        growthWidth: math.max(
          0,
          room - besideWidth - 2 * widget.host.policy.corners.bubbleInset,
        ),
        displaySize: screen,
        widthClass: ChromeWidthClass.of(context),
        maxContentWidth: maxWidth,
        captionWidth: _items.isEmpty
            ? _besideCardOf(
                maxWidth,
                card: card,
                timeInText: card == null || invertMedia,
              )
            : _captionWidthOf(maxWidth),
        linkPreview: card,
        isOutgoing: widget.isOutgoing,
        playing: playing,
        transcripts: transcripts,
        // Read only where it matters: a row that plays nothing is not built
        // again as the keyboard moves.
        keyboardUp:
            playing.isNotEmpty && MediaQuery.viewInsetsOf(context).bottom > 0,
        showsAvatar: !widget.isOutgoing,
        chrome: MediaLayoutChrome(
          timeWidth: _timeWidthOf(context, badge: badge?.style),
          timeLine: _metaSizeOf(context, badge: badge?.style),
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
      );
      final around = widget.host.policy.bubbleOf(
        base,
        hasCaption: shownCaption != null,
      );
      // A link preview's card is under a text; media without words is alone,
      // and without a bubble it is as a sticker.
      final kind = switch ((_items.isEmpty, shownCaption)) {
        (true, _) => ReactionMessageKind.text,
        (false, _?) => ReactionMessageKind.caption,
        (false, null) when around.hasBubble => ReactionMessageKind.media,
        (false, null) => ReactionMessageKind.sticker,
      };
      final inBubble = chipPolicy.inBubble(kind);
      final reactionsInside = inBubble && widget._hasReactions;
      final composition = MediaBubbleComposition(
        invertMedia: invertMedia,
        hasCaption: shownCaption != null,
        hasHeader:
            widget.header != null && around.header == MediaHeaderPlace.inBubble,
        reactionsBelow: reactionsInside,
      );
      final input = composition.inputFor(base);
      final layout = _layoutOf(input);
      // The bubble's width: its media's, or its text's without any.
      final contentWidth = layout.size.isEmpty
          ? layout.widthMetrics?.captionMaxWidth ?? 0
          : layout.size.width + 2 * widget.host.policy.corners.bubbleInset;
      final time = DeliveryMeta(
        createdAt: widget.createdAt,
        color: widget.metaColor,
        delivery: widget.delivery,
        edited: widget.edited,
      );
      // The badge sits beside the time, mirrored with the chat's direction.
      final meta = switch (badge) {
        final badge? => FailedBadgeAfterTime(time: time, badge: badge),
        null => time,
      };
      final placement = MediaBubbleTime.of(layout, input);
      Widget pill() => _TimePill(
        createdAt: widget.createdAt,
        delivery: widget.delivery,
        edited: widget.edited,
        tokens: tokens.media,
        family: widget.host.policy.family,
        padding: widget.host.policy.chrome.timePill.paddingFor(input.chrome),
        badge: badge,
        badgeSize: errorBadge.size,
      );
      final caption = switch ((shownCaption, placement)) {
        (final caption?, MediaBubbleTime.inText) => Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            caption,
            // The row of chips has the time while there is one: this line
            // closes as that one opens.
            TweenAnimationBuilder<double>(
              tween: Tween(end: reactionsInside ? 0 : 1),
              duration: ReactionChips.changeTimeIn(context),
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
        items: _items,
        policy: RecordLandings.over(widget.host.policy),
        composition: composition,
        caption: caption,
        captionRevision: widget.body,
        header: around.header == MediaHeaderPlace.hidden
            ? null
            : widget.header?.call(around.header),
        headerPlace: around.header,
        time: switch (placement) {
          // The pill is over the media: it goes with the cells' overlays
          // while the viewer shows one of the items.
          MediaBubbleTime.overMedia => switch (MessageMediaStateScope.maybeOf(
            context,
          )) {
            final state? => MediaViewerFade(
              state: state,
              items: [for (final item in _items) item.id],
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
          DeliveryGlyph.sending => MediaSendState.sending,
          DeliveryGlyph.notSent => MediaSendState.failed,
          DeliveryGlyph.sent ||
          DeliveryGlyph.read ||
          null => MediaSendState.none,
        },
        chromeHitAt: failedBadge == null ? null : _badgeHits.inlineHitAt,
        onOpenViewer: switch (widget.host.taps) {
          final taps? => (request) => switch ((
            widget.host.sounds,
            _items.where((item) => item.id == request.item).firstOrNull,
          )) {
            (final sounds?, final item?) when OnceOpening.takes(item) =>
              _openOnce(context, sounds, item),
            _ => taps.openViewer(
              context,
              request,
              _items,
              cellOf: _oncePicture,
            ),
          },
          null => null,
        },
        onItemMenu: switch (widget.host.taps) {
          final taps? => (part, rect) => taps.openItemMenu(
            context,
            widget.messageId,
            part,
            rect,
          ),
          null => null,
        },
        onLinkPreview: switch (widget.host.taps) {
          final taps? => (part, page) => taps.openLinkPreview(
            widget.messageId,
            part,
            page,
          ),
          null => null,
        },
        isOutgoing: widget.isOutgoing,
        contentOpened: _isOpened,
        countdown: _countdown,
        onPlaybackRefused: widget.host.sounds?.refused,
        linkPreviewColors: LinkPreviewCardColors(
          accent: tokens.bubble(outgoing: widget.isOutgoing).accent,
          text: widget.textStyle.color,
          outgoing: widget.isOutgoing,
        ),
        fileRowColors: _fileRowColors,
      );
      final bubble = MediaBubbleBox(
        key: _bubbleKey,
        decoration: BoxDecoration(
          color: widget.color,
          borderRadius: widget.borderRadius,
          boxShadow: tokens.bubbleShadow,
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
            if (widget.reactions case final reactions? when inBubble)
              _GrowingWidth(
                width: math.max(
                  contentWidth,
                  widget._hasReactions ? MediaBubble._minReactionsWidth : 0,
                ),
                child: MessageReactionChips(
                  of: reactions,
                  kind: kind,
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
      final placed = switch (widget.host.sounds?.once) {
        final once? when _items.any(OnceOpening.takes) => ViewOnceRow(
          once: once,
          itemId: _items.first.id,
          part: _onceShape,
          child: bubble,
        ),
        _ => bubble,
      };
      final marked = switch (widget.selection) {
        final controller? => ChatMessageSurfaceBounds(
          controller: controller,
          messageId: widget.messageId,
          shape: MediaBubbleOutline.of(
            layout,
            bubble: RoundedRectangleBorder(borderRadius: widget.borderRadius),
            inset: widget.host.policy.corners.bubbleInset,
          ),
          child: placed,
        ),
        null => placed,
      };
      final surface = widget.quickReaction?.call(marked) ?? marked;
      // One shape wherever the chips go, and with none of them too: the
      // media stays mounted, the first chip opens its row and the last one
      // closes it.
      final below = switch (widget.reactions) {
        final reactions? => Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: widget.isOutgoing
              ? CrossAxisAlignment.end
              : CrossAxisAlignment.start,
          children: [
            surface,
            if (!inBubble)
              MessageReactionChips(
                of: reactions,
                kind: kind,
                resizes: true,
                padding: EdgeInsetsDirectional.only(
                  top: chipPolicy.gapAbove(kind),
                ),
              ),
          ],
        ),
        null => surface,
      };
      // Beside the bubble the badge still answers through the media's hit
      // order: the message's row is where a press is looked up.
      return MediaRowRoom(
        gutter: widget.gutter,
        child: switch ((failedBadge, errorBadge.placement)) {
          (final badge?, FailedBadgePlacement.besideBubble) =>
            FailedBadgeBeside(bubble: below, badge: badge),
          _ => below,
        },
      );
    },
  );
}

/// [child] laid out [width] wide, in a box that goes to a new width along the
/// change of the reactions: a bubble widened by its first chip grows both
/// ways at once.
class _GrowingWidth extends StatelessWidget {
  const _GrowingWidth({required this.width, required this.child});

  final double width;
  final Widget child;

  @override
  Widget build(BuildContext context) => TweenAnimationBuilder<double>(
    tween: Tween(end: width),
    duration: ReactionChips.changeTimeIn(context),
    curve: ChatMessageChangeParams.curve,
    builder: (context, shown, child) => ClipRect(
      clipBehavior: shown == width ? Clip.none : Clip.hardEdge,
      child: SizedBox(
        width: shown,
        child: OverflowBox(
          alignment: AlignmentDirectional.topStart,
          minWidth: width,
          maxWidth: width,
          fit: OverflowBoxFit.deferToChild,
          child: child,
        ),
      ),
    ),
    child: child,
  );
}

/// The time over the media: the meta on a dark pill, laid out in the rect
/// the layout reports, [padding] in from its start, with a failed message's
/// [badge] after it. Filled as [tokens] say for [family], with the
/// platform's corners.
class _TimePill extends StatelessWidget {
  const _TimePill({
    required this.createdAt,
    required this.delivery,
    required this.edited,
    required this.tokens,
    required this.family,
    required this.padding,
    required this.badgeSize,
    this.badge,
  });

  final DateTime createdAt;
  final DeliveryGlyph? delivery;
  final bool edited;
  final MessageMediaTokens tokens;
  final MessageMediaPlatform family;
  final double padding;
  final Widget? badge;

  /// The badge's drawn side: the room it takes in the row. Its press square
  /// is larger and spills around it, so it does not widen the pill.
  final double badgeSize;

  // The pill's corners; null rounds them to half its height. Android's are
  // at most 8, which the media's bottom corners always reach in a bubble.
  static double? _radiusOf(MessageMediaPlatform family) => switch (family) {
    MessageMediaPlatform.android => 8,
    MessageMediaPlatform.ios => 9,
    MessageMediaPlatform.desktop => null,
  };

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, constraints) => DecoratedBox(
      decoration: BoxDecoration(
        color: tokens.timePill.of(family),
        borderRadius: BorderRadius.circular(
          _radiusOf(family) ?? constraints.maxHeight / 2,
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
                child: DeliveryMeta(
                  createdAt: createdAt,
                  color: tokens.foreground,
                  delivery: delivery,
                  edited: edited,
                ),
              ),
              badge,
            )) {
              (final time, final badge?) => FailedBadgeAfterTime(
                time: time,
                gap: MessageMeta.statusGap,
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
