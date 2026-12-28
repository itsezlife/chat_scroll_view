import 'dart:ui' show Color;

import 'package:chrome_foundation/src/palette/chrome_palette.dart';
import 'package:meta/meta.dart';

/// Colours of the **chat list**: its rows (title, preview, date, delivery
/// marks), their badges, the avatar placeholders, and presence (a send
/// action's words and indicator, the online dot).
///
/// The row's geometry and typography belong to the chat list's cell style,
/// not to this group.
@immutable
final class ChatListTokens {
  /// A token group with every colour given. [avatarTops] and
  /// [avatarBottoms] are the placeholder gradients, one pair per index; a
  /// chat takes the pair its id hashes to.
  ChatListTokens({
    required this.background,
    required this.title,
    required this.preview,
    required this.senderPrefix,
    required this.mediaText,
    required this.draft,
    required this.date,
    required this.dateCounted,
    required this.dateCountedMuted,
    required this.badge,
    required this.badgeMuted,
    required this.onBadge,
    required this.mutedIcon,
    required this.pinnedIcon,
    required this.sentCheck,
    required this.sendingClock,
    required this.failed,
    required this.separator,
    required this.pressed,
    required List<Color> avatarTops,
    required List<Color> avatarBottoms,
    required this.onAvatar,
    required this.archiveAvatar,
    this.savedAvatarTop = defaultSavedAvatarTop,
    this.savedAvatarBottom = defaultSavedAvatarBottom,
    this.selectedCheck = defaultSelectedCheck,
    this.onSelectedCheck = const Color(0xFFFFFFFF),
    this.activity = defaultActivity,
    this.onlineDot = defaultOnlineDot,
    this.archiveAvatarHidden = defaultArchiveAvatarHidden,
    this.archivePull = defaultArchivePull,
    this.archivePullArmed = defaultArchivePullArmed,
    Color? dropTarget,
    Color? onlineRing,
    this.reaction = defaultReaction,
    Color? reactionMuted,
    this.swipe = defaultSwipe,
    this.swipeReveal = defaultSwipeReveal,
    this.swipeDelete = defaultSwipeDelete,
    this.onSwipe = const Color(0xFFFFFFFF),
    this.tabActive = defaultTabActive,
    this.tabInactive = defaultTabInactive,
    this.onTabCounter = const Color(0xFFFFFFFF),
    Color? tabLine,
    this.tabPressed = defaultTabPressed,
  }) : tabLine = tabLine ?? tabActive,
       onlineRing = onlineRing ?? background,
       dropTarget = dropTarget ?? pressed,
       reactionMuted = reactionMuted ?? badgeMuted,
       avatarTops = List.unmodifiable(avatarTops),
       avatarBottoms = List.unmodifiable(avatarBottoms) {
    if (avatarTops.isEmpty || avatarTops.length != avatarBottoms.length) {
      throw ArgumentError.value(
        avatarBottoms.length,
        'avatarBottoms',
        'must be as many as avatarTops (${avatarTops.length}), at least one',
      );
    }
  }

  /// The default group: [android] on the light palette, the rest derived
  /// from [palette]'s roles.
  factory ChatListTokens.fromPalette(ChromePalette palette) =>
      palette == const ChromePalette.light()
      ? android
      : ChatListTokens(
          background: palette.surface,
          title: palette.onSurface,
          preview: palette.onSurfaceMuted,
          senderPrefix: palette.accent,
          mediaText: palette.accent,
          draft: palette.destructive,
          date: palette.onSurfaceMuted,
          dateCounted: palette.accent,
          dateCountedMuted: palette.onSurfaceMuted,
          badge: palette.accent,
          badgeMuted: palette.iconIdle,
          onBadge: palette.onAccent,
          mutedIcon: palette.iconIdle,
          pinnedIcon: palette.iconIdle,
          sentCheck: palette.accent,
          sendingClock: palette.iconIdle,
          failed: palette.destructive,
          separator: palette.separator,
          pressed: palette.surfaceTint,
          avatarTops: _avatarTops,
          avatarBottoms: _avatarBottoms,
          onAvatar: const Color(0xFFFFFFFF),
          archiveAvatar: palette.iconIdle,
          selectedCheck: palette.accent,
          onSelectedCheck: palette.onAccent,
          activity: palette.accent,
          archiveAvatarHidden: palette.accent,
          archivePull: Color.alphaBlend(
            palette.iconIdle.withValues(alpha: palette.iconIdle.a * 0.3),
            palette.surface,
          ),
          archivePullArmed: palette.accent,
          swipe: palette.accent,
          swipeDelete: palette.destructive,
          tabActive: palette.accent,
          tabInactive: palette.onSurfaceMuted,
          // The digits are cut out of the counter: the list's colour.
          onTabCounter: palette.surface,
          tabPressed: palette.onSurface.withValues(alpha: 0.08),
        );

