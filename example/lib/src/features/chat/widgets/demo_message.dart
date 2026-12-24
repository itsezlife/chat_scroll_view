import 'dart:async';

import 'package:chat_scroll_view/chat_scroll_view.dart';
import 'package:chat_scroll_view_example/src/common/constant/demo_config.dart';
import 'package:chat_scroll_view_example/src/common/models/chat_message.dart';
import 'package:chat_scroll_view_example/src/common/scroll_lab.dart';
import 'package:chat_scroll_view_example/src/features/chat/outbox/demo_delivery.dart';
import 'package:chat_scroll_view_example/src/features/chat/outbox/demo_outbox.dart';
import 'package:chat_scroll_view_example/src/features/chat/outbox/demo_status_motion.dart';
import 'package:chat_scroll_view_example/src/features/chat/utils/chat_body_host.dart';
import 'package:chat_scroll_view_example/src/features/chat/utils/chat_media_host.dart';
import 'package:chat_scroll_view_example/src/features/chat/utils/document_embed.dart';
import 'package:chat_scroll_view_example/src/features/chat/utils/large_emoji_policy.dart';
import 'package:chat_scroll_view_example/src/features/chat/widgets/demo_emoji_message.dart';
import 'package:chat_scroll_view_example/src/features/chat/widgets/demo_error_badge.dart';
import 'package:chat_scroll_view_example/src/features/chat/widgets/demo_markdown_theme.dart';
import 'package:chat_scroll_view_example/src/features/chat/widgets/demo_media_bubble.dart';
import 'package:chat_scroll_view_example/src/features/chat/widgets/demo_message_meta.dart';
import 'package:chat_scroll_view_example/src/features/chat/widgets/demo_row_appearance.dart';
import 'package:chat_scroll_view_example/src/features/chat/widgets/emoji_message/emoji_chrome.dart'
    show EmojiSendState;
import 'package:chat_scroll_view_example/src/features/chat/widgets/emoji_message/emoji_row_hover.dart';
import 'package:chat_scroll_view_example/src/features/chat/widgets/message_reactions.dart';
import 'package:chat_scroll_view_example/src/features/chat/widgets/message_row_frame.dart';
import 'package:chat_ui/chat_ui.dart' show ReactionChips, ReactionsBelow;
import 'package:chrome_foundation/chrome_foundation.dart' show ChromeTypography;
import 'package:content_assets/content_assets.dart';
import 'package:content_model/content_model.dart'
    show EmojiOnly, MessageReactions;
import 'package:flutter/material.dart';
import 'package:flutter_md/flutter_md.dart';

/// Builds a demo message widget for the widget-based [ChatScrollView].
///
/// Returns a shimmer placeholder while [message] is `null` (chunk loading),
/// and a [DemoMessageBubble] once the message has been fetched.
///
/// The bubble uses [ChatMessageChangeTransition] for text + time/status packing
/// and edit morph — the same host API apps should wire inside their own
/// `messageBuilder`.
///
/// For run-grouped rendering (avatar on the **last** message, sender name on
/// the **first**) use [MessageRunLayout] from the viewport — see
/// `widget_chat_screen.dart`.
///
/// When [selection] is set, the body registers with [ChatSelectionController]
/// and mounts [MarkdownWidget] with engine-owned markdown text selection.
/// [host] connects the bodies to the chat screen's asset cache: with it the
/// markdown body paints inline embeds and an emoji-only message gets
/// [DemoEmojiMessage]; without it every image shows its alt text.
Widget buildDemoMessage(
  BuildContext context,
  int id,
  IChatMessage? message,
  ChatMessageStatus status,
  MessageRunLayout runLayout, {
  ChatSelectionController? selection,
  ChatBodyHost? host,
  DemoOutboxChat? outbox,
  void Function(String sender)? onAvatarTap,
  void Function(String sender)? onSenderTap,
}) {
  if (message == null) return const DemoShimmerBubble();
  return DemoMessageBubble(
    message: message,
    runLayout: runLayout,
    selection: selection,
    host: host,
    outbox: outbox,
    onAvatarTap: onAvatarTap,
    onSenderTap: onSenderTap,
  );
}

ChatMessageThemeData _layoutOf(BuildContext context) =>
    ChatScrollTheme.messageOf(context);

