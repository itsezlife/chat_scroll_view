import 'package:content_model/content_model.dart'
    show CachedChatId, ChatSummary;
import 'package:flutter/foundation.dart'
    show TargetPlatform, listEquals, setEquals;
import 'package:meta/meta.dart';

// --- The archive row's numbers and words ------------------------------------

/// One archived chat's title in the archive row's preview.
@immutable
final class ChatListArchiveTitle {
  /// [title], [unread] when its chat has unread messages (drawn bold).
  const ChatListArchiveTitle(this.title, {required this.unread});

  /// The chat's title on one line.
  final String title;

  /// Whether the chat has unread messages.
  final bool unread;

  @override
  bool operator ==(Object other) =>
      other is ChatListArchiveTitle &&
      other.title == title &&
      other.unread == unread;

  @override
  int get hashCode => Object.hash(title, unread);

  // A title is user content: it stays out of logs.
  @override
  String toString() => 'ChatListArchiveTitle(unread: $unread)';
}

/// What the archive row shows of the archived chats, decided without a
/// widget.
///
/// | Part | Rule |
/// | --- | --- |
/// | Count | the number of archived chats with unread messages or marked unread, muted ones included; drawn grey |
/// | Mention style | the count is drawn in the mention style when every unread archived chat has an unread mention |
/// | Date | none: the row shows no date; [newest] is the newest top message, for an order |
/// | Titles | the chats' titles in order, joined by ", ", stopping once the line passes [titlesLength] characters; a chat with unread messages is bold |
@immutable
final class ChatListArchiveSummary {
  const ChatListArchiveSummary._({
    required this.unreadChats,
    required this.mentionStyle,
    required this.titles,
    required this.newest,
    required this.unread,
  });

  /// The summary of [chats], the archived chats in their order.
  factory ChatListArchiveSummary.of(List<ChatSummary> chats) {
    final unread = <CachedChatId>{};
    var mentioned = 0;
    DateTime? newest;
    final titles = <ChatListArchiveTitle>[];
    var length = 0;
    for (final chat in chats) {
      if (chat.unreadCount > 0 || chat.markedUnread) {
        unread.add(chat.chat);
        if (chat.unreadMentions > 0) mentioned++;
      }
      if (chat.topMessage?.date case final date?
          when newest == null || date.isAfter(newest)) {
        newest = date;
      }
      // Past the limit the line is full: the rest never shows.
      if (length > titlesLength) continue;
      final title = chat.title.replaceAll('\n', ' ');
      if (titles.isNotEmpty) length += _separator.length;
      length += title.length;
      titles.add(ChatListArchiveTitle(title, unread: chat.unreadCount > 0));
    }
    return ChatListArchiveSummary._(
      unreadChats: unread.length,
      mentionStyle: unread.isNotEmpty && mentioned == unread.length,
      titles: List.unmodifiable(titles),
      newest: newest,
      unread: Set.unmodifiable(unread),
    );
  }

  /// How long the titles' line grows before it stops taking titles: 150
  /// characters.
  static const int titlesLength = 150;

  static const String _separator = ', ';

  /// How many archived chats are unread: the row's count.
  final int unreadChats;

  /// Whether the count is drawn in the mention style.
  final bool mentionStyle;

  /// The titles the row's preview shows, in order.
  final List<ChatListArchiveTitle> titles;

  /// The newest top message's date among the archived chats; null when
  /// none has one.
  final DateTime? newest;

  /// The unread archived chats: what "mark all as read" reads.
  final Set<CachedChatId> unread;

  /// Whether any archived chat is unread.
  bool get hasUnread => unreadChats > 0;

  /// The titles as one line of plain words.
  String get line => titles.map((title) => title.title).join(_separator);

  @override
  bool operator ==(Object other) =>
      other is ChatListArchiveSummary &&
      other.unreadChats == unreadChats &&
      other.mentionStyle == mentionStyle &&
      listEquals(other.titles, titles) &&
      other.newest == newest &&
      setEquals(other.unread, unread);

  @override
  int get hashCode => Object.hash(
    unreadChats,
    mentionStyle,
    Object.hashAll(titles),
    newest,
    Object.hashAllUnordered(unread),
  );

  @override
  String toString() =>
      'ChatListArchiveSummary($unreadChats unread, ${titles.length} titles)';
}

// --- Pinned, hidden, shown ---------------------------------------------------

/// Where the archive row stands in the main list
/// (`ChatListController.archiveRow`).
///
/// | State | The row |
/// | --- | --- |
/// | [pinned] | on top of the list; the list's top is the row |
/// | [hidden] | kept above the list's top; the list starts under it, and a scroll to the top lands under it; an archive pull reveals it ([shown]) |
/// | [shown] | hidden, but pulled into view; scrolled fully away it is [hidden] again |
///
/// Where the list has no pull ([ArchivePullPolicy.pulls] false), a hidden
/// archive is not in the list at all: its way in is the host's menu.
enum ChatListArchiveRow {
  /// On top of the list.
  pinned,

