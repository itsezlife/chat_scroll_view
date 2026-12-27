import 'dart:async';

import 'package:chat_scroll_view/chat_scroll_view.dart';
import 'package:chat_scroll_view_example/src/common/l10n/l10n_context.dart';
import 'package:chat_scroll_view_example/src/common/model/chat_message.dart';
import 'package:chat_scroll_view_example/src/common/widget/app_text_button.dart';
import 'package:chat_scroll_view_example/src/feature/message/model/document_embed.dart';
import 'package:chat_scroll_view_example/src/feature/message/model/message_body_context.dart';
import 'package:chat_scroll_view_example/src/feature/message/model/message_delivery.dart';
import 'package:chat_scroll_view_example/src/feature/message/model/message_media_binding.dart';
import 'package:chat_scroll_view_example/src/feature/message/model/message_tokens.dart';
import 'package:chat_scroll_view_example/src/feature/message/widget/delivery_mark_motion.dart';
import 'package:chat_scroll_view_example/src/feature/message/widget/emoji_message.dart';
import 'package:chat_scroll_view_example/src/feature/message/widget/emoji_message/emoji_chrome.dart'
    show EmojiSendState;
import 'package:chat_scroll_view_example/src/feature/message/widget/emoji_message/emoji_row_hover.dart';
import 'package:chat_scroll_view_example/src/feature/message/widget/failed_badge.dart';
import 'package:chat_scroll_view_example/src/feature/message/widget/media_bubble.dart';
import 'package:chat_scroll_view_example/src/feature/message/widget/message_markdown_theme.dart';
import 'package:chat_scroll_view_example/src/feature/message/widget/message_meta.dart';
import 'package:chat_scroll_view_example/src/feature/message/widget/message_reactions.dart';
import 'package:chat_scroll_view_example/src/feature/message/widget/message_row_frame.dart';
import 'package:chat_scroll_view_example/src/feature/message/widget/message_tokens_scope.dart';
import 'package:chat_scroll_view_example/src/feature/message/widget/row_entrance.dart';
import 'package:chat_ui/chat_ui.dart'
    show
        MessageRowForm,
        ReactionChips,
        ReactionsBelow,
        SpentMediaRow,
        SpentMediaStyle;
import 'package:chrome_foundation/chrome_foundation.dart' show ChromeTypography;
import 'package:content_assets/content_assets.dart';
import 'package:content_model/content_model.dart'
    show EmojiOnly, MessageReactions;
import 'package:flutter/foundation.dart' show ValueListenable;
import 'package:flutter/material.dart';
import 'package:flutter_md/flutter_md.dart';
import 'package:message_media/message_media.dart' show MediaHeaderPlace;

ChatMessageThemeData _layoutOf(BuildContext context) =>
    ChatScrollTheme.messageOf(context);

// --- Bubble ---------------------------------------------------------------

/// A single chat bubble — optional sender label, body text, time, and (for
/// outgoing) a delivery status icon.
///
/// Body text and meta are packed with [ChatMessageBody] (last-line fit /
/// shrink-wrap). The sender label stays above that cluster so run chrome does
/// not participate in meta packing.
///
/// When [selection] is non-null, the body registers with
/// [ChatSelectionController] and mounts [MarkdownWidget] with engine-owned
/// markdown text selection. When null, the body is plain [Text].
///
/// [runLayout] drives chrome: **sender name on first** in the run, **avatar
/// on last** (incoming), column top inset on first, and bubble corner
/// clustering via [ChatBubbleMetrics].
class MessageBubble extends StatelessWidget {
  /// Renders [message] as an incoming or outgoing bubble row.
  const MessageBubble({
    required this.message,
    required this.isOutgoing,
    this.runLayout = const MessageRunLayout(
      isFirstInSenderRun: true,
      isLastInSenderRun: true,
    ),
    this.selection,
    this.host,
    this.delivery,
    this.onAvatarTap,
    this.onSenderTap,
    this.registersMedia = true,
    super.key,
  });