/// Senders treated as "team members" — right-aligned, distinct bubble color.
/// In a real chat this would be "is the current user" — the team list just
/// gives the demo two visually-distinct columns to compare.
const Set<String> _teamMembers = {
  'Hixie',
  'justinmc',
  'jonahwilliams',
  'chunhtai',
  'tvolkert',
  'goderbauer',
  'zanderso',
  'liyuqian',
  'aam',
  'gspencergoog',
  'mit-mit',
  'xster',
  'AlexV525',
  'maheshj01',
  'darshankawar',
  'gaaclarke',
  'knopp',
  'mraleph',
  'jmagman',
  'danagbemava-nc',
  'huycozy',
  'slightfoot',
  'guidezpl',
  'pedromassango',
  'abarth',
  'gnprice',
  'cbracken',
  'exaby73',
  'loic-sharma',
  'nt4f04uNd',
  'jason-simmons',
  'ColdPaleLight',
};

bool _isOutgoing(String sender) => _teamMembers.contains(sender);

/// Whether a message from [sender] is drawn as outgoing.
bool isDemoOutgoing(String sender) => _isOutgoing(sender);

/// The body text style of an outgoing or incoming bubble.
TextStyle demoBubbleTextStyle({required bool outgoing}) => TextStyle(
  color: outgoing ? _kOutgoingText : _kIncomingText,
  fontSize: 15,
  height: 1.35,
);

/// The markdown theme of an outgoing or incoming bubble body under
/// [context]: one instance per app theme, side and text style, as the
/// engine keeps a body's laid-out text only while its theme is the same
/// instance.
MarkdownThemeData demoBubbleMarkdownTheme(
  BuildContext context, {
  required bool outgoing,
  TextStyle? textStyle,
}) {
  final style = textStyle ?? demoBubbleTextStyle(outgoing: outgoing);
  final base = MarkdownTheme.maybeOf(context) ?? demoDarkMarkdownTheme(context);
  return (_bubbleThemes[base] ??= {})[(outgoing, style)] ??= base.copyWith(
    textStyle: style,
    // On the outgoing bubble the blue of a link would vanish.
    linkColor: outgoing ? const Color(0xFFBBDEFB) : null,
    mentionColor: outgoing ? const Color(0xFFBBDEFB) : null,
  );
}

const List<Color> _senderColors = <Color>[
  Color(0xFF42A5F5),
  Color(0xFF66BB6A),
  Color(0xFFEF5350),
  Color(0xFFAB47BC),
  Color(0xFFFF7043),
  Color(0xFF26C6DA),
  Color(0xFFFFCA28),
  Color(0xFFEC407A),
  Color(0xFF8D6E63),
  Color(0xFF78909C),
];

Color _colorForSender(String sender) =>
    _senderColors[sender.hashCode.abs() % _senderColors.length];

// --- Palette --------------------------------------------------------------

const Color _kOutgoingBg = Color(0xFF0B81F6);
const Color _kOutgoingSelectedBg = Color(0xFF1D68B2);
const Color _kIncomingBg = Color(0xFF2A2A2C);
const Color _kIncomingSelectedBg = Color(0xFF2B5278);
const Color _kOutgoingText = Color(0xFFFFFFFF);
const Color _kIncomingText = Color(0xFFE6E7EB);
const Color _kShimmer = Color(0xFF2C2C2E);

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
class DemoMessageBubble extends StatelessWidget {
  /// Renders [message] as an incoming or outgoing bubble row.
  const DemoMessageBubble({
    required this.message,
    this.runLayout = const MessageRunLayout(
      isFirstInSenderRun: true,
      isLastInSenderRun: true,
    ),
    this.selection,
    this.host,
    this.outbox,
    this.onAvatarTap,
    this.onSenderTap,
    this.registersMedia = true,
    super.key,
  });

  /// The chat's outbox binding, which says what the time pill of the
  /// user's own message shows ([DemoOutboxChat.deliveryOf]); without one an
  /// own message shows two checks.
  final DemoOutboxChat? outbox;

  /// Message to display — drives sender alignment and bubble styling.
  final IChatMessage message;

  /// Sender-run position from the viewport — do not recompute from neighbors.
  final MessageRunLayout runLayout;

  /// Optional engine selection controller for markdown text selection and inline hits.
  final ChatSelectionController? selection;

  /// The chat screen's seams to the asset cache and its emoji decisions; null
  /// shows no embed and no emoji-only body.
  final ChatBodyHost? host;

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
  Widget build(BuildContext context) => MessageReactionsBuilder(
    message: message,
    outbox: outbox,
    builder: _content,
  );