  /// Above the list's top.
  hidden,

  /// Hidden, pulled into view.
  shown;

  /// Whether the user hid the archive ([hidden] or [shown]): what a host
  /// keeps across launches.
  bool get isHidden => this != pinned;
}

// --- The pull ----------------------------------------------------------------

/// What an archive pull felt as it went ([ChatListArchivePull.move]).
enum ArchivePullFeel {
  /// The pull went past the arm line and held there long enough: released
  /// now, it reveals the row.
  armed,

  /// The pull went back over the arm line.
  disarmed,
}

/// What a released archive pull does ([ChatListArchivePull.release]).
enum ArchivePullOutcome {
  /// The row is shown, aligned at the list's top.
  reveal,

  /// The row goes back above the list's top.
  conceal,
}

/// The rule numbers of an archive pull: when it arms, how the list resists
/// the finger over the row and past it. Presets per platform; open fields
/// for a host's own.
///
/// | Preset | Arms at | Held | Resistance over the row | Past the row |
/// | --- | --- | --- | --- | --- |
/// | [$Android] | 0.85 of the row | over 220 ms, from 4 into the row | `0.45 − 0.25 k` (k: the row's shown fraction) | a band of 72: `0.2 (1 − o / 72)` |
/// | [$IOS] | 40 into the row | no wait | 0.52, the edge's rubber band | the platform's overscroll |
/// | [$Web], [none] | no pull: a hidden archive is in the host's menu | | | |
@immutable
final class ArchivePullPolicy {
  /// A policy with every number given.
  const ArchivePullPolicy({
    required this.pulls,
    this.armFraction = 0,
    this.armDistance = 0,
    this.hold = Duration.zero,
    this.holdFrom = 0,
    this.resistance = 1,
    this.resistanceFall = 0,
    this.band = 0,
    this.bandFactor = 0,
  });

  /// Android's pull: armed past 0.85 of the row held over 220 ms.
  static const ArchivePullPolicy $Android = ArchivePullPolicy(
    pulls: true,
    armFraction: 0.85,
    hold: Duration(milliseconds: 220),
    holdFrom: 4,
    resistance: 0.45,
    resistanceFall: 0.25,
    band: 72,
    bandFactor: 0.2,
  );

  /// iOS's reveal: an overscroll of 40 points, no wait.
  static const ArchivePullPolicy $IOS = ArchivePullPolicy(
    pulls: true,
    armDistance: 40,
    resistance: 0.52,
  );

  /// The web's: no pull; a hidden archive moves to the header's menu.
  static const ArchivePullPolicy $Web = ArchivePullPolicy(pulls: false);

  /// No pull: a hidden archive leaves the list for the host's menu (the
  /// desktop's).
  static const ArchivePullPolicy none = ArchivePullPolicy(pulls: false);

  /// The policy of [platform]. On the web ([isWeb]) it goes by the live
  /// input and width, never by the desktop's: a [touch] device at a
  /// [compact] width pulls as Android does, any other has no pull
  /// ([$Web]).
  static ArchivePullPolicy forPlatform(
    TargetPlatform platform, {
    required bool isWeb,
    bool touch = false,
    bool compact = false,
  }) {
    if (isWeb) return touch && compact ? $Android : $Web;
    return switch (platform) {
      TargetPlatform.android || TargetPlatform.fuchsia => $Android,
      TargetPlatform.iOS => $IOS,
      TargetPlatform.macOS ||
      TargetPlatform.windows ||
      TargetPlatform.linux => none,
    };
  }

  /// Whether a hidden archive is in the list, revealed by a pull.
  final bool pulls;

  /// The share of the row's height shown at which the pull arms.
  final double armFraction;

  /// How far into the row the pull arms, in pixels; the larger of this and
  /// [armFraction] of the row counts.
  final double armDistance;

  /// How long the pull holds past the arm line before it arms.
  final Duration hold;

  /// How far into the row the hold's clock starts.
  final double holdFrom;

  /// The finger's share the list follows as the row starts to show.
  final double resistance;

  /// How much the share falls as the row shows: `resistance − fall × k`.
  final double resistanceFall;

  /// How far past the row's top the list follows the finger; 0 leaves it to
  /// the platform's overscroll.
  final double band;

  /// The finger's share the list follows at the row's top, falling to none
  /// at [band].
  final double bandFactor;

  /// Where the pull arms in a row [extent] tall: shown that far.
  double armAt(double extent) {
    final byFraction = armFraction * extent;
    return byFraction > armDistance ? byFraction : armDistance;
  }