  /// The row of [message]: its bubble once it is fetched, a skeleton while
  /// its chunk still loads (null).
  static Widget orSkeleton(
    IChatMessage? message, {
    required bool isOutgoing,
    required MessageRunLayout runLayout,
    ChatSelectionController? selection,
    MessageBodyContext? host,
    MessageDelivery? delivery,
    void Function(String sender)? onAvatarTap,
    void Function(String sender)? onSenderTap,
  }) => switch (message) {
    final message? => MessageBubble(
      message: message,
      isOutgoing: isOutgoing,
      runLayout: runLayout,
      selection: selection,
      host: host,
      delivery: delivery,
      onAvatarTap: onAvatarTap,
      onSenderTap: onSenderTap,
    ),
    null => const MessageSkeleton(),
  };

  /// What the time pill of the user's own message shows, how its row appears
  /// and its retry; without one an own message shows two checks.
  final MessageDelivery? delivery;

  /// Message to display.
  final IChatMessage message;

  /// Whether the message is the user's own
  /// ([ChatMessageExtension.isFrom]): it drives the row's side, the
  /// bubble's styling and the delivery mark.
  final bool isOutgoing;

  /// Sender-run position from the viewport — do not recompute from neighbors.
  final MessageRunLayout runLayout;

  /// Optional engine selection controller for markdown text selection and inline hits.
  final ChatSelectionController? selection;

  /// The chat screen's seams to the asset cache and its emoji decisions; null
  /// shows no embed and no emoji-only body.
  final MessageBodyContext? host;

  /// Optional tap callback for the sender avatar.
  final void Function(String sender)? onAvatarTap;

  /// Optional tap callback for the sender name header.
  final void Function(String sender)? onSenderTap;

  /// Whether a media message's media registers with [selection] as the
  /// message's non-text body. Off where only the text's links are read (the
  /// draft options' preview): the media's registration answers every inline
  /// hit of the message, the caption's links included.
  final bool registersMedia;

  @override
  Widget build(BuildContext context) {
    final row = MessageReactionsBuilder(
      message: message,
      chat: host?.reactions.chat,
      builder: _content,
    );
    final sounds = host?.media?.sounds;
    if (sounds == null || !message.media.any((it) => it.lifetime.isLimited)) {
      return row;
    }
    final pill = MessageTokensScope.of(context).servicePill;
    final style = SpentMediaStyle(
      fill: pill.fill,
      text: pill.text,
      radius: pill.radius,
    );
    return ListenableBuilder(
      listenable: sounds.openedChanges,
      builder: (context, row) => SpentMediaRow(
        form: MessageRowForm.of(
          message.media,
          isGone: sounds.isSpent(message.id),
        ),
        style: style,
        child: row!,
      ),
      child: row,
    );
  }

  Widget _content(BuildContext context, MessageReactions reactions) {
    // The pill of the user's own message follows its status, which may
    // change while the row stays as it is; a fresh one appears as its
    // platform does.
    if (delivery case final delivery? when isOutgoing) {
      return RowEntrance(
        delivery: delivery,
        messageId: message.id,
        child: ListenableBuilder(
          listenable: delivery.changes,
          builder: (context, _) =>
              _build(context, reactions, delivery.glyphOf(message.id)),
        ),
      );
    }
    return _build(context, reactions, isOutgoing ? DeliveryGlyph.read : null);
  }

  Widget _build(
    BuildContext context,
    MessageReactions reactions,
    DeliveryGlyph? glyph,
  ) {
    final host = this.host;
    // Only a message whose text is emoji-only follows the setting, live,
    // and what is learned of the content it holds.
    if (host != null && selection != null && message.emojiOnly != null) {
      return ListenableBuilder(
        listenable: host.changes,
        builder: (context, _) {
          final policy = host.policy.value;
          // The family carries the user's cap on enlarged emoji (desktop's).
          final platform = policy.family();
          final emojiOnly = policy.emojiOnlyOf(message, platform: platform);
          if (emojiOnly == null) {
            return _row(context, reactions, glyph: glyph);
          }
          // A platform whose emoji-only layout does not mirror keeps its
          // sides in a right-to-left chat: the row stays left to right.
          return Directionality(
            textDirection: platform.textDirectionFor(
              Directionality.of(context),
            ),
            // The time of an emoji-only message follows the pointer over the
            // whole row, so the region is the row's, outside its padding.
            child: EmojiRowHover(
              builder: (context, {required hovered}) => _row(
                context,
                reactions,
                emojiOnly: emojiOnly,
                hovered: hovered,
                glyph: glyph,
              ),
            ),
          );
        },
      );
    }
    return _row(context, reactions, glyph: glyph);
  }