  /// The day colours of the Android chat list.
  static final ChatListTokens android = ChatListTokens(
    background: const Color(0xFFFFFFFF),
    title: const Color(0xFF1A1D21),
    preview: const Color(0xFF8E9091),
    senderPrefix: const Color(0xFF298ACF),
    mediaText: const Color(0xFF298ACF),
    draft: const Color(0xFFDD4B39),
    date: const Color(0xFF848688),
    dateCounted: const Color(0xFF298ACF),
    dateCountedMuted: const Color(0xFF919395),
    badge: const Color(0xFF229AF0),
    badgeMuted: const Color(0xFFBEC3C7),
    onBadge: const Color(0xFFFFFFFF),
    mutedIcon: const Color(0xFFBDC1C4),
    pinnedIcon: const Color(0xFF919294),
    sentCheck: const Color(0xFF46AA36),
    sendingClock: const Color(0xFF75BD5E),
    failed: const Color(0xFFD55252),
    separator: const Color(0xFFD9D9D9),
    pressed: const Color(0x0F000000),
    avatarTops: _avatarTops,
    avatarBottoms: _avatarBottoms,
    onAvatar: const Color(0xFFFFFFFF),
    archiveAvatar: const Color(0xFF9FAAB3),
  );

  // Red, orange, violet, green, cyan, blue, pink: top of each gradient.
  static const List<Color> _avatarTops = [
    Color(0xFFFF845E),
    Color(0xFFFEBB5B),
    Color(0xFFB694F9),
    Color(0xFF9AD164),
    Color(0xFF5BCBE3),
    Color(0xFF5CAFFA),
    Color(0xFFFF8AAC),
  ];

  // The bottom of each gradient, in the same order.
  static const List<Color> _avatarBottoms = [
    Color(0xFFD45246),
    Color(0xFFF68136),
    Color(0xFF6C61DF),
    Color(0xFF46BA43),
    Color(0xFF359AD4),
    Color(0xFF408ACF),
    Color(0xFFD95574),
  ];

  /// The list's fill under its rows.
  final Color background;

  /// The chat's title.
  final Color title;

  /// The top message's text.
  final Color preview;

  /// The sender's name before the text in a group ("Name:", "You:").
  final Color senderPrefix;

  /// A preview's media name ("Photo", "3 media") and a service line.
  final Color mediaText;

  /// The "Draft:" prefix.
  final Color draft;

  /// The date of a row with nothing unread.
  final Color date;

  /// The date of a row with an unread badge.
  final Color dateCounted;

  /// The date of a muted row with an unread badge.
  final Color dateCountedMuted;

  /// The unread and mention badges' fill.
  final Color badge;

  /// The badges' fill in a muted chat.
  final Color badgeMuted;

  /// The badges' digits and "@".
  final Color onBadge;

  /// The muted mark after the title.
  final Color mutedIcon;

  /// The pinned mark beside the date.
  final Color pinnedIcon;

  /// The sent and read checks.
  final Color sentCheck;

  /// The clock of a top message still sending.
  final Color sendingClock;

  /// The mark of a top message that failed to send.
  final Color failed;

  /// The line between rows.
  final Color separator;

  /// The row's overlay while pressed.
  final Color pressed;

  /// The overlay of the row files are dragged over: [pressed] by default.
  final Color dropTarget;

  /// The top colour of each avatar placeholder gradient.
  final List<Color> avatarTops;

  /// The bottom colour of each avatar placeholder gradient.
  final List<Color> avatarBottoms;

  /// The placeholder's initials.
  final Color onAvatar;

  /// The archive row's avatar fill.
  final Color archiveAvatar;

  /// The top of the user's own saved chat's avatar gradient, under its
  /// bookmark in [onAvatar].
  final Color savedAvatarTop;

  /// The fill of a selected row's check over its avatar.
  final Color selectedCheck;

  /// The tick in [selectedCheck].
  final Color onSelectedCheck;

  /// A send action in place of the preview, its indicator and words, and
  /// the header's subtitle while the peer is online or acting.
  final Color activity;

