import 'package:flutter/foundation.dart';
import 'package:mpx_core/mpx_core.dart' show SoundPlatform;

/// What a raise of the phone starts in a chat.
enum ChatRaiseAction {
  /// Nothing.
  none,

  /// The paused recording a raise began goes on.
  resume,

  /// The first voice message or round video nobody listened to plays.
  play,

  /// A voice message is recorded.
  record,
}

/// How much of the page the panel under the input takes; the keyboard is no
/// panel.
enum ChatRaisePanel {
  /// There is none.
  closed,

  /// It has the keyboard's place.
  open,

  /// It is pulled up over the chat.
  expanded,
}

/// What the chat's recording is as the phone is raised.
enum ChatRaiseTake {
  /// There is none.
  none,

  /// It records, or is about to.
  recording,

  /// One a raise began waits.
  raised,

  /// One begun by hand waits.
  byHand,
}

/// How a chat stands as the phone is raised.
@immutable
final class ChatRaiseFacts {
  /// The default is a chat at rest where the user may record.
  const ChatRaiseFacts({
    this.isCovered = false,
    this.isPlayerBusy = false,
    this.take = ChatRaiseTake.none,
    this.mayRecord = true,
    this.hasText = false,
    this.isEditing = false,
    this.isSearching = false,
    this.panel = ChatRaisePanel.closed,
  });

  /// Whether something stands over the chat that is no page: a menu.
  final bool isCovered;

  /// Whether the player has something, paused or not.
  final bool isPlayerBusy;

  /// What was recorded.
  final ChatRaiseTake take;

  /// Whether the user may record a voice message here.
  final bool mayRecord;

  /// Whether the input has text.
  final bool hasText;

  /// Whether a message is edited.
  final bool isEditing;

  /// Whether the chat is searched.
  final bool isSearching;

  /// The panel under the input.
  final ChatRaisePanel panel;

  /// A copy with the given values replaced.
  ChatRaiseFacts copyWith({
    bool? isCovered,
    bool? isPlayerBusy,
    ChatRaiseTake? take,
    bool? mayRecord,
    bool? hasText,
    bool? isEditing,
    bool? isSearching,
    ChatRaisePanel? panel,
  }) => ChatRaiseFacts(
    isCovered: isCovered ?? this.isCovered,
    isPlayerBusy: isPlayerBusy ?? this.isPlayerBusy,
    take: take ?? this.take,
    mayRecord: mayRecord ?? this.mayRecord,
    hasText: hasText ?? this.hasText,
    isEditing: isEditing ?? this.isEditing,
    isSearching: isSearching ?? this.isSearching,
    panel: panel ?? this.panel,
  );
}

/// What raising the phone starts in a chat, and what keeps it from that.
///
/// How a raise is told, and whether the user's switches let one start
/// anything, is the arbiter's (`RaisePolicy`, `SoundRoutePolicy`); this is
/// what the chat in front does with it. The presets are plain values; replace
/// a part with [copyWith].
///
/// | A raise with nothing sounding | [$Android] | [$IOS] |
/// | --- | --- | --- |
/// | at rest | plays the first unheard, else records | the same |
/// | a menu stands over the chat | nothing | nothing |
/// | something in the player, or a recording goes on | nothing | nothing |
/// | a take begun by hand waits | nothing | only plays |
/// | a take a raise began waits | goes on with it | only plays |
/// | text in the input | nothing | as at rest |
/// | a message is edited | nothing | nothing |
/// | the panel under the input | nothing once expanded | nothing |
/// | the chat is searched | nothing | only plays |
/// | the user may not record here | nothing | only plays |
@immutable
final class ChatRaisePolicy {
  /// Creates a policy.
  const ChatRaisePolicy({
    this.isOn = true,
    this.needsEmptyInput = false,
    this.blockedFrom = ChatRaisePanel.open,
    this.resumesRaised = false,
    this.playsOverTake = true,
    this.playsInSearch = true,
    this.playsWithoutRight = true,
  });

  /// The preset of [platform]; [off] where a device has no earpiece.
  static ChatRaisePolicy of(SoundPlatform platform) => switch (platform) {
    SoundPlatform.android => $Android,
    SoundPlatform.ios => $IOS,
    SoundPlatform.desktop || SoundPlatform.web => off,
  };

