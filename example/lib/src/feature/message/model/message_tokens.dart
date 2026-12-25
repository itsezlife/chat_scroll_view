import 'dart:ui' show Brightness, lerpDouble;

import 'package:chrome_foundation/chrome_foundation.dart' show ChromePalette;
import 'package:flutter/foundation.dart' show immutable, listEquals;
import 'package:flutter/painting.dart';
import 'package:flutter_md/highlight.dart' show CodeHighlightTheme;
import 'package:flutter_md/highlight/themes.dart' show HighlightThemes;
import 'package:message_media/message_media.dart' show MessageMediaPlatform;

// --- The group --------------------------------------------------------------

/// The **message tokens**: every colour a message row draws with, and the
/// radii and gaps of the parts that are the rows' own.
///
/// A chrome token group of the host: [light] and [dark] are two values of one
/// shape, [MessageTokens.fromPalette] picks the one that suits a palette, and
/// rows read the group once per build through `MessageTokensScope.of`. A host
/// restyles the rows by passing its own value to a `MessageTokensScope`.
///
/// Not here, because they already have an owner: the bubble's corner radii, its
/// content padding and the column's insets are the viewport theme's
/// (`ChatMessageThemeData`), and the per-platform geometry of the time pill and
/// the failed badge stays beside the widget that draws it.
@immutable
final class MessageTokens {
  /// A group with every value given.
  const MessageTokens({
    required this.incoming,
    required this.outgoing,
    required this.bubbleShadow,
    required this.senderGap,
    required this.metaGap,
    required this.senders,
    required this.onAvatar,
    required this.media,
    required this.failed,
    required this.servicePill,
    required this.emoji,
    required this.unread,
    required this.markdown,
    required this.placeholder,
  });

  /// The group that suits [palette]: [light] or [dark] by its brightness.
  ///
  /// A bubble's colours are the chat's own, not roles of the chrome, so the
  /// palette's other roles do not change them; the one exception is a mention
  /// ([MessageMarkdownTokens.mention]), which follows the palette's accent.
  factory MessageTokens.fromPalette(ChromePalette palette) =>
      switch (palette.brightness) {
        Brightness.light => light,
        Brightness.dark => dark,
      };

  /// Bubbles on a light chat.
  static const MessageTokens light = MessageTokens(
    incoming: MessageBubbleTokens.incomingLight,
    outgoing: MessageBubbleTokens.outgoingBlue,
    bubbleShadow: _bubbleShadow,
    senderGap: 3,
    metaGap: 8,
    senders: _senders,
    onAvatar: Color(0xFFFFFFFF),
    media: MessageMediaTokens.standard,
    failed: FailedBadgeTokens.light,
    servicePill: ServicePillTokens.standard,
    emoji: EmojiServiceTokens.standard,
    unread: UnreadSeparatorTokens.light,
    markdown: MessageMarkdownTokens.light,
    placeholder: MessagePlaceholderTokens.light,
  );

  /// Bubbles on a dark chat.
  static const MessageTokens dark = MessageTokens(
    incoming: MessageBubbleTokens.incomingDark,
    outgoing: MessageBubbleTokens.outgoingBlue,
    bubbleShadow: _bubbleShadow,
    senderGap: 3,
    metaGap: 8,
    senders: _senders,
    onAvatar: Color(0xFFFFFFFF),
    media: MessageMediaTokens.standard,
    failed: FailedBadgeTokens.dark,
    servicePill: ServicePillTokens.standard,
    emoji: EmojiServiceTokens.standard,
    unread: UnreadSeparatorTokens.dark,
    markdown: MessageMarkdownTokens.dark,
    placeholder: MessagePlaceholderTokens.dark,
  );

  /// The ink of an embed in a body that gives it no text colour.
  static const Color untintedInk = Color(0xFFFFFFFF);