  Widget _row(
    BuildContext context,
    MessageReactions reactions, {
    EmojiOnly? emojiOnly,
    bool hovered = false,
    DeliveryGlyph? glyph,
  }) {
    final content = message.text ?? context.l10n.messageNumber(message.id);
    // Prefer the host pre-parsed AST — parsing belongs at ingest, not mount.
    final markdown = message.markdownBody;
    final outgoing = isOutgoing;
    final layout = _layoutOf(context);
    final tokens = MessageTokensScope.of(context);
    final isFirstInRun = runLayout.isFirstInSenderRun;
    final isLastInRun = runLayout.isLastInSenderRun;

    final edited = message.updatedAt != message.createdAt;
    final errorBadge = FailedBadgeStyle.of(context);
    final onRetry = switch (delivery) {
      final delivery? => () => unawaited(delivery.retry(message.id)),
      null => null,
    };
    final reacted = switch (host) {
      final host? => MessageRowReactions(
        messageId: message.id,
        reactions: reactions,
        own: outgoing,
        chat: host.reactions,
        selection: selection,
      ),
      null => null,
    };
    final bubble = switch ((emojiOnly, selection, host)) {
      (null, final controller?, MessageBodyContext(media: final media?))
          when message.hasMedia =>
        _mediaBubble(
          context,
          host: media,
          selection: controller,
          markdown: markdown,
          outgoing: outgoing,
          sender: isFirstInRun ? message.sender : null,
          edited: edited,
          layout: layout,
          tokens: tokens,
          glyph: glyph,
          errorBadge: errorBadge,
          reactions: reacted,
        ),
      (final emoji?, final controller?, final host?) => EmojiMessage(
        messageId: message.id,
        emojiOnly: emoji,
        selection: controller,
        host: host,
        createdAt: message.createdAt,
        isOutgoing: outgoing,
        edited: edited,
        hovered: hovered,
        reactions: reacted,
        // The same mark as a bubble's, drawn on the pill.
        sendState: switch (glyph) {
          DeliveryGlyph.sending => EmojiSendState.sending,
          DeliveryGlyph.sent => EmojiSendState.sent,
          DeliveryGlyph.read => EmojiSendState.read,
          DeliveryGlyph.notSent => EmojiSendState.error,
          null => EmojiSendState.none,
        },
      ),
      _ => _Bubble(
        messageId: message.id,
        sender: isFirstInRun ? message.sender : null,
        content: content,
        markdown: markdown,
        createdAt: message.createdAt,
        edited: edited,
        isOutgoing: outgoing,
        runLayout: runLayout,
        theme: layout,
        tokens: tokens,
        selection: selection,
        embedResolvers: host?.embedResolvers,
        plainText: host?.plainText,
        onSenderTap: onSenderTap,
        delivery: glyph,
        onRetry: onRetry,
        errorBadge: errorBadge,
        // Mounted with none too: the first chip appears, the last one leaves.
        reactions: switch (reacted) {
          final reacted? => MessageReactionChips(
            of: reacted,
            kind: ReactionMessageKind.text,
          ),
          null => null,
        },
        reactionsShown: reactions,
      ),
    };
    // A media bubble places its own badge (the media answers its hits);
    // a text bubble's badge goes beside it here where the look says so.
    final placed = switch ((
      bubble,
      glyph,
      selection,
      onRetry,
      errorBadge.placement,
    )) {
      (
        _Bubble(),
        DeliveryGlyph.notSent,
        final selection?,
        final onRetry?,
        FailedBadgePlacement.besideBubble,
      ) =>
        FailedBadgeBeside(
          bubble: bubble,
          badge: FailedBadge(
            messageId: message.id,
            selection: selection,
            onRetry: onRetry,
            style: errorBadge,
          ),
        ),
      (_Bubble(), _, _, _, _) =>
        host?.reactions.quickReaction(
              id: message.id,
              own: outgoing,
              bubble: bubble,
            ) ??
            bubble,
      _ => bubble,
    };
    return MessageRowFrame(
      theme: layout,
      outgoing: outgoing,
      runLayout: runLayout,
      bubble: RowEntrance.bubble(context, placed),
      bubbleTakesGutter: bubble is MediaBubble,
      avatar: !outgoing && isLastInRun
          ? MessageAvatar(
              sender: message.sender,
              size: layout.avatarSize,
              color: tokens.senderColor(message.sender),
              onTap: switch (onAvatarTap) {
                final tap? => () => tap(message.sender),
                null => null,
              },
            )
          : null,
    );
  }
}