  /// The online dot on a direct chat's avatar.
  final Color onlineDot;

  /// The ring around [onlineDot], cut out of the avatar: the row's
  /// [background] unless given.
  final Color onlineRing;

  /// The activity colour by default: the day blue of a row's action line.
  static const Color defaultActivity = Color(0xFF298ACF);

  /// The archive row's avatar fill while the archive is hidden, under the
  /// pinned grey's circle.
  final Color archiveAvatarHidden;

  /// The fill of the hidden archive's row as a pull reveals it, before it
  /// arms. Opaque: the band covers the row it reveals. Derived from a
  /// palette, the idle icon colour at 30 % over the list's colour.
  final Color archivePull;

  /// The pull's fill once armed, growing from its arrow.
  final Color archivePullArmed;

  /// [archiveAvatarHidden] by default: the day blue.
  static const Color defaultArchiveAvatarHidden = Color(0xFF229AF0);

  /// [archivePull] by default: a light grey.
  static const Color defaultArchivePull = Color(0xFFC6C9CC);

  /// [archivePullArmed] by default: the day blue.
  static const Color defaultArchivePullArmed = Color(0xFF229AF0);

  /// The online dot by default: green, on every palette.
  static const Color defaultOnlineDot = Color(0xFF4BCB1C);

  /// The reaction mark of a row whose chat has unread reactions.
  final Color reaction;

  /// The reaction mark in a muted chat: the badges' muted fill unless
  /// given.
  final Color reactionMuted;

  /// The reaction mark by default: red, on every palette.
  static const Color defaultReaction = Color(0xFFEB5E5E);

  /// The selected check's fill by default: green.
  static const Color defaultSelectedCheck = Color(0xFF5EC245);

  /// The bottom of the saved chat's avatar gradient.
  final Color savedAvatarBottom;

  /// Under a row swiped aside: the fill of its swipe action (archive, pin,
  /// read, mute, hide the archive), and the reveal past the threshold of
  /// the archive's own rows (unarchive, pin the archive).
  final Color swipe;

  /// Under a row swiped aside: the reveal past the threshold of [swipe]'s
  /// actions, and the fill of the archive's own rows.
  final Color swipeReveal;

  /// Under a row swiped aside: the fill of a delete.
  final Color swipeDelete;

  /// The swipe action's glyph and words over [swipe], [swipeReveal] and
  /// [swipeDelete].
  final Color onSwipe;

  /// The folder tabs over the list: the shown tab's title and its
  /// counter's fill. The tabs between two blend [tabActive] and
  /// [tabInactive] by the pager's position.
  final Color tabActive;

  /// The folder tabs over the list: the other tabs' titles and their
  /// counters' fill.
  final Color tabInactive;

  /// The digits of a tab's counter, and the remove mark of the edit mode.
  final Color onTabCounter;

  /// The folder tabs over the list: the shown tab's indicator, which the
  /// strip draws at its style's opacity; [tabActive] unless given.
  final Color tabLine;

  /// The folder tabs over the list: a tab's press or its hover,
  /// where the strip's style draws one.
  final Color tabPressed;

  /// A tab's press by default: the text's colour at 7 %.
  static const Color defaultTabPressed = Color(0x121A1D21);

  /// The shown tab's title by default: the day blue of the tabs.
  static const Color defaultTabActive = Color(0xFF298ACF);

  /// The other tabs' titles by default: grey.
  static const Color defaultTabInactive = Color(0xFF777C7F);

  /// The swipe fill by default: the day blue.
  static const Color defaultSwipe = Color(0xFF229AF0);

  /// The swipe reveal by default: grey blue, on every palette.
  static const Color defaultSwipeReveal = Color(0xFF9FAAB3);

  /// The delete's swipe fill by default: red.
  static const Color defaultSwipeDelete = Color(0xFFE56555);

  /// The saved chat's gradient on every palette by default: light blue at
  /// the top.
  static const Color defaultSavedAvatarTop = Color(0xFF69BDF9);

  /// The saved chat's gradient at the bottom by default: a deeper blue.
  static const Color defaultSavedAvatarBottom = Color(0xFF409FE1);

  /// The placeholder gradient of a chat whose id hashes to [hash]: top and
  /// bottom.
  (Color, Color) avatarOf(int hash) {
    final index = hash.abs() % avatarTops.length;
    return (avatarTops[index], avatarBottoms[index]);
  }