  static const List<BoxShadow> _bubbleShadow = [
    BoxShadow(color: Color(0x33000000), blurRadius: 4, offset: Offset(0, 1)),
  ];
  static const List<Color> _senders = [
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

  /// Another's bubble.
  final MessageBubbleTokens incoming;

  /// The user's own bubble.
  final MessageBubbleTokens outgoing;

  /// The shadow under a bubble, whatever its side.
  final List<BoxShadow> bubbleShadow;

  /// From the sender's name to the body under it.
  final double senderGap;

  /// From the end of the last line to the time beside it.
  final double metaGap;

  /// The colours a sender's name and avatar pick from, by the name's hash.
  final List<Color> senders;

  /// The initial on a sender's avatar.
  final Color onAvatar;

  /// What is drawn over media.
  final MessageMediaTokens media;

  /// A failed message's badge.
  final FailedBadgeTokens failed;

  /// The day pill between and over messages.
  final ServicePillTokens servicePill;

  /// The service pill, headers and reactions of a message without a bubble.
  final EmojiServiceTokens emoji;

  /// The unread bar.
  final UnreadSeparatorTokens unread;

  /// The markdown body.
  final MessageMarkdownTokens markdown;

  /// What stands where messages are not: loading, failed, none.
  final MessagePlaceholderTokens placeholder;

  /// The bubble of a message by its side.
  MessageBubbleTokens bubble({required bool outgoing}) =>
      outgoing ? this.outgoing : incoming;

  /// The colour of [sender]'s name and avatar.
  Color senderColor(String sender) =>
      senders[sender.hashCode.abs() % senders.length];

  /// A copy with the named values replaced.
  MessageTokens copyWith({
    MessageBubbleTokens? incoming,
    MessageBubbleTokens? outgoing,
    List<BoxShadow>? bubbleShadow,
    double? senderGap,
    double? metaGap,
    List<Color>? senders,
    Color? onAvatar,
    MessageMediaTokens? media,
    FailedBadgeTokens? failed,
    ServicePillTokens? servicePill,
    EmojiServiceTokens? emoji,
    UnreadSeparatorTokens? unread,
    MessageMarkdownTokens? markdown,
    MessagePlaceholderTokens? placeholder,
  }) => MessageTokens(
    incoming: incoming ?? this.incoming,
    outgoing: outgoing ?? this.outgoing,
    bubbleShadow: bubbleShadow ?? this.bubbleShadow,
    senderGap: senderGap ?? this.senderGap,
    metaGap: metaGap ?? this.metaGap,
    senders: senders ?? this.senders,
    onAvatar: onAvatar ?? this.onAvatar,
    media: media ?? this.media,
    failed: failed ?? this.failed,
    servicePill: servicePill ?? this.servicePill,
    emoji: emoji ?? this.emoji,
    unread: unread ?? this.unread,
    markdown: markdown ?? this.markdown,
    placeholder: placeholder ?? this.placeholder,
  );

  /// Interpolates every value between [a] and [b]; one with nothing
  /// between switches at the middle.
  // Flutter's `T.lerp(a, b, t)` shape; a constructor cannot take two sources.
  // ignore: prefer_constructors_over_static_methods
  static MessageTokens lerp(MessageTokens a, MessageTokens b, double t) =>
      MessageTokens(
        incoming: MessageBubbleTokens.lerp(a.incoming, b.incoming, t),
        outgoing: MessageBubbleTokens.lerp(a.outgoing, b.outgoing, t),
        bubbleShadow: BoxShadow.lerpList(a.bubbleShadow, b.bubbleShadow, t)!,
        senderGap: lerpDouble(a.senderGap, b.senderGap, t)!,
        metaGap: lerpDouble(a.metaGap, b.metaGap, t)!,
        senders: t < 0.5 ? a.senders : b.senders,
        onAvatar: Color.lerp(a.onAvatar, b.onAvatar, t)!,
        media: MessageMediaTokens.lerp(a.media, b.media, t),
        failed: FailedBadgeTokens.lerp(a.failed, b.failed, t),
        servicePill: ServicePillTokens.lerp(a.servicePill, b.servicePill, t),
        emoji: EmojiServiceTokens.lerp(a.emoji, b.emoji, t),
        unread: UnreadSeparatorTokens.lerp(a.unread, b.unread, t),
        markdown: MessageMarkdownTokens.lerp(a.markdown, b.markdown, t),
        placeholder: MessagePlaceholderTokens.lerp(
          a.placeholder,
          b.placeholder,
          t,
        ),
      );

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is MessageTokens &&
          incoming == other.incoming &&
          outgoing == other.outgoing &&
          listEquals(bubbleShadow, other.bubbleShadow) &&
          senderGap == other.senderGap &&
          metaGap == other.metaGap &&
          listEquals(senders, other.senders) &&
          onAvatar == other.onAvatar &&
          media == other.media &&
          failed == other.failed &&
          servicePill == other.servicePill &&
          emoji == other.emoji &&
          unread == other.unread &&
          markdown == other.markdown &&
          placeholder == other.placeholder;

  @override
  int get hashCode => Object.hash(
    incoming,
    outgoing,
    Object.hashAll(bubbleShadow),
    senderGap,
    metaGap,
    Object.hashAll(senders),
    onAvatar,
    media,
    failed,
    servicePill,
    emoji,
    unread,
    markdown,
    placeholder,
  );
}

// --- Bubble -----------------------------------------------------------------

/// The colours of one side's bubble.
@immutable
final class MessageBubbleTokens {
  /// A group with every value given.
  const MessageBubbleTokens({
    required this.fill,
    required this.selectedFill,
    required this.text,
    required this.meta,
    required this.accent,
    this.link,
    this.mention,
  });

  /// Another's bubble on a light chat.
  static const MessageBubbleTokens incomingLight = MessageBubbleTokens(
    fill: Color(0xFFFFFFFF),
    selectedFill: Color(0xFFD5E8F7),
    text: Color(0xFF000000),
    meta: Color(0x8C000000),
    accent: Color(0xFF2874B0),
  );