extension on MessageBubble {
  // The sender's name in the bubble of a media message.
  static TextStyle _senderStyle(BuildContext context, {Color? color}) =>
      ChromeTypography.of(context).copyWith(
        color: color,
        fontWeight: FontWeight.w600,
        fontSize: 13,
        height: 1.15,
      );

  // A message with media or a link preview: its items, card, caption,
  // header and time in one media bubble.
  Widget _mediaBubble(
    BuildContext context, {
    required MessageMediaBinding host,
    required ChatSelectionController selection,
    required Markdown? markdown,
    required bool outgoing,
    required String? sender,
    required bool edited,
    required ChatMessageThemeData layout,
    required MessageTokens tokens,
    required DeliveryGlyph? glyph,
    required FailedBadgeStyle errorBadge,
    required MessageRowReactions? reactions,
  }) {
    final colors = tokens.bubble(outgoing: outgoing);
    final textStyle = colors.bodyStyle;
    final body = markdown?.markdown ?? '';
    return MediaBubble(
      messageId: message.id,
      items: message.media,
      payload: switch (message) {
        ChatMessage$User(:final payload) => payload,
        _ => const {},
      },
      body: body,
      host: host,
      createdAt: message.createdAt,
      edited: edited,
      isOutgoing: outgoing,
      color: colors.fill,
      metaColor: colors.meta,
      textStyle: textStyle,
      borderRadius: ChatBubbleMetrics.bubbleBorderRadius(
        theme: layout,
        outgoing: outgoing,
        run: runLayout,
      ).resolve(Directionality.of(context)),
      textPadding: ChatBubbleMetrics.bubbleContentPadding(
        theme: layout,
      ).resolve(Directionality.of(context)),
      selection: registersMedia ? selection : null,
      delivery: glyph,
      errorBadge: errorBadge,
      quickReaction: switch (this.host?.reactions) {
        final chat? => (bubble) => chat.quickReaction(
          id: message.id,
          own: outgoing,
          bubble: bubble,
        ),
        null => null,
      },
      reactions: reactions,
      onRetry: switch (delivery) {
        final delivery? => () => unawaited(delivery.retry(message.id)),
        null => null,
      },
      caption: switch (markdown) {
        final md? when body.trim().isNotEmpty => _RegisteredChatMdBody(
          selection: selection,
          messageId: message.id,
          markdown: md,
          textStyle: textStyle,
          isOutgoing: outgoing,
          embedResolvers: this.host?.embedResolvers,
          plainText: this.host?.plainText,
        ),
        _ => null,
      },
      captionWidth: switch (markdown) {
        final md? => (context, maxWidth) => ChatMarkdownBody.widthOf(
          context,
          controller: selection,
          messageId: message.id,
          markdown: md,
          maxWidth: maxWidth,
          theme: MessageMarkdownTheme.bubbleOf(
            context,
            outgoing: outgoing,
            textStyle: textStyle,
          ),
          embedResolver: this.host?.embedResolvers.value,
        ),
        null => null,
      },
      gutter: MessageRowFrame.gutterOf(layout, outgoing: outgoing),
      capIn: (room) => MessageRowFrame.capIn(room, layout, outgoing: outgoing),
      header: switch (sender) {
        final name? when name.isNotEmpty => (place) => Text(
          name,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: _senderStyle(
            context,
            color: place == MediaHeaderPlace.beside
                ? tokens.media.foreground
                : tokens.senderColor(name),
          ),
        ),
        _ => null,
      },
      headerWidth: switch (sender) {
        final name? when name.isNotEmpty => (context) {
          final painter = TextPainter(
            text: TextSpan(text: name, style: _senderStyle(context)),
            textDirection: Directionality.of(context),
            textScaler: MediaQuery.textScalerOf(context),
            maxLines: 1,
          )..layout();
          final width = painter.width.ceilToDouble();
          painter.dispose();
          return width;
        },
        _ => null,
      },
    );
  }
}