  @override
  bool operator ==(Object other) =>
      other is ArchivePullPolicy &&
      other.pulls == pulls &&
      other.armFraction == armFraction &&
      other.armDistance == armDistance &&
      other.hold == hold &&
      other.holdFrom == holdFrom &&
      other.resistance == resistance &&
      other.resistanceFall == resistanceFall &&
      other.band == band &&
      other.bandFactor == bandFactor;

  @override
  int get hashCode => Object.hash(
    pulls,
    armFraction,
    armDistance,
    hold,
    holdFrom,
    resistance,
    resistanceFall,
    band,
    bandFactor,
  );

  @override
  String toString() => 'ArchivePullPolicy(pulls: $pulls)';
}

/// One list's archive pull, headless: it takes how far the hidden row is
/// shown as the finger pulls ([move], [release]) with the time, and gives
/// how much of the finger the list follows ([followOf]), whether the pull
/// is [armed], what it felt, and what the release does. No widget: a skin
/// feeds it from its scroll physics.
///
/// | Phase | Trigger | Then |
/// | --- | --- | --- |
/// | idle | [move] into the row | pulling; the hold's clock starts once [ArchivePullPolicy.holdFrom] in |
/// | pulling | [move] past the arm line, held [ArchivePullPolicy.hold] | armed, felt ([ArchivePullFeel.armed]) |
/// | armed | [move] back over the line | pulling, felt ([ArchivePullFeel.disarmed]); the clock starts again |
/// | pulling / armed | [move] out of the row | idle, the clock cleared (disarm felt when armed) |
/// | armed, or past the line held long enough | [release] | [ArchivePullOutcome.reveal]; idle |
/// | otherwise | [release] | [ArchivePullOutcome.conceal]; idle |
/// | any | [cancel] | idle, nothing felt |
///
/// A release answers once: a second [release] with no pull since is a
/// conceal (the row is already on its way).
final class ChatListArchivePull {
  /// A pull under [policy].
  ChatListArchivePull({this.policy = ArchivePullPolicy.$Android});

  /// The rule numbers.
  ArchivePullPolicy policy;

  bool _$pulling = false;
  bool _$armed = false;
  Duration? _$holdSince;
  double _$shown = 0;
  double _$extent = 0;

  /// Whether a pull runs: the row is partly shown under the finger.
  bool get pulling => _$pulling;

  /// Whether released now the pull reveals the row.
  bool get armed => _$armed;

  /// How far the row is shown, as of the last [move].
  double get shown => _$shown;

  /// The finger's share the list follows with the row [shown] of [extent]:
  /// the policy's resistance over the row, its band past the row's top
  /// (where [shown] exceeds [extent]), never more than the finger.
  double followOf(double shown, double extent) {
    if (extent <= 0) return 1;
    if (shown > extent) {
      if (policy.band <= 0) return 1;
      final over = (shown - extent).clamp(0.0, policy.band);
      return policy.bandFactor * (1 - over / policy.band);
    }
    final k = (shown / extent).clamp(0.0, 1.0);
    return (policy.resistance - policy.resistanceFall * k).clamp(0.0, 1.0);
  }

  /// The row is shown [shown] of [extent] at [at]; what it felt, if
  /// anything.
  ArchivePullFeel? move(double shown, double extent, {required Duration at}) {
    _$shown = shown;
    _$extent = extent;
    if (!policy.pulls || shown <= 0) {
      final was = _$armed;
      _reset();
      return was ? ArchivePullFeel.disarmed : null;
    }
    _$pulling = true;
    final past = shown >= policy.armAt(extent);
    if (!past) {
      if (shown >= policy.holdFrom) {
        _$holdSince ??= at;
      } else {
        _$holdSince = null;
      }
      if (_$armed) {
        _$armed = false;
        // Back under the line: the hold starts over.
        _$holdSince = shown >= policy.holdFrom ? at : null;
        return ArchivePullFeel.disarmed;
      }
      return null;
    }
    _$holdSince ??= at;
    if (!_$armed && at - _$holdSince! >= policy.hold) {
      _$armed = true;
      return ArchivePullFeel.armed;
    }
    return null;
  }

  /// The finger lifted at [at]: reveal when armed, or past the line and
  /// held long enough by now; else conceal.
  ArchivePullOutcome release({required Duration at}) {
    if (!_$pulling) return ArchivePullOutcome.conceal;
    final held = switch (_$holdSince) {
      final since? => at - since >= policy.hold,
      null => false,
    };
    final reveal = _$armed || (held && _$shown >= policy.armAt(_$extent));
    _reset();
    return reveal ? ArchivePullOutcome.reveal : ArchivePullOutcome.conceal;
  }

  /// Ends the pull with no outcome.
  void cancel() => _reset();

  void _reset() {
    _$pulling = false;
    _$armed = false;
    _$holdSince = null;
  }
}