  /// Another's bubble on a dark chat.
  static const MessageBubbleTokens incomingDark = MessageBubbleTokens(
    fill: Color(0xFF2A2A2C),
    selectedFill: Color(0xFF2B5278),
    text: Color(0xFFE6E7EB),
    // The text at 0.55 (0x8C rounds it).
    meta: Color.from(
      alpha: 0.55,
      red: 0xE6 / 0xFF,
      green: 0xE7 / 0xFF,
      blue: 0xEB / 0xFF,
    ),
    accent: Color(0xFF64B5F6),
  );

  /// The user's own bubble, on either chat.
  static const MessageBubbleTokens outgoingBlue = MessageBubbleTokens(
    fill: Color(0xFF0B81F6),
    selectedFill: Color(0xFF1D68B2),
    text: Color(0xFFFFFFFF),
    // The text at 0.78.
    meta: Color.from(alpha: 0.78, red: 1, green: 1, blue: 1),
    accent: Color(0xFFFFFFFF),
    // On this fill the blue of a link would vanish.
    link: Color(0xFFBBDEFB),
    mention: Color(0xFFBBDEFB),
  );

  /// The bubble.
  final Color fill;

  /// The bubble of a selected message.
  final Color selectedFill;

  /// The body text.
  final Color text;

  /// The time and the delivery mark beside text.
  final Color meta;

  /// The accent of a link preview card in the bubble.
  final Color accent;

  /// Links in the body; null takes [MessageMarkdownTokens.link].
  final Color? link;

  /// Mentions in the body; null takes [MessageMarkdownTokens.mention].
  final Color? mention;

  /// The style of the body's text.
  TextStyle get bodyStyle => TextStyle(color: text, fontSize: 15, height: 1.35);

  /// A copy with the named values replaced.
  MessageBubbleTokens copyWith({
    Color? fill,
    Color? selectedFill,
    Color? text,
    Color? meta,
    Color? accent,
    Color? link,
    Color? mention,
  }) => MessageBubbleTokens(
    fill: fill ?? this.fill,
    selectedFill: selectedFill ?? this.selectedFill,
    text: text ?? this.text,
    meta: meta ?? this.meta,
    accent: accent ?? this.accent,
    link: link ?? this.link,
    mention: mention ?? this.mention,
  );

  /// Interpolates every value between [a] and [b]; one with nothing
  /// between switches at the middle.
  // Flutter's `T.lerp(a, b, t)` shape; a constructor cannot take two sources.
  // ignore: prefer_constructors_over_static_methods
  static MessageBubbleTokens lerp(
    MessageBubbleTokens a,
    MessageBubbleTokens b,
    double t,
  ) => MessageBubbleTokens(
    fill: Color.lerp(a.fill, b.fill, t)!,
    selectedFill: Color.lerp(a.selectedFill, b.selectedFill, t)!,
    text: Color.lerp(a.text, b.text, t)!,
    meta: Color.lerp(a.meta, b.meta, t)!,
    accent: Color.lerp(a.accent, b.accent, t)!,
    link: t < 0.5 ? a.link : b.link,
    mention: t < 0.5 ? a.mention : b.mention,
  );

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is MessageBubbleTokens &&
          fill == other.fill &&
          selectedFill == other.selectedFill &&
          text == other.text &&
          meta == other.meta &&
          accent == other.accent &&
          link == other.link &&
          mention == other.mention;

  @override
  int get hashCode =>
      Object.hash(fill, selectedFill, text, meta, accent, link, mention);
}

// --- Over media -------------------------------------------------------------

/// One colour per platform family, where a part's colour differs by it.
@immutable
final class PlatformColors {
  /// A group with every value given.
  const PlatformColors({
    required this.android,
    required this.ios,
    required this.desktop,
  });

  /// Android's.
  final Color android;

  /// iOS's.
  final Color ios;

  /// The desktop's.
  final Color desktop;

  /// The colour of [family].
  Color of(MessageMediaPlatform family) => switch (family) {
    MessageMediaPlatform.android => android,
    MessageMediaPlatform.ios => ios,
    MessageMediaPlatform.desktop => desktop,
  };

  /// A copy with the named values replaced.
  PlatformColors copyWith({Color? android, Color? ios, Color? desktop}) =>
      PlatformColors(
        android: android ?? this.android,
        ios: ios ?? this.ios,
        desktop: desktop ?? this.desktop,
      );

  /// Interpolates every value between [a] and [b].
  // Flutter's `T.lerp(a, b, t)` shape; a constructor cannot take two sources.
  // ignore: prefer_constructors_over_static_methods
  static PlatformColors lerp(PlatformColors a, PlatformColors b, double t) =>
      PlatformColors(
        android: Color.lerp(a.android, b.android, t)!,
        ios: Color.lerp(a.ios, b.ios, t)!,
        desktop: Color.lerp(a.desktop, b.desktop, t)!,
      );

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is PlatformColors &&
          android == other.android &&
          ios == other.ios &&
          desktop == other.desktop;