/// Colored bubble chrome around the message body.
///
/// Uses [ChatMessageChangeTransition] so edits keep layout-final / paint-delta
/// morph: short lines keep time/status on the same visual row, an optional
/// sender [header] widens the bubble and trails meta, and width shrinks to the
/// header / text / meta cluster instead of always filling [maxWidth].
class _Bubble extends StatelessWidget {
  const _Bubble({
    required this.messageId,
    required this.sender,
    required this.content,
    required this.createdAt,
    required this.edited,
    required this.isOutgoing,
    required this.runLayout,
    required this.theme,
    required this.tokens,
    required this.plainText,
    this.markdown,
    this.selection,
    this.embedResolvers,
    this.onSenderTap,
    this.delivery,
    this.onRetry,
    this.errorBadge = const FailedBadgeStyle.android(),
    this.reactions,
    this.reactionsShown,
  });

  /// The row of the message's reaction chips, under its text; null for a
  /// message that cannot have any.
  final Widget? reactions;

  /// What the row shows: the bubble changes with it.
  final MessageReactions? reactionsShown;

  /// Stable id for body registration and selection.
  final int messageId;

  /// How a failed message looks: its badge goes beside the time only where
  /// the look puts it in the time.
  final FailedBadgeStyle errorBadge;

  /// What the time pill shows for the user's own message; null for
  /// another's.
  final DeliveryGlyph? delivery;

  /// Sends a failed message again: its error badge's retry action.
  final VoidCallback? onRetry;

  /// `null` suppresses the sender label — non-first messages in a run.
  final String? sender;

  /// Plain message body shown in the content slot (and morph identity).
  final String content;

  /// Host pre-parsed markdown; when null with [selection], falls back to plain [Text].
  final Markdown? markdown;

  /// Send timestamp; formatted by meta for the meta slot.
  final DateTime createdAt;

  /// When true, meta shows an “edited” label (`updatedAt != createdAt`).
  final bool edited;

  /// When true, right-column colors and a delivery tick in meta.
  final bool isOutgoing;

  /// Run position — drives [ChatBubbleMetrics] corner clustering.
  final MessageRunLayout runLayout;

  /// Layout + bubble chrome tokens from [ChatScrollTheme.messageOf].
  final ChatMessageThemeData theme;

  /// The colours and gaps the bubble is drawn with.
  final MessageTokens tokens;

  /// When set, content is [_RegisteredChatMdBody]; otherwise plain [Text].
  final ChatSelectionController? selection;

  /// Where the body's inline embeds come from; null shows every image as its
  /// alt text.
  final ValueListenable<InlineEmbedResolver>? embedResolvers;

  /// Shows the body as plain text while on; null never does.
  final ValueListenable<bool>? plainText;

  /// Optional tap callback for the sender name header.
  final void Function(String sender)? onSenderTap;

  @override
  Widget build(BuildContext context) {
    final colors = tokens.bubble(outgoing: isOutgoing);
    final radius = ChatBubbleMetrics.bubbleBorderRadius(
      theme: theme,
      outgoing: isOutgoing,
      run: runLayout,
    );
    final padding = ChatBubbleMetrics.bubbleContentPadding(theme: theme);
    final textStyle = colors.bodyStyle;
    final body = switch ((selection, markdown)) {
      (final controller?, final md?) => _RegisteredChatMdBody(
        selection: controller,
        messageId: messageId,
        markdown: md,
        textStyle: textStyle,
        isOutgoing: isOutgoing,
        embedResolvers: embedResolvers,
        plainText: plainText,
      ),
      _ => Text(content, style: textStyle),
    };
    // The style and scale the body's text lays out in: the markdown
    // theme's, or the ambient ones a plain text merges into.
    final (bodyStyle, bodyScaler) = switch (body) {
      _RegisteredChatMdBody() => switch (MessageMarkdownTheme.bubbleOf(
        context,
        outgoing: isOutgoing,
        textStyle: textStyle,
      )) {
        MarkdownThemeData(textStyle: final style, :final textScaler) => (
          style,
          textScaler,
        ),
      },
      _ => (
        DefaultTextStyle.of(context).style.merge(textStyle),
        MediaQuery.textScalerOf(context),
      ),
    };

    // [MessageRowFrame] caps the width.
    return switch (selection) {
      final controller? => ChatMessageSurfaceBounds(
        controller: controller,
        messageId: messageId,
        shape: RoundedRectangleBorder(borderRadius: radius),
        child: _bubbleChrome(
          context,
          colors: colors,
          radius: radius,
          padding: padding,
          body: body,
          bodyStyle: bodyStyle,
          bodyScaler: bodyScaler,
        ),
      ),
      null => _bubbleChrome(
        context,
        colors: colors,
        radius: radius,
        padding: padding,
        body: body,
        bodyStyle: bodyStyle,
        bodyScaler: bodyScaler,
      ),
    };
  }