  /// A copy with the named fields replaced.
  ChatListTokens copyWith({
    Color? background,
    Color? title,
    Color? preview,
    Color? senderPrefix,
    Color? mediaText,
    Color? draft,
    Color? date,
    Color? dateCounted,
    Color? dateCountedMuted,
    Color? badge,
    Color? badgeMuted,
    Color? onBadge,
    Color? mutedIcon,
    Color? pinnedIcon,
    Color? sentCheck,
    Color? sendingClock,
    Color? failed,
    Color? separator,
    Color? pressed,
    Color? dropTarget,
    List<Color>? avatarTops,
    List<Color>? avatarBottoms,
    Color? onAvatar,
    Color? archiveAvatar,
    Color? savedAvatarTop,
    Color? savedAvatarBottom,
    Color? selectedCheck,
    Color? onSelectedCheck,
    Color? activity,
    Color? onlineDot,
    Color? onlineRing,
    Color? archiveAvatarHidden,
    Color? archivePull,
    Color? archivePullArmed,
    Color? reaction,
    Color? reactionMuted,
    Color? swipe,
    Color? swipeReveal,
    Color? swipeDelete,
    Color? onSwipe,
    Color? tabActive,
    Color? tabInactive,
    Color? onTabCounter,
    Color? tabLine,
    Color? tabPressed,
  }) => ChatListTokens(
    background: background ?? this.background,
    title: title ?? this.title,
    preview: preview ?? this.preview,
    senderPrefix: senderPrefix ?? this.senderPrefix,
    mediaText: mediaText ?? this.mediaText,
    draft: draft ?? this.draft,
    date: date ?? this.date,
    dateCounted: dateCounted ?? this.dateCounted,
    dateCountedMuted: dateCountedMuted ?? this.dateCountedMuted,
    badge: badge ?? this.badge,
    badgeMuted: badgeMuted ?? this.badgeMuted,
    onBadge: onBadge ?? this.onBadge,
    mutedIcon: mutedIcon ?? this.mutedIcon,
    pinnedIcon: pinnedIcon ?? this.pinnedIcon,
    sentCheck: sentCheck ?? this.sentCheck,
    sendingClock: sendingClock ?? this.sendingClock,
    failed: failed ?? this.failed,
    separator: separator ?? this.separator,
    pressed: pressed ?? this.pressed,
    dropTarget: dropTarget ?? this.dropTarget,
    avatarTops: avatarTops ?? this.avatarTops,
    avatarBottoms: avatarBottoms ?? this.avatarBottoms,
    onAvatar: onAvatar ?? this.onAvatar,
    archiveAvatar: archiveAvatar ?? this.archiveAvatar,
    savedAvatarTop: savedAvatarTop ?? this.savedAvatarTop,
    savedAvatarBottom: savedAvatarBottom ?? this.savedAvatarBottom,
    selectedCheck: selectedCheck ?? this.selectedCheck,
    onSelectedCheck: onSelectedCheck ?? this.onSelectedCheck,
    activity: activity ?? this.activity,
    onlineDot: onlineDot ?? this.onlineDot,
    onlineRing: onlineRing ?? this.onlineRing,
    archiveAvatarHidden: archiveAvatarHidden ?? this.archiveAvatarHidden,
    archivePull: archivePull ?? this.archivePull,
    archivePullArmed: archivePullArmed ?? this.archivePullArmed,
    reaction: reaction ?? this.reaction,
    reactionMuted: reactionMuted ?? this.reactionMuted,
    swipe: swipe ?? this.swipe,
    swipeReveal: swipeReveal ?? this.swipeReveal,
    swipeDelete: swipeDelete ?? this.swipeDelete,
    onSwipe: onSwipe ?? this.onSwipe,
    tabActive: tabActive ?? this.tabActive,
    tabInactive: tabInactive ?? this.tabInactive,
    onTabCounter: onTabCounter ?? this.onTabCounter,
    tabLine: tabLine ?? this.tabLine,
    tabPressed: tabPressed ?? this.tabPressed,
  );