  @override
  int get hashCode => Object.hash(android, ios, desktop);
}

/// The colours of what is drawn over media: the time pill and the GIF label.
@immutable
final class MessageMediaTokens {
  /// A group with every value given.
  const MessageMediaTokens({
    required this.timePill,
    required this.gifBadge,
    required this.foreground,
  });

  /// White on black, on either chat: it lies over the media, not the chat.
  static const MessageMediaTokens standard = MessageMediaTokens(
    timePill: PlatformColors(
      android: Color(0x3D000000),
      ios: Color(0x4D000000),
      desktop: Color(0x54000000),
    ),
    gifBadge: Color(0x54000000),
    foreground: Color(0xFFFFFFFF),
  );

  /// The fill of the time pill.
  final PlatformColors timePill;

  /// The fill of the GIF label.
  final Color gifBadge;

  /// Text and marks on either.
  final Color foreground;

  /// A copy with the named values replaced.
  MessageMediaTokens copyWith({
    PlatformColors? timePill,
    Color? gifBadge,
    Color? foreground,
  }) => MessageMediaTokens(
    timePill: timePill ?? this.timePill,
    gifBadge: gifBadge ?? this.gifBadge,
    foreground: foreground ?? this.foreground,
  );

  /// Interpolates every value between [a] and [b].
  // Flutter's `T.lerp(a, b, t)` shape; a constructor cannot take two sources.
  // ignore: prefer_constructors_over_static_methods
  static MessageMediaTokens lerp(
    MessageMediaTokens a,
    MessageMediaTokens b,
    double t,
  ) => MessageMediaTokens(
    timePill: PlatformColors.lerp(a.timePill, b.timePill, t),
    gifBadge: Color.lerp(a.gifBadge, b.gifBadge, t)!,
    foreground: Color.lerp(a.foreground, b.foreground, t)!,
  );

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is MessageMediaTokens &&
          timePill == other.timePill &&
          gifBadge == other.gifBadge &&
          foreground == other.foreground;

  @override
  int get hashCode => Object.hash(timePill, gifBadge, foreground);
}

/// The colours of a failed message's badge.
@immutable
final class FailedBadgeTokens {
  /// A group with every value given.
  const FailedBadgeTokens({required this.fill, required this.mark});

  /// On a light chat.
  static const FailedBadgeTokens light = FailedBadgeTokens(
    fill: PlatformColors(
      android: Color(0xFFDB3535),
      ios: Color(0xFFFF3B30),
      desktop: Color(0xFFE53935),
    ),
    mark: Color(0xFFFFFFFF),
  );

  /// On a dark chat: iOS has a red of its own there.
  static const FailedBadgeTokens dark = FailedBadgeTokens(
    fill: PlatformColors(
      android: Color(0xFFDB3535),
      ios: Color(0xFFEB5545),
      desktop: Color(0xFFE53935),
    ),
    mark: Color(0xFFFFFFFF),
  );

  /// The badge.
  final PlatformColors fill;

  /// The mark on it.
  final Color mark;

  /// A copy with the named values replaced.
  FailedBadgeTokens copyWith({PlatformColors? fill, Color? mark}) =>
      FailedBadgeTokens(fill: fill ?? this.fill, mark: mark ?? this.mark);

  /// Interpolates every value between [a] and [b].
  // Flutter's `T.lerp(a, b, t)` shape; a constructor cannot take two sources.
  // ignore: prefer_constructors_over_static_methods
  static FailedBadgeTokens lerp(
    FailedBadgeTokens a,
    FailedBadgeTokens b,
    double t,
  ) => FailedBadgeTokens(
    fill: PlatformColors.lerp(a.fill, b.fill, t),
    mark: Color.lerp(a.mark, b.mark, t)!,
  );

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is FailedBadgeTokens && fill == other.fill && mark == other.mark;

  @override
  int get hashCode => Object.hash(fill, mark);
}

// --- Service ----------------------------------------------------------------

/// The day pill: inline over the first message of a day, and floating.
@immutable
final class ServicePillTokens {
  /// A group with every value given.
  const ServicePillTokens({
    required this.fill,
    required this.text,
    required this.radius,
    required this.padding,
    required this.margin,
  });

  /// A dark translucent pill, on either chat.
  static const ServicePillTokens standard = ServicePillTokens(
    fill: Color(0xE0202124),
    text: Color(0xFFE6E6E6),
    radius: 14,
    padding: EdgeInsets.symmetric(horizontal: 14, vertical: 6),
    margin: EdgeInsets.symmetric(vertical: 8),
  );

  /// The pill.
  final Color fill;

  /// Its label.
  final Color text;

  /// Its corners.
  final double radius;

  /// Around the label.
  final EdgeInsets padding;

  /// Around the pill.
  final EdgeInsets margin;

  /// A copy with the named values replaced.
  ServicePillTokens copyWith({
    Color? fill,
    Color? text,
    double? radius,
    EdgeInsets? padding,
    EdgeInsets? margin,
  }) => ServicePillTokens(
    fill: fill ?? this.fill,
    text: text ?? this.text,
    radius: radius ?? this.radius,
    padding: padding ?? this.padding,
    margin: margin ?? this.margin,
  );