  Widget _content(BuildContext context, MessageReactions reactions) {
    // The pill of the user's own message follows its status, which may
    // change while the row stays as it is; a fresh one appears as its
    // platform does.
    if (outbox case final outbox? when _isOutgoing(message.sender)) {
      return DemoOutgoingRowAppearance(
        outbox: outbox,
        messageId: message.id,
        child: ListenableBuilder(
          listenable: outbox.deliveryChanges,
          builder: (context, _) =>
              _build(context, reactions, outbox.deliveryOf(message.id)),
        ),
      );
    }
    return _build(
      context,
      reactions,
      _isOutgoing(message.sender) ? DemoDelivery.read : null,
    );
  }

  Widget _build(
    BuildContext context,
    MessageReactions reactions,
    DemoDelivery? delivery,
  ) {
    final host = this.host;
    // Only a message whose text is emoji-only follows the setting, live.
    if (host != null && selection != null && message.emojiOnly != null) {
      return ValueListenableBuilder<LargeEmojiPolicy>(
        valueListenable: host.policy,
        builder: (context, policy, _) {
          // The family carries the user's cap on enlarged emoji (desktop's).
          final platform = policy.family();
          final emojiOnly = policy.emojiOnlyOf(message, platform: platform);
          if (emojiOnly == null) {
            return _row(context, reactions, delivery: delivery);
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
                delivery: delivery,
              ),
            ),
          );
        },
      );
    }
    return _row(context, reactions, delivery: delivery);
  }

  Widget _row(
    BuildContext context,
    MessageReactions reactions, {
    EmojiOnly? emojiOnly,
    bool hovered = false,
    DemoDelivery? delivery,
  }) {
    final content = message.text ?? 'Message #${message.id}';
    // Prefer the host pre-parsed AST — parsing belongs at ingest, not mount.
    final markdown = message.markdownBody;
    final outgoing = _isOutgoing(message.sender);
    final layout = _layoutOf(context);
    final isFirstInRun = runLayout.isFirstInSenderRun;
    final isLastInRun = runLayout.isLastInSenderRun;

    final edited = message.updatedAt != message.createdAt;
    final errorBadge = DemoErrorBadgeStyle.of(context);
    final onRetry = switch (outbox) {
      final outbox? => () => unawaited(outbox.retryAt(message.id)),
      null => null,
    };
    final chips = switch (host) {
      // Mounted with none too: the first chip appears, the last one leaves.
      final host? when emojiOnly == null => DemoReactionChips(
        messageId: message.id,
        reactions: reactions,
        message: ReactionMessageKind.text,
        own: outgoing,
        host: host,
        outbox: outbox,
        selection: selection,
      ),
      _ => null,
    };
    final bubble = switch ((emojiOnly, selection, host)) {
      (null, final controller?, ChatBodyHost(media: final media?))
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
          delivery: delivery,
          errorBadge: errorBadge,
          reactions: reactions,
        ),
      (final emoji?, final controller?, final host?) => DemoEmojiMessage(
        messageId: message.id,
        emojiOnly: emoji,
        selection: controller,
        host: host,
        createdAt: message.createdAt,
        isOutgoing: outgoing,
        edited: edited,
        hovered: hovered,
        reactions: reactions,
        outbox: outbox,
        // The same mark as a bubble's, drawn on the pill.
        sendState: switch (delivery) {
          DemoDelivery.sending => EmojiSendState.sending,
          DemoDelivery.sent => EmojiSendState.sent,
          DemoDelivery.read => EmojiSendState.read,
          DemoDelivery.notSent => EmojiSendState.error,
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
        selection: selection,
        embedResolver: host?.embedResolver,
        onSenderTap: onSenderTap,
        delivery: delivery,
        onRetry: onRetry,
        errorBadge: errorBadge,
        reactions: chips,
        reactionsShown: reactions,
      ),
    };
    // A media bubble places its own badge (the media answers its hits);
    // a text bubble's badge goes beside it here where the look says so.
    final placed = switch ((
      bubble,
      delivery,
      selection,
      onRetry,
      errorBadge.placement,
    )) {
      (
        _Bubble(),
        DemoDelivery.notSent,
        final selection?,
        final onRetry?,
        DemoErrorBadgePlacement.besideBubble,
      ) =>
        DemoErrorBadgeBeside(
          bubble: bubble,
          badge: DemoErrorBadge(
            messageId: message.id,
            selection: selection,
            onRetry: onRetry,
            style: errorBadge,
          ),
        ),
      (_Bubble(), _, _, _, _) =>
        host?.quickReaction(id: message.id, own: outgoing, bubble: bubble) ??
            bubble,
      _ => bubble,
    };
    return MessageRowFrame(
      theme: layout,
      outgoing: outgoing,
      runLayout: runLayout,
      bubble: DemoOutgoingRowAppearance.bubble(context, placed),
      avatar: !outgoing && isLastInRun
          ? MessageAvatar(
              sender: message.sender,
              size: layout.avatarSize,
              color: _colorForSender(message.sender),
              onTap: switch (onAvatarTap) {
                final tap? => () => tap(message.sender),
                null => null,
              },
            )
          : null,
    );
  }
}