  Widget _bubbleChrome(
    BuildContext context, {
    required MessageBubbleTokens colors,
    required BorderRadiusGeometry radius,
    required EdgeInsetsGeometry padding,
    required Widget body,
    required TextStyle bodyStyle,
    required TextScaler bodyScaler,
  }) => ChatMessageChangeTransition(
    contentIdentity: content,
    boundsIdentity: ReactionChips.animatesIn(context) ? reactionsShown : null,
    outgoing: isOutgoing,
    edited: edited,
    color: colors.fill,
    selectedColor: colors.selectedFill,
    borderRadius: radius,
    padding: padding,
    spacing: tokens.metaGap,
    boxShadow: tokens.bubbleShadow,
    header: switch (sender) {
      final name? when name.isNotEmpty => Padding(
        padding: EdgeInsets.only(bottom: tokens.senderGap),
        child: ChatTapHighlight(
          color: tokens.senderColor(name),
          onTap: switch (onSenderTap) {
            final c? => () => c(name),
            null => null,
          },
          child: Text(
            name,
            style: TextStyle(
              color: tokens.senderColor(name),
              fontWeight: FontWeight.w600,
              fontSize: 13,
              height: 1.15,
            ),
          ),
        ),
      ),
      _ => null,
    },
    // The text body stays mounted (and its selection with it) as chips come
    // and go.
    content: ReactionsBelow(
      message: ReactionMessageKind.text,
      body: body,
      chips: reactions,
    ),
    // The time is status chrome, not the message: a mouse click on it is
    // neither a toggle of the row nor a message tap.
    metaBuilder: (context, editedOpacity) {
      final time = ChatMessageTapBarrier(
        child: DeliveryMeta(
          createdAt: createdAt,
          color: colors.meta,
          delivery: delivery,
          edited: edited,
          editedOpacity: editedOpacity,
        ),
      );
      // The badge sits beside the time, outside the barrier: a click on it
      // is the badge's, and it opens the menu. The time stands on the
      // body's last line, with or without it.
      return MetaOnBodyLine(
        bodyStyle: bodyStyle,
        bodyScaler: bodyScaler,
        child: switch ((delivery, selection, onRetry, errorBadge.placement)) {
          (
            DeliveryGlyph.notSent,
            final selection?,
            final onRetry?,
            FailedBadgePlacement.time,
          ) =>
            FailedBadgeAfterTime(
              time: time,
              badge: FailedBadge(
                messageId: messageId,
                selection: selection,
                onRetry: onRetry,
                style: errorBadge,
              ),
            ),
          _ => time,
        },
      );
    },
  );
}

/// Registers host-supplied [markdown] with [selection] and mounts the body.
///
/// Does **not** parse — [Markdown.fromString] belongs at message ingest so
/// recycle / remount reuse the same AST instance.
class _RegisteredChatMdBody extends StatefulWidget {
  const _RegisteredChatMdBody({
    required this.selection,
    required this.messageId,
    required this.markdown,
    required this.textStyle,
    required this.isOutgoing,
    required this.plainText,
    this.embedResolvers,
  });

  final ChatSelectionController selection;
  final int messageId;
  final Markdown markdown;
  final TextStyle textStyle;
  final bool isOutgoing;
  final ValueListenable<InlineEmbedResolver>? embedResolvers;
  final ValueListenable<bool>? plainText;

  @override
  State<_RegisteredChatMdBody> createState() => _RegisteredChatMdBodyState();
}

class _RegisteredChatMdBodyState extends State<_RegisteredChatMdBody> {
  Object? _token;

  @override
  void initState() {
    super.initState();
    _put();
  }