  /// Interpolates every value between [a] and [b].
  // Flutter's `T.lerp(a, b, t)` shape; a constructor cannot take two sources.
  // ignore: prefer_constructors_over_static_methods
  static ServicePillTokens lerp(
    ServicePillTokens a,
    ServicePillTokens b,
    double t,
  ) => ServicePillTokens(
    fill: Color.lerp(a.fill, b.fill, t)!,
    text: Color.lerp(a.text, b.text, t)!,
    radius: lerpDouble(a.radius, b.radius, t)!,
    padding: EdgeInsets.lerp(a.padding, b.padding, t)!,
    margin: EdgeInsets.lerp(a.margin, b.margin, t)!,
  );

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is ServicePillTokens &&
          fill == other.fill &&
          text == other.text &&
          radius == other.radius &&
          padding == other.padding &&
          margin == other.margin;

  @override
  int get hashCode => Object.hash(fill, text, radius, padding, margin);
}

/// The colours an emoji-only message's service parts are made of: its time
/// pill, headers and reactions, drawn over the chat itself.
///
/// `EmojiServiceColors` derives the fills from these and the chat's wallpaper.
@immutable
final class EmojiServiceTokens {
  /// A group with every value given.
  const EmojiServiceTokens({
    required this.wallpaper,
    required this.iosOverWallpaper,
    required this.iosNoWallpaper,
    required this.text,
    required this.onChosen,
    required this.failed,
    required this.onFailed,
  });

  /// White over fills of the wallpaper, on either chat.
  static const EmojiServiceTokens standard = EmojiServiceTokens(
    // The tint of a built-in neutral wallpaper.
    wallpaper: Color(0xFF748391),
    iosOverWallpaper: Color(0x33000000),
    iosNoWallpaper: Color(0x73748391),
    text: Color(0xFFFFFFFF),
    onChosen: Color(0xFF3E6D8F),
    failed: Color(0xFFDB3535),
    onFailed: Color(0xFFFFFFFF),
  );

  /// The wallpaper colour a chat without one is taken to have.
  final Color wallpaper;

  /// iOS's fill over a wallpaper the host gives.
  final Color iosOverWallpaper;

  /// iOS's fill with no wallpaper.
  final Color iosNoWallpaper;

  /// Text and marks on the fills.
  final Color text;

  /// The count of a reaction the user chose, on a chip of [text].
  final Color onChosen;

  /// The failed message's square in the pill.
  final Color failed;

  /// The mark on [failed].
  final Color onFailed;

  /// A copy with the named values replaced.
  EmojiServiceTokens copyWith({
    Color? wallpaper,
    Color? iosOverWallpaper,
    Color? iosNoWallpaper,
    Color? text,
    Color? onChosen,
    Color? failed,
    Color? onFailed,
  }) => EmojiServiceTokens(
    wallpaper: wallpaper ?? this.wallpaper,
    iosOverWallpaper: iosOverWallpaper ?? this.iosOverWallpaper,
    iosNoWallpaper: iosNoWallpaper ?? this.iosNoWallpaper,
    text: text ?? this.text,
    onChosen: onChosen ?? this.onChosen,
    failed: failed ?? this.failed,
    onFailed: onFailed ?? this.onFailed,
  );

  /// Interpolates every value between [a] and [b].
  // Flutter's `T.lerp(a, b, t)` shape; a constructor cannot take two sources.
  // ignore: prefer_constructors_over_static_methods
  static EmojiServiceTokens lerp(
    EmojiServiceTokens a,
    EmojiServiceTokens b,
    double t,
  ) => EmojiServiceTokens(
    wallpaper: Color.lerp(a.wallpaper, b.wallpaper, t)!,
    iosOverWallpaper: Color.lerp(a.iosOverWallpaper, b.iosOverWallpaper, t)!,
    iosNoWallpaper: Color.lerp(a.iosNoWallpaper, b.iosNoWallpaper, t)!,
    text: Color.lerp(a.text, b.text, t)!,
    onChosen: Color.lerp(a.onChosen, b.onChosen, t)!,
    failed: Color.lerp(a.failed, b.failed, t)!,
    onFailed: Color.lerp(a.onFailed, b.onFailed, t)!,
  );

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is EmojiServiceTokens &&
          wallpaper == other.wallpaper &&
          iosOverWallpaper == other.iosOverWallpaper &&
          iosNoWallpaper == other.iosNoWallpaper &&
          text == other.text &&
          onChosen == other.onChosen &&
          failed == other.failed &&
          onFailed == other.onFailed;