  /// Android's: see the table.
  static const ChatRaisePolicy $Android = ChatRaisePolicy(
    needsEmptyInput: true,
    blockedFrom: ChatRaisePanel.expanded,
    resumesRaised: true,
    playsOverTake: false,
    playsInSearch: false,
    playsWithoutRight: false,
  );

  /// iOS's: see the table.
  static const ChatRaisePolicy $IOS = ChatRaisePolicy();

  /// A raise starts nothing.
  static const ChatRaisePolicy off = ChatRaisePolicy(isOn: false);

  /// Whether a raise starts anything.
  final bool isOn;

  /// Whether text in the input keeps it from that.
  final bool needsEmptyInput;

  /// The least of the panel under the input that keeps it from that; null for
  /// none.
  final ChatRaisePanel? blockedFrom;

  /// Whether a take that waits goes on when a raise began it.
  final bool resumesRaised;

  /// Whether something unheard plays while a take waits.
  final bool playsOverTake;

  /// Whether something unheard plays while the chat is searched. Nothing is
  /// recorded then.
  final bool playsInSearch;

  /// Whether something unheard plays where the user may not record.
  final bool playsWithoutRight;

  /// What a raise starts in a chat that stands as [facts]. [hasUnheard], asked
  /// only when it matters, tells whether something waits to be heard.
  ChatRaiseAction actionOf(
    ChatRaiseFacts facts, {
    required ValueGetter<bool> hasUnheard,
  }) {
    if (!isOn ||
        facts.isCovered ||
        facts.isPlayerBusy ||
        facts.isEditing ||
        facts.take == ChatRaiseTake.recording ||
        needsEmptyInput && facts.hasText) {
      return ChatRaiseAction.none;
    }
    if (blockedFrom case final from? when facts.panel.index >= from.index) {
      return ChatRaiseAction.none;
    }
    final hasTake = facts.take != ChatRaiseTake.none;
    final mayRecord = facts.mayRecord && !facts.isSearching;
    if (resumesRaised && mayRecord && facts.take == ChatRaiseTake.raised) {
      return ChatRaiseAction.resume;
    }
    final mayPlay =
        (playsOverTake || !hasTake) &&
        (playsInSearch || !facts.isSearching) &&
        (playsWithoutRight || facts.mayRecord);
    if (mayPlay && hasUnheard()) return ChatRaiseAction.play;
    return mayRecord && !hasTake
        ? ChatRaiseAction.record
        : ChatRaiseAction.none;
  }

  /// A copy with the given values replaced; no panel blocks with
  /// [replaceBlockedFrom] and no [blockedFrom].
  ChatRaisePolicy copyWith({
    bool? isOn,
    bool? needsEmptyInput,
    ChatRaisePanel? blockedFrom,
    bool replaceBlockedFrom = false,
    bool? resumesRaised,
    bool? playsOverTake,
    bool? playsInSearch,
    bool? playsWithoutRight,
  }) => ChatRaisePolicy(
    isOn: isOn ?? this.isOn,
    needsEmptyInput: needsEmptyInput ?? this.needsEmptyInput,
    blockedFrom: replaceBlockedFrom
        ? blockedFrom
        : blockedFrom ?? this.blockedFrom,
    resumesRaised: resumesRaised ?? this.resumesRaised,
    playsOverTake: playsOverTake ?? this.playsOverTake,
    playsInSearch: playsInSearch ?? this.playsInSearch,
    playsWithoutRight: playsWithoutRight ?? this.playsWithoutRight,
  );

  @override
  bool operator ==(Object other) =>
      other is ChatRaisePolicy &&
      other.isOn == isOn &&
      other.needsEmptyInput == needsEmptyInput &&
      other.blockedFrom == blockedFrom &&
      other.resumesRaised == resumesRaised &&
      other.playsOverTake == playsOverTake &&
      other.playsInSearch == playsInSearch &&
      other.playsWithoutRight == playsWithoutRight;

  @override
  int get hashCode => Object.hash(
    isOn,
    needsEmptyInput,
    blockedFrom,
    resumesRaised,
    playsOverTake,
    playsInSearch,
    playsWithoutRight,
  );
}