  @override
  void didUpdateWidget(covariant _RegisteredChatMdBody oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!identical(oldWidget.selection, widget.selection) ||
        oldWidget.messageId != widget.messageId) {
      oldWidget.selection.removeBody(oldWidget.messageId, token: _token);
      _token = null;
      _put();
      return;
    }
    if (!identical(oldWidget.markdown, widget.markdown)) {
      _put();
    }
  }

  @override
  void dispose() {
    if (_token != null) {
      widget.selection.removeBody(widget.messageId, token: _token);
    }
    super.dispose();
  }

  void _put() {
    if (!ChatMarkdownBodyRegistration.allows(context)) {
      return;
    }
    _token = widget.selection.putBody(
      widget.messageId,
      widget.markdown,
      order: widget.messageId,
      token: _token,
    );
  }

  @override
  Widget build(BuildContext context) {
    final bubbleMarkdownTheme = MessageMarkdownTheme.bubbleOf(
      context,
      outgoing: widget.isOutgoing,
      textStyle: widget.textStyle,
    );

    Widget bodyWith(InlineEmbedResolver? resolver) => MarkdownTheme(
      data: bubbleMarkdownTheme,
      child: DefaultTextStyle.merge(
        style: widget.textStyle,
        // A document sent alone is its row laid out as a block; the body
        // stays registered above, so selecting and copying the message work
        // as for any other.
        child: switch ((
          resolver,
          DocumentMessageBody.of(widget.markdown.markdown),
        )) {
          (final resolver?, (:final id, :final alt)?) => DocumentRowView(
            resolver: resolver,
            id: id,
            alt: alt,
          ),
          _ => ChatMarkdownBody(
            controller: widget.selection,
            messageId: widget.messageId,
            markdown: widget.markdown,
            embedResolver: resolver,
          ),
        },
      ),
    );
    final resolvers = widget.embedResolvers;
    // Only a body that names a document waits for the documents: every row
    // would otherwise join and leave one shared notifier as it scrolls.
    final body =
        resolvers != null &&
            widget.markdown.markdown.contains(DocumentMessageBody.target)
        ? ValueListenableBuilder(
            valueListenable: resolvers,
            builder: (context, resolver, _) => bodyWith(resolver),
          )
        : bodyWith(resolvers?.value);
    // Without a switch nothing is listened to: every row would otherwise
    // join and leave one shared notifier as it scrolls.
    final plainText = widget.plainText;
    if (plainText == null) return body;
    return ValueListenableBuilder<bool>(
      valueListenable: plainText,
      builder: (context, plain, _) => plain
          ? Text(widget.markdown.markdown, style: widget.textStyle)
          : body,
    );
  }
}

// --- Shimmer placeholder --------------------------------------------------

/// Placeholder shown for a message whose chunk is still loading. Mirrors the
/// real bubble layout — avatar circle + bubble silhouette — so the chat
/// doesn't jump when data lands.
class MessageSkeleton extends StatelessWidget {
  /// Placeholder silhouette matching [MessageBubble] layout dimensions.
  const MessageSkeleton({super.key});