  @override
  int get hashCode => Object.hash(
    wallpaper,
    iosOverWallpaper,
    iosNoWallpaper,
    text,
    onChosen,
    failed,
    onFailed,
  );
}

/// The colours of the unread bar.
///
/// The bar is tinted, not filled: its fill and the shade line along its bottom
/// are [strip] and [shade] multiplied by [tint], so it stays slightly
/// translucent over the wallpaper.
@immutable
final class UnreadSeparatorTokens {
  /// A group with every value given.
  const UnreadSeparatorTokens({
    required this.tint,
    required this.text,
    required this.arrow,
    required this.strip,
    required this.shade,
  });

  /// On a light chat.
  static const UnreadSeparatorTokens light = UnreadSeparatorTokens(
    tint: Color(0xFFFFFFFF),
    text: Color(0xFF5695CC),
    arrow: Color(0xFFA2B5C7),
    strip: Color(0xF5FFFFFF),
    shade: Color(0x140C202C),
  );

  /// On a dark chat.
  static const UnreadSeparatorTokens dark = UnreadSeparatorTokens(
    tint: Color(0xFF212122),
    text: Color(0xDAFFFFFF),
    arrow: Color(0xFF6D6D6F),
    strip: Color(0xF5FFFFFF),
    shade: Color(0x140C202C),
  );

  /// The tint of the bar.
  final Color tint;

  /// The label.
  final Color text;

  /// The arrow.
  final Color arrow;

  /// The untinted fill: white at 245/255.
  final Color strip;

  /// The untinted shade line, at 20/255.
  final Color shade;

  /// The painted fill of the bar.
  Color get stripFill => _multiply(strip, tint);

  /// The painted shade line.
  Color get shadeFill => _multiply(shade, tint);

  // Every channel of [source], alpha included, by [tint]'s.
  static Color _multiply(Color source, Color tint) => Color.from(
    alpha: source.a * tint.a,
    red: source.r * tint.r,
    green: source.g * tint.g,
    blue: source.b * tint.b,
  );

  /// A copy with the named values replaced.
  UnreadSeparatorTokens copyWith({
    Color? tint,
    Color? text,
    Color? arrow,
    Color? strip,
    Color? shade,
  }) => UnreadSeparatorTokens(
    tint: tint ?? this.tint,
    text: text ?? this.text,
    arrow: arrow ?? this.arrow,
    strip: strip ?? this.strip,
    shade: shade ?? this.shade,
  );

  /// Interpolates every value between [a] and [b].
  // Flutter's `T.lerp(a, b, t)` shape; a constructor cannot take two sources.
  // ignore: prefer_constructors_over_static_methods
  static UnreadSeparatorTokens lerp(
    UnreadSeparatorTokens a,
    UnreadSeparatorTokens b,
    double t,
  ) => UnreadSeparatorTokens(
    tint: Color.lerp(a.tint, b.tint, t)!,
    text: Color.lerp(a.text, b.text, t)!,
    arrow: Color.lerp(a.arrow, b.arrow, t)!,
    strip: Color.lerp(a.strip, b.strip, t)!,
    shade: Color.lerp(a.shade, b.shade, t)!,
  );

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is UnreadSeparatorTokens &&
          tint == other.tint &&
          text == other.text &&
          arrow == other.arrow &&
          strip == other.strip &&
          shade == other.shade;

  @override
  int get hashCode => Object.hash(tint, text, arrow, strip, shade);
}

// --- Body -------------------------------------------------------------------

/// The colours of a markdown body: what its text does not give.
@immutable
final class MessageMarkdownTokens {
  /// A group with every value given.
  const MessageMarkdownTokens({
    required this.surface,
    required this.highlight,
    required this.monospace,
    required this.divider,
    required this.link,
    required this.note,
    required this.tip,
    required this.important,
    required this.warning,
    required this.caution,
    required this.syntax,
    this.mention,
  });

  /// On a light chat.
  static const MessageMarkdownTokens light = MessageMarkdownTokens(
    surface: Color(0xFFF0F2F5),
    highlight: Color(0x40FF5722),
    monospace: Color(0x00000000),
    divider: Color(0x24000000),
    link: Color(0xFF2874B0),
    note: Color(0xFF0969DA),
    tip: Color(0xFF1A7F37),
    important: Color(0xFF8250DF),
    warning: Color(0xFF9A6700),
    caution: Color(0xFFCF222E),
    syntax: HighlightThemes.githubLight,
  );

  /// On a dark chat.
  static const MessageMarkdownTokens dark = MessageMarkdownTokens(
    surface: Color(0xFF1E1E22),
    highlight: Color(0x40FF5722),
    monospace: Color(0x00000000),
    divider: Color(0x24FFFFFF),
    link: Color(0xFF58A6FF),
    note: Color(0xFF2F81F7),
    tip: Color(0xFF3FB950),
    important: Color(0xFFA371F7),
    warning: Color(0xFFD29922),
    caution: Color(0xFFF85149),
    syntax: HighlightThemes.githubDark,
  );

  /// Behind a code block, a table head and the like.
  final Color surface;

  /// Behind marked text.
  final Color highlight;

  /// Behind inline code.
  final Color monospace;