extension on DemoMessageBubble {
  // A message with media or a link preview: its items, card, caption,
  // header and time in one media bubble.
  Widget _mediaBubble(
    BuildContext context, {
    required ChatMediaHost host,
    required ChatSelectionController selection,
    required Markdown? markdown,
    required bool outgoing,
    required String? sender,
    required bool edited,
    required ChatMessageThemeData layout,
    required DemoDelivery? delivery,
    required DemoErrorBadgeStyle errorBadge,
    required MessageReactions reactions,
  }) {
    final textStyle = demoBubbleTextStyle(outgoing: outgoing);
    final body = markdown?.markdown ?? '';
    return DemoMediaBubble(
      messageId: message.id,
      items: message.media,
      payload: switch (message) {
        UserChatMessage(:final payload) => payload,
        _ => const {},
      },
      body: body,
      host: host,
      createdAt: message.createdAt,
      edited: edited,
      isOutgoing: outgoing,
      color: outgoing ? _kOutgoingBg : _kIncomingBg,
      metaColor: outgoing
          ? _kOutgoingText.withValues(alpha: 0.78)
          : _kIncomingText.withValues(alpha: 0.55),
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
      delivery: delivery,
      errorBadge: errorBadge,
      hasReactions: !reactions.isEmpty,
      quickReaction: switch (this.host) {
        final host? => (bubble) => host.quickReaction(
          id: message.id,
          own: outgoing,
          bubble: bubble,
        ),
        null => null,
      },
      reactionsBuilder: switch (this.host) {
        final host? =>
          (
            kind, {
            time,
            padding = EdgeInsetsDirectional.zero,
            resizes = false,
          }) => DemoReactionChips(
            messageId: message.id,
            reactions: reactions,
            message: kind,
            own: outgoing,
            time: time,
            padding: padding,
            resizes: resizes,
            host: host,
            outbox: outbox,
            selection: this.selection,
          ),
        _ => null,
      },
      onRetry: switch (outbox) {
        final outbox? => () => unawaited(outbox.retryAt(message.id)),
        null => null,
      },
      caption: switch (markdown) {
        final md? when body.trim().isNotEmpty => _RegisteredChatMdBody(
          selection: selection,
          messageId: message.id,
          markdown: md,
          textStyle: textStyle,
          isOutgoing: outgoing,
          embedResolver: this.host?.embedResolver,
        ),
        _ => null,
      },
      header: switch (sender) {
        final name? when name.isNotEmpty => Text(
          name,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: ChromeTypography.of(context).copyWith(
            color: _colorForSender(name),
            fontWeight: FontWeight.w600,
            fontSize: 13,
            height: 1.15,
          ),
        ),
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
    this.markdown,
    this.selection,
    this.embedResolver,
    this.onSenderTap,
    this.delivery,
    this.onRetry,
    this.errorBadge = const DemoErrorBadgeStyle.android(),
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
  final DemoErrorBadgeStyle errorBadge;

  /// What the time pill shows for the user's own message; null for
  /// another's.
  final DemoDelivery? delivery;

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

  /// When true, meta shows an “edited” label (demo: `updatedAt != createdAt`).
  final bool edited;

  /// When true, right-column colors and a delivery tick in meta.
  final bool isOutgoing;

  /// Run position — drives [ChatBubbleMetrics] corner clustering.
  final MessageRunLayout runLayout;

  /// Layout + bubble chrome tokens from [ChatScrollTheme.messageOf].
  final ChatMessageThemeData theme;

  /// When set, content is [_RegisteredChatMdBody]; otherwise plain [Text].
  final ChatSelectionController? selection;

  /// Where the body's inline embeds come from; null shows every image as its
  /// alt text.
  final InlineEmbedResolver? embedResolver;

  /// Optional tap callback for the sender name header.
  final void Function(String sender)? onSenderTap;

  @override
  Widget build(BuildContext context) {
    final bg = isOutgoing ? _kOutgoingBg : _kIncomingBg;
    final metaColor = isOutgoing
        ? _kOutgoingText.withValues(alpha: 0.78)
        : _kIncomingText.withValues(alpha: 0.55);
    final radius = ChatBubbleMetrics.bubbleBorderRadius(
      theme: theme,
      outgoing: isOutgoing,
      run: runLayout,
    );
    final padding = ChatBubbleMetrics.bubbleContentPadding(theme: theme);
    final textStyle = demoBubbleTextStyle(outgoing: isOutgoing);
    final body = switch ((selection, markdown)) {
      (final controller?, final md?) => _RegisteredChatMdBody(
        selection: controller,
        messageId: messageId,
        markdown: md,
        textStyle: textStyle,
        isOutgoing: isOutgoing,
        embedResolver: embedResolver,
      ),
      _ => Text(content, style: textStyle),
    };
    // The style and scale the body's text lays out in: the markdown
    // theme's, or the ambient ones a plain text merges into.
    final (bodyStyle, bodyScaler) = switch (body) {
      _RegisteredChatMdBody() => switch (demoBubbleMarkdownTheme(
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
          bg: bg,
          metaColor: metaColor,
          radius: radius,
          padding: padding,
          body: body,
          bodyStyle: bodyStyle,
          bodyScaler: bodyScaler,
        ),
      ),
      null => _bubbleChrome(
        context,
        bg: bg,
        metaColor: metaColor,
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
    required Color bg,
    required Color metaColor,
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
    color: bg,
    selectedColor: isOutgoing ? _kOutgoingSelectedBg : _kIncomingSelectedBg,
    borderRadius: radius,
    padding: padding,
    spacing: 8,
    boxShadow: const <BoxShadow>[
      BoxShadow(color: Color(0x33000000), blurRadius: 4, offset: Offset(0, 1)),
    ],
    header: switch (sender) {
      final name? when name.isNotEmpty => Padding(
        padding: const EdgeInsets.only(bottom: 3),
        child: ChatTapHighlight(
          color: _colorForSender(name),
          onTap: switch (onSenderTap) {
            final c? => () => c(name),
            null => null,
          },
          child: Text(
            name,
            style: TextStyle(
              color: _colorForSender(name),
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
        child: DemoDeliveryMeta(
          createdAt: createdAt,
          color: metaColor,
          delivery: delivery,
          edited: edited,
          editedOpacity: editedOpacity,
        ),
      );
      // The badge sits beside the time, outside the barrier: a click on it
      // is the badge's, and it opens the menu. The time stands on the
      // body's last line, with or without it.
      return DemoMetaOnBodyLine(
        bodyStyle: bodyStyle,
        bodyScaler: bodyScaler,
        child: switch ((delivery, selection, onRetry, errorBadge.placement)) {
          (
            DemoDelivery.notSent,
            final selection?,
            final onRetry?,
            DemoErrorBadgePlacement.time,
          ) =>
            DemoErrorBadgeAfterTime(
              time: time,
              badge: DemoErrorBadge(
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
    this.embedResolver,
  });

  final ChatSelectionController selection;
  final int messageId;
  final Markdown markdown;
  final TextStyle textStyle;
  final bool isOutgoing;
  final InlineEmbedResolver? embedResolver;

  @override
  State<_RegisteredChatMdBody> createState() => _RegisteredChatMdBodyState();
}

/// The bubble themes over each app theme, one per side and text style: the
/// engine keeps a body's laid-out text only while its theme is the same
/// instance, and a theme made per build laid every rebuilt or returning
/// bubble out again.
final Expando<Map<(bool, TextStyle), MarkdownThemeData>> _bubbleThemes =
    Expando<Map<(bool, TextStyle), MarkdownThemeData>>('demo bubble themes');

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
    final bubbleMarkdownTheme = demoBubbleMarkdownTheme(
      context,
      outgoing: widget.isOutgoing,
      textStyle: widget.textStyle,
    );

    final body = MarkdownTheme(
      data: bubbleMarkdownTheme,
      child: DefaultTextStyle.merge(
        style: widget.textStyle,
        // A document sent alone is its row laid out as a block; the body
        // stays registered above, so selecting and copying the message work
        // as for any other.
        child: switch ((
          widget.embedResolver,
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
            embedResolver: widget.embedResolver,
          ),
        },
      ),
    );
    // Only a lab build listens for its plain-text switch: every row would
    // otherwise join and leave one shared notifier as it scrolls.
    if (!DemoConfig.scrollLab) return body;
    return ValueListenableBuilder<bool>(
      valueListenable: ScrollLab.plainText,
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
class DemoShimmerBubble extends StatelessWidget {
  /// Placeholder silhouette matching [DemoMessageBubble] layout dimensions.
  const DemoShimmerBubble({super.key});

  @override
  Widget build(BuildContext context) {
    final layout = _layoutOf(context);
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
                  decoration: const BoxDecoration(
                    color: _kShimmer,
                    shape: BoxShape.circle,
                  ),
                  child: SizedBox(
                    width: layout.avatarSize,
                    height: layout.avatarSize,
                  ),
                ),
                SizedBox(width: layout.avatarGap),
                const DecoratedBox(
                  decoration: BoxDecoration(
                    color: _kShimmer,
                    borderRadius: BorderRadius.only(
                      topLeft: Radius.circular(4),
                      topRight: Radius.circular(16),
                      bottomLeft: Radius.circular(16),
                      bottomRight: Radius.circular(16),
                    ),
                  ),
                  child: SizedBox(width: 240, height: 52),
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
class DemoChunkErrorTile extends StatelessWidget {
  /// One tile covering the id range `[firstId, lastId]` for a failed chunk.
  const DemoChunkErrorTile({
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
    final label = attempt > 1
        ? 'Failed to load messages $firstId–$lastId (attempt $attempt)'
        : 'Failed to load messages $firstId–$lastId';
    final layout = _layoutOf(context);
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
                color: const Color(0xFF3A2A2A),
                border: Border.all(color: const Color(0xFF6B3A3A)),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Padding(
                padding: const EdgeInsets.fromLTRB(16, 12, 12, 12),
                child: Row(
                  children: <Widget>[
                    const Icon(
                      Icons.error_outline_rounded,
                      size: 20,
                      color: Color(0xFFE57373),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        label,
                        style: const TextStyle(
                          color: Color(0xFFE6E7EB),
                          fontSize: 13,
                        ),
                      ),
                    ),
                    TextButton(
                      onPressed: onRetry,
                      style: TextButton.styleFrom(
                        foregroundColor: const Color(0xFFE57373),
                        visualDensity: VisualDensity.compact,
                      ),
                      child: const Text('Retry'),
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
class DemoEmptyState extends StatelessWidget {
  /// Centered copy shown when [ChatDataSource.isEmpty] is true.
  const DemoEmptyState({super.key});

  @override
  Widget build(BuildContext context) => const Center(
    child: Column(
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        Icon(Icons.forum_outlined, size: 48, color: Color(0xFF6E7280)),
        SizedBox(height: 12),
        Text(
          'No messages yet',
          style: TextStyle(
            color: Color(0xFFE6E7EB),
            fontSize: 16,
            fontWeight: FontWeight.w500,
          ),
        ),
        SizedBox(height: 4),
        Text(
          'Start the conversation below.',
          style: TextStyle(color: Color(0xFF8E94A2), fontSize: 13),
        ),
      ],
    ),
  );
}

// --- Initial loading skeleton --------------------------------------------

/// Full-viewport skeleton shown before the first chunk lands. A stack of
/// shimmer bubbles standing in for the message list, plus a small spinner —
/// fills the viewport so the user sees layout structure immediately instead
/// of waiting on a blank screen.
class DemoInitialSkeleton extends StatelessWidget {
  /// Shimmer stack shown while [ChatDataSource.isInitialLoading] is true.
  const DemoInitialSkeleton({super.key});

  @override
  Widget build(BuildContext context) => const Column(
    children: <Widget>[
      SizedBox(height: 24),
      DemoShimmerBubble(),
      DemoShimmerBubble(),
      DemoShimmerBubble(),
      DemoShimmerBubble(),
      SizedBox(height: 24),
      SizedBox(
        width: 22,
        height: 22,
        child: CircularProgressIndicator(
          strokeWidth: 2,
          valueColor: AlwaysStoppedAnimation<Color>(Color(0xFF8E94A2)),
        ),
      ),
      SizedBox(height: 32),
    ],
  );
}