  @override
  Widget build(BuildContext context) {
    final layout = _layoutOf(context);
    final tokens = MessageTokensScope.of(context).placeholder;
    return LayoutBuilder(
      builder: (context, constraints) => Align(
        alignment: layout.columnAlignment(
          viewportWidth: constraints.maxWidth,
          outgoing: false,
        ),
        child: ConstrainedBox(
          constraints: BoxConstraints(
            maxWidth: layout.columnWidth(constraints.maxWidth),
          ),
          child: Padding(
            // Placeholders use a slightly roomier vertical rhythm than live
            // bubbles (`runGap: 2`) so stacked shimmers remain easy to scan
            // while loading.
            padding: layout.padding.copyWith(top: 6, bottom: 2),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: <Widget>[
                DecoratedBox(
                  decoration: BoxDecoration(
                    color: tokens.skeleton,
                    shape: BoxShape.circle,
                  ),
                  child: SizedBox(
                    width: layout.avatarSize,
                    height: layout.avatarSize,
                  ),
                ),
                SizedBox(width: layout.avatarGap),
                DecoratedBox(
                  decoration: BoxDecoration(
                    color: tokens.skeleton,
                    borderRadius: BorderRadius.circular(tokens.skeletonRadius)
                        .copyWith(
                          topLeft: Radius.circular(tokens.skeletonPinnedRadius),
                        ),
                  ),
                  child: const SizedBox(width: 240, height: 52),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

// --- Chunk-error tile -----------------------------------------------------

/// Failure tile shown in place of an entire chunk whose fetch errored. One
/// per chunk (not 64 per-message slots), tapping "Retry" cancels the
/// running backoff and re-fetches the chunk immediately.
class ChunkErrorTile extends StatelessWidget {
  /// One tile covering the id range `[firstId, lastId]` for a failed chunk.
  const ChunkErrorTile({
    required this.firstId,
    required this.lastId,
    required this.onRetry,
    this.attempt = 0,
    super.key,
  });

  /// First message id in the failed chunk (inclusive).
  final int firstId;

  /// Last message id in the failed chunk (inclusive).
  final int lastId;

  /// Failed fetch attempts since the last success — shown when greater than 1.
  final int attempt;

  /// Cancels backoff and immediately re-fetches the chunk.
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final label = attempt > 1
        ? l10n.messagesFailedAgain(firstId, lastId, attempt)
        : l10n.messagesFailed(firstId, lastId);
    final layout = _layoutOf(context);
    final tokens = MessageTokensScope.of(context).placeholder;
    return LayoutBuilder(
      builder: (context, constraints) => Align(
        alignment: Alignment.center,
        child: ConstrainedBox(
          constraints: BoxConstraints(
            maxWidth: layout.columnWidth(constraints.maxWidth),
          ),
          child: Padding(
            padding: EdgeInsets.fromLTRB(
              layout.padding.left,
              8,
              layout.padding.right,
              8,
            ),
            child: DecoratedBox(
              decoration: BoxDecoration(
                color: tokens.errorFill,
                border: Border.all(color: tokens.errorBorder),
                borderRadius: BorderRadius.circular(tokens.errorRadius),
              ),
              child: Padding(
                padding: tokens.errorPadding,
                child: Row(
                  children: <Widget>[
                    Icon(
                      Icons.error_outline_rounded,
                      size: 20,
                      color: tokens.errorAccent,
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        label,
                        style: TextStyle(color: tokens.errorText, fontSize: 13),
                      ),
                    ),
                    AppTextButton(
                      onPressed: onRetry,
                      color: tokens.errorAccent,
                      density: VisualDensity.compact,
                      label: l10n.actionRetry,
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

// --- Empty state ----------------------------------------------------------

/// Full-viewport empty state. Shown when the data source reports
/// [ChatDataSource.isEmpty] — the conversation has no messages.
class ChatEmptyState extends StatelessWidget {
  /// Centered copy shown when [ChatDataSource.isEmpty] is true.
  const ChatEmptyState({super.key});

  @override
  Widget build(BuildContext context) {
    final tokens = MessageTokensScope.of(context).placeholder;
    return Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          Icon(Icons.forum_outlined, size: 48, color: tokens.emptyIcon),
          const SizedBox(height: 12),
          Text(
            context.l10n.messagesEmptyTitle,
            style: TextStyle(
              color: tokens.emptyTitle,
              fontSize: 16,
              fontWeight: FontWeight.w500,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            context.l10n.messagesEmptyHint,
            style: TextStyle(color: tokens.emptyHint, fontSize: 13),
          ),
        ],
      ),
    );
  }
}

// --- Initial loading skeleton --------------------------------------------

/// Full-viewport skeleton shown before the first chunk lands. A stack of
/// shimmer bubbles standing in for the message list, plus a small spinner —
/// fills the viewport so the user sees layout structure immediately instead
/// of waiting on a blank screen.
class ChatSkeleton extends StatelessWidget {
  /// Shimmer stack shown while [ChatDataSource.isInitialLoading] is true.
  const ChatSkeleton({super.key});

  @override
  Widget build(BuildContext context) => Column(
    children: <Widget>[
      const SizedBox(height: 24),
      const MessageSkeleton(),
      const MessageSkeleton(),
      const MessageSkeleton(),
      const MessageSkeleton(),
      const SizedBox(height: 24),
      SizedBox(
        width: 22,
        height: 22,
        child: CircularProgressIndicator(
          strokeWidth: 2,
          valueColor: AlwaysStoppedAnimation<Color>(
            MessageTokensScope.of(context).placeholder.spinner,
          ),
        ),
      ),
      const SizedBox(height: 32),
    ],
  );
}