  /// Rules and table lines.
  final Color divider;

  /// Links.
  final Color link;

  /// The accent of a "note" alert.
  final Color note;

  /// The accent of a "tip" alert.
  final Color tip;

  /// The accent of a "important" alert.
  final Color important;

  /// The accent of a "warning" alert.
  final Color warning;

  /// The accent of a "caution" alert.
  final Color caution;

  /// The colours of code.
  final CodeHighlightTheme syntax;

  /// Mentions and hashtags; null follows the chrome palette's accent.
  final Color? mention;

  /// A copy with the named values replaced.
  MessageMarkdownTokens copyWith({
    Color? surface,
    Color? highlight,
    Color? monospace,
    Color? divider,
    Color? link,
    Color? note,
    Color? tip,
    Color? important,
    Color? warning,
    Color? caution,
    CodeHighlightTheme? syntax,
    Color? mention,
  }) => MessageMarkdownTokens(
    surface: surface ?? this.surface,
    highlight: highlight ?? this.highlight,
    monospace: monospace ?? this.monospace,
    divider: divider ?? this.divider,
    link: link ?? this.link,
    note: note ?? this.note,
    tip: tip ?? this.tip,
    important: important ?? this.important,
    warning: warning ?? this.warning,
    caution: caution ?? this.caution,
    syntax: syntax ?? this.syntax,
    mention: mention ?? this.mention,
  );

  /// Interpolates every value between [a] and [b]; one with nothing
  /// between switches at the middle.
  // Flutter's `T.lerp(a, b, t)` shape; a constructor cannot take two sources.
  // ignore: prefer_constructors_over_static_methods
  static MessageMarkdownTokens lerp(
    MessageMarkdownTokens a,
    MessageMarkdownTokens b,
    double t,
  ) => MessageMarkdownTokens(
    surface: Color.lerp(a.surface, b.surface, t)!,
    highlight: Color.lerp(a.highlight, b.highlight, t)!,
    monospace: Color.lerp(a.monospace, b.monospace, t)!,
    divider: Color.lerp(a.divider, b.divider, t)!,
    link: Color.lerp(a.link, b.link, t)!,
    note: Color.lerp(a.note, b.note, t)!,
    tip: Color.lerp(a.tip, b.tip, t)!,
    important: Color.lerp(a.important, b.important, t)!,
    warning: Color.lerp(a.warning, b.warning, t)!,
    caution: Color.lerp(a.caution, b.caution, t)!,
    syntax: t < 0.5 ? a.syntax : b.syntax,
    mention: t < 0.5 ? a.mention : b.mention,
  );

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is MessageMarkdownTokens &&
          surface == other.surface &&
          highlight == other.highlight &&
          monospace == other.monospace &&
          divider == other.divider &&
          link == other.link &&
          note == other.note &&
          tip == other.tip &&
          important == other.important &&
          warning == other.warning &&
          caution == other.caution &&
          syntax == other.syntax &&
          mention == other.mention;

  @override
  int get hashCode => Object.hash(
    surface,
    highlight,
    monospace,
    divider,
    link,
    note,
    tip,
    important,
    warning,
    caution,
    syntax,
    mention,
  );
}

// --- No messages ------------------------------------------------------------

/// What stands where messages are not: the skeleton of a loading row, the tile
/// of a chunk that failed to load, and the empty chat.
@immutable
final class MessagePlaceholderTokens {
  /// A group with every value given.
  const MessagePlaceholderTokens({
    required this.skeleton,
    required this.skeletonRadius,
    required this.skeletonPinnedRadius,
    required this.spinner,
    required this.errorFill,
    required this.errorBorder,
    required this.errorText,
    required this.errorAccent,
    required this.errorRadius,
    required this.errorPadding,
    required this.emptyIcon,
    required this.emptyTitle,
    required this.emptyHint,
  });

  /// On a light chat.
  static const MessagePlaceholderTokens light = MessagePlaceholderTokens(
    skeleton: Color(0xFFE8EAED),
    skeletonRadius: 16,
    skeletonPinnedRadius: 4,
    spinner: Color(0xFF5F666D),
    errorFill: Color(0xFFFDECEA),
    errorBorder: Color(0xFFF1B9B5),
    errorText: Color(0xFF000000),
    errorAccent: Color(0xFFC62828),
    errorRadius: 12,
    errorPadding: EdgeInsets.fromLTRB(16, 12, 12, 12),
    emptyIcon: Color(0xFF7A8189),
    emptyTitle: Color(0xFF000000),
    emptyHint: Color(0xFF5F666D),
  );

  /// On a dark chat.
  static const MessagePlaceholderTokens dark = MessagePlaceholderTokens(
    skeleton: Color(0xFF2C2C2E),
    skeletonRadius: 16,
    skeletonPinnedRadius: 4,
    spinner: Color(0xFF8E94A2),
    errorFill: Color(0xFF3A2A2A),
    errorBorder: Color(0xFF6B3A3A),
    errorText: Color(0xFFE6E7EB),
    errorAccent: Color(0xFFE57373),
    errorRadius: 12,
    errorPadding: EdgeInsets.fromLTRB(16, 12, 12, 12),
    emptyIcon: Color(0xFF6E7280),
    emptyTitle: Color(0xFFE6E7EB),
    emptyHint: Color(0xFF8E94A2),
  );