  /// Interpolates every field between [a] and [b]; the avatar gradients
  /// pair by index while both have as many, else switch at the midpoint.
  // Flutter's `T.lerp(a, b, t)` shape; a constructor cannot take two sources.
  // ignore: prefer_constructors_over_static_methods
  static ChatListTokens lerp(ChatListTokens a, ChatListTokens b, double t) {
    Color c(Color x, Color y) => Color.lerp(x, y, t)!;
    List<Color> list(List<Color> x, List<Color> y) => x.length == y.length
        ? [for (var i = 0; i < x.length; i++) c(x[i], y[i])]
        : (t < 0.5 ? x : y);
    return ChatListTokens(
      background: c(a.background, b.background),
      title: c(a.title, b.title),
      preview: c(a.preview, b.preview),
      senderPrefix: c(a.senderPrefix, b.senderPrefix),
      mediaText: c(a.mediaText, b.mediaText),
      draft: c(a.draft, b.draft),
      date: c(a.date, b.date),
      dateCounted: c(a.dateCounted, b.dateCounted),
      dateCountedMuted: c(a.dateCountedMuted, b.dateCountedMuted),
      badge: c(a.badge, b.badge),
      badgeMuted: c(a.badgeMuted, b.badgeMuted),
      onBadge: c(a.onBadge, b.onBadge),
      mutedIcon: c(a.mutedIcon, b.mutedIcon),
      pinnedIcon: c(a.pinnedIcon, b.pinnedIcon),
      sentCheck: c(a.sentCheck, b.sentCheck),
      sendingClock: c(a.sendingClock, b.sendingClock),
      failed: c(a.failed, b.failed),
      separator: c(a.separator, b.separator),
      pressed: c(a.pressed, b.pressed),
      dropTarget: c(a.dropTarget, b.dropTarget),
      avatarTops: list(a.avatarTops, b.avatarTops),
      avatarBottoms: list(a.avatarBottoms, b.avatarBottoms),
      onAvatar: c(a.onAvatar, b.onAvatar),
      archiveAvatar: c(a.archiveAvatar, b.archiveAvatar),
      savedAvatarTop: c(a.savedAvatarTop, b.savedAvatarTop),
      savedAvatarBottom: c(a.savedAvatarBottom, b.savedAvatarBottom),
      selectedCheck: c(a.selectedCheck, b.selectedCheck),
      onSelectedCheck: c(a.onSelectedCheck, b.onSelectedCheck),
      activity: c(a.activity, b.activity),
      onlineDot: c(a.onlineDot, b.onlineDot),
      onlineRing: c(a.onlineRing, b.onlineRing),
      archiveAvatarHidden: c(a.archiveAvatarHidden, b.archiveAvatarHidden),
      archivePull: c(a.archivePull, b.archivePull),
      archivePullArmed: c(a.archivePullArmed, b.archivePullArmed),
      reaction: c(a.reaction, b.reaction),
      reactionMuted: c(a.reactionMuted, b.reactionMuted),
      swipe: c(a.swipe, b.swipe),
      swipeReveal: c(a.swipeReveal, b.swipeReveal),
      swipeDelete: c(a.swipeDelete, b.swipeDelete),
      onSwipe: c(a.onSwipe, b.onSwipe),
      tabActive: c(a.tabActive, b.tabActive),
      tabInactive: c(a.tabInactive, b.tabInactive),
      onTabCounter: c(a.onTabCounter, b.onTabCounter),
      tabLine: c(a.tabLine, b.tabLine),
      tabPressed: c(a.tabPressed, b.tabPressed),
    );
  }

  List<Object> get _props => [
    background,
    title,
    preview,
    senderPrefix,
    mediaText,
    draft,
    date,
    dateCounted,
    dateCountedMuted,
    badge,
    badgeMuted,
    onBadge,
    mutedIcon,
    pinnedIcon,
    sentCheck,
    sendingClock,
    failed,
    separator,
    pressed,
    dropTarget,
    ...avatarTops,
    ...avatarBottoms,
    onAvatar,
    archiveAvatar,
    savedAvatarTop,
    savedAvatarBottom,
    selectedCheck,
    onSelectedCheck,
    activity,
    onlineDot,
    onlineRing,
    archiveAvatarHidden,
    archivePull,
    archivePullArmed,
    reaction,
    reactionMuted,
    swipe,
    swipeReveal,
    swipeDelete,
    onSwipe,
    tabActive,
    tabInactive,
    onTabCounter,
    tabLine,
    tabPressed,
  ];

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    if (other is! ChatListTokens) return false;
    final mine = _props;
    final theirs = other._props;
    if (mine.length != theirs.length) return false;
    for (var i = 0; i < mine.length; i++) {
      if (mine[i] != theirs[i]) return false;
    }
    return true;
  }

  @override
  int get hashCode => Object.hashAll(_props);

  @override
  String toString() => 'ChatListTokens(badge: $badge)';
}