  /// The skeleton avatar and bubble.
  final Color skeleton;

  /// The skeleton bubble's corners.
  final double skeletonRadius;

  /// Its corner on the sender's side.
  final double skeletonPinnedRadius;

  /// The spinner under the first skeletons.
  final Color spinner;

  /// The failed tile.
  final Color errorFill;

  /// Its outline.
  final Color errorBorder;

  /// Its message.
  final Color errorText;

  /// Its icon and its retry button.
  final Color errorAccent;

  /// Its corners.
  final double errorRadius;

  /// Its padding.
  final EdgeInsets errorPadding;

  /// The empty chat's icon.
  final Color emptyIcon;

  /// Its title.
  final Color emptyTitle;

  /// The line under the title.
  final Color emptyHint;

  /// A copy with the named values replaced.
  MessagePlaceholderTokens copyWith({
    Color? skeleton,
    double? skeletonRadius,
    double? skeletonPinnedRadius,
    Color? spinner,
    Color? errorFill,
    Color? errorBorder,
    Color? errorText,
    Color? errorAccent,
    double? errorRadius,
    EdgeInsets? errorPadding,
    Color? emptyIcon,
    Color? emptyTitle,
    Color? emptyHint,
  }) => MessagePlaceholderTokens(
    skeleton: skeleton ?? this.skeleton,
    skeletonRadius: skeletonRadius ?? this.skeletonRadius,
    skeletonPinnedRadius: skeletonPinnedRadius ?? this.skeletonPinnedRadius,
    spinner: spinner ?? this.spinner,
    errorFill: errorFill ?? this.errorFill,
    errorBorder: errorBorder ?? this.errorBorder,
    errorText: errorText ?? this.errorText,
    errorAccent: errorAccent ?? this.errorAccent,
    errorRadius: errorRadius ?? this.errorRadius,
    errorPadding: errorPadding ?? this.errorPadding,
    emptyIcon: emptyIcon ?? this.emptyIcon,
    emptyTitle: emptyTitle ?? this.emptyTitle,
    emptyHint: emptyHint ?? this.emptyHint,
  );

  /// Interpolates every value between [a] and [b].
  // Flutter's `T.lerp(a, b, t)` shape; a constructor cannot take two sources.
  // ignore: prefer_constructors_over_static_methods
  static MessagePlaceholderTokens lerp(
    MessagePlaceholderTokens a,
    MessagePlaceholderTokens b,
    double t,
  ) => MessagePlaceholderTokens(
    skeleton: Color.lerp(a.skeleton, b.skeleton, t)!,
    skeletonRadius: lerpDouble(a.skeletonRadius, b.skeletonRadius, t)!,
    skeletonPinnedRadius: lerpDouble(
      a.skeletonPinnedRadius,
      b.skeletonPinnedRadius,
      t,
    )!,
    spinner: Color.lerp(a.spinner, b.spinner, t)!,
    errorFill: Color.lerp(a.errorFill, b.errorFill, t)!,
    errorBorder: Color.lerp(a.errorBorder, b.errorBorder, t)!,
    errorText: Color.lerp(a.errorText, b.errorText, t)!,
    errorAccent: Color.lerp(a.errorAccent, b.errorAccent, t)!,
    errorRadius: lerpDouble(a.errorRadius, b.errorRadius, t)!,
    errorPadding: EdgeInsets.lerp(a.errorPadding, b.errorPadding, t)!,
    emptyIcon: Color.lerp(a.emptyIcon, b.emptyIcon, t)!,
    emptyTitle: Color.lerp(a.emptyTitle, b.emptyTitle, t)!,
    emptyHint: Color.lerp(a.emptyHint, b.emptyHint, t)!,
  );

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is MessagePlaceholderTokens &&
          skeleton == other.skeleton &&
          skeletonRadius == other.skeletonRadius &&
          skeletonPinnedRadius == other.skeletonPinnedRadius &&
          spinner == other.spinner &&
          errorFill == other.errorFill &&
          errorBorder == other.errorBorder &&
          errorText == other.errorText &&
          errorAccent == other.errorAccent &&
          errorRadius == other.errorRadius &&
          errorPadding == other.errorPadding &&
          emptyIcon == other.emptyIcon &&
          emptyTitle == other.emptyTitle &&
          emptyHint == other.emptyHint;

  @override
  int get hashCode => Object.hash(
    skeleton,
    skeletonRadius,
    skeletonPinnedRadius,
    spinner,
    errorFill,
    errorBorder,
    errorText,
    errorAccent,
    errorRadius,
    errorPadding,
    emptyIcon,
    emptyTitle,
    emptyHint,
  );
}
