import 'package:chat_ui/src/full_player/full_player_seams.dart';
import 'package:chat_ui/src/player/player_bar_policy.dart';
import 'package:chat_ui/src/player/player_bar_text.dart';
import 'package:chrome_foundation/chrome_foundation.dart'
    show ChromeInputClass, ChromeWidthClass;
import 'package:flutter/foundation.dart';
import 'package:mpx_core/mpx_core.dart' show SoundPlatform;
import 'package:mpx_player/mpx_player.dart';

/// The surface the full player is on.
enum FullPlayerForm {
  /// There is no full player: nothing opens one.
  none,

  /// A sheet from the bottom.
  sheet,

  /// A panel under the player bar.
  panel,
}

/// Chooses the form for a window. It is asked again as the window changes its
/// size or the user their pointer.
abstract interface class FullPlayerFormRule {
  /// The form in a window of [width] worked by [input].
  FullPlayerForm of(ChromeWidthClass width, ChromeInputClass input);
}

/// No full player in any window.
@immutable
final class FullPlayerFormRule$None implements FullPlayerFormRule {
  /// The rule.
  const FullPlayerFormRule$None();

  @override
  FullPlayerForm of(ChromeWidthClass width, ChromeInputClass input) =>
      FullPlayerForm.none;
}

/// A panel where there is room for one and a mouse to work it, else a sheet.
@immutable
final class FullPlayerFormRule$ByWindow implements FullPlayerFormRule {
  /// The rule.
  const FullPlayerFormRule$ByWindow();

  @override
  FullPlayerForm of(ChromeWidthClass width, ChromeInputClass input) =>
      input == ChromeInputClass.mouse && !width.isCompact
      ? FullPlayerForm.panel
      : FullPlayerForm.sheet;
}

/// How the user moves the position on the full player's line. The item is
/// moved when the line is let go.
@immutable
final class FullPlayerSeekRule {
  /// The rule.
  const FullPlayerSeekRule({
    this.isSilent = false,
    this.endGap = Duration.zero,
  });

  /// Whether nothing is heard while the line is held.
  final bool isSilent;

  /// How far before its end the item is moved at most.
  final Duration endGap;
}

/// The search in the full player's list.
@immutable
final class FullPlayerSearchRule {
  /// The rule.
  const FullPlayerSearchRule({
    this.after = const Duration(milliseconds: 300),
    this.upTo = 2000,
    this.match = const FullPlayerMatch$Contains(),
  });

  /// How long the user has typed nothing before the list is filtered.
  final Duration after;

  /// How many items may be loaded for a search in all.
  final int upTo;

  /// What a track matches by.
  final FullPlayerMatch match;
}

/// The full player's list.
@immutable
final class FullPlayerListRule {
  /// The rule.
  const FullPlayerListRule({
    this.leastItems = 1,
    this.isNewestFirst = true,
    this.turnsWithOrder = false,
    this.listsElsewhere = true,
    this.pagesWithin = 10,
    this.search,
  });

  /// The fewest items worth a list.
  final int leastItems;

  /// Whether the newest item is at the top.
  final bool isNewestFirst;

  /// Whether the reversed order turns the list over.
  final bool turnsWithOrder;

  /// Whether an item of another account has its list.
  final bool listsElsewhere;

  /// How many rows from an end of the list one in view has more loaded.
  final int pagesWithin;

  /// Its search; null for none.
  final FullPlayerSearchRule? search;

  /// This rule with some parts replaced.
  FullPlayerListRule copyWith({
    int? leastItems,
    bool? isNewestFirst,
    bool? turnsWithOrder,
    bool? listsElsewhere,
    int? pagesWithin,
    FullPlayerSearchRule? Function()? search,
  }) => FullPlayerListRule(
    leastItems: leastItems ?? this.leastItems,
    isNewestFirst: isNewestFirst ?? this.isNewestFirst,
    turnsWithOrder: turnsWithOrder ?? this.turnsWithOrder,
    listsElsewhere: listsElsewhere ?? this.listsElsewhere,
    pagesWithin: pagesWithin ?? this.pagesWithin,
    search: search == null ? this.search : search(),
  );
}

/// When the panel goes after a pointer left it.
@immutable
final class FullPlayerPanelRule {
  /// The rule.
  const FullPlayerPanelRule({
    this.leavesAfter = const Duration(milliseconds: 300),
    this.leavesAfterAction = const Duration(seconds: 3),
  });

  /// How long the pointer is away.
  final Duration leavesAfter;

  /// The same after something was pressed in the panel.
  final Duration leavesAfterAction;
}

/// The full player's rules, each a value a host may replace.
///
/// What a track is followed by, the orders and repeats offered and the scan
/// are the [queue]'s, the same the slot plays by.
@immutable
final class FullPlayerPolicy {
  /// The rules.
  const FullPlayerPolicy({
    this.form = const FullPlayerFormRule$ByWindow(),
    this.queue = const PlaybackQueueRules(),
    this.text = const PlayerBarTextRule$Ios(),
    this.hasSteps = true,
    this.hasRepeat = true,
    this.resetsWhenChosenAgain = false,
    this.seek = const FullPlayerSeekRule(),
    this.speedFrom,
    this.speed,
    this.closesUnderVoice = false,
    this.list = const FullPlayerListRule(),
    this.actions = const {},
    this.panel = const FullPlayerPanelRule(),
  });

  /// The preset of [platform].
  factory FullPlayerPolicy.of(SoundPlatform platform) => switch (platform) {
    SoundPlatform.android => android,
    SoundPlatform.ios => ios,
    SoundPlatform.desktop => desktop,
    SoundPlatform.web => web,
  };

  /// Android.
  static final FullPlayerPolicy android = FullPlayerPolicy(
    queue: PlaybackQueuePolicy.$Android.music,
    resetsWhenChosenAgain: true,
    speedFrom: const Duration(minutes: 10),
    speed: PlayerBarPolicy.android.speed,
    closesUnderVoice: true,
    list: const FullPlayerListRule(
      leastItems: 2,
      turnsWithOrder: true,
      search: FullPlayerSearchRule(),
    ),
    actions: const {
      FullPlayerAction.forward,
      FullPlayerAction.share,
      FullPlayerAction.save,
      FullPlayerAction.showInChat,
    },
  );

  /// iOS.
  static final FullPlayerPolicy ios = FullPlayerPolicy(
    queue: PlaybackQueuePolicy.$IOS.music,
    speedFrom: const Duration(minutes: 10),
    speed: PlayerBarPolicy.ios.speed,
    actions: const {FullPlayerAction.share},
  );

  /// The desktop: the list and its order, the rest is on the player bar.
  static final FullPlayerPolicy desktop = FullPlayerPolicy(
    queue: PlaybackQueuePolicy.$Desktop.music,
    text: const PlayerBarTextRule$Desktop(),
    hasSteps: false,
    hasRepeat: false,
    seek: null,
    closesUnderVoice: true,
    list: const FullPlayerListRule(listsElsewhere: false),
  );

  /// The web: there is none, at any width.
  static final FullPlayerPolicy web = FullPlayerPolicy(
    form: const FullPlayerFormRule$None(),
    queue: PlaybackQueuePolicy.$Web.music,
    text: const PlayerBarTextRule$Web(),
    hasSteps: false,
    hasRepeat: false,
    seek: null,
    list: null,
  );

  /// The surface it is on.
  final FullPlayerFormRule form;

  /// The rules of the queue it shows (`PlaybackQueuePolicy.music`).
  final PlaybackQueueRules queue;

  /// How a track is named, over the player and in the list.
  final PlayerBarTextRule text;

  /// Whether it has the buttons to the previous and the next track.
  final bool hasSteps;

  /// Whether it has the repeat button.
  final bool hasRepeat;

  /// Whether choosing the active order or repeat once more turns it off.
  final bool resetsWhenChosenAgain;

  /// Its line; null for none.
  final FullPlayerSeekRule? seek;

  /// The shortest track with a speed button; null for no button.
  final Duration? speedFrom;

  /// The speed button and its menu; null for no button.
  final PlayerBarSpeedRule? speed;

  /// Whether it goes when a voice sounds over the music.
  final bool closesUnderVoice;

  /// Its list; null for none.
  final FullPlayerListRule? list;

  /// What it offers to do with a track, where the host's gate is open.
  final Set<FullPlayerAction> actions;

  /// When a panel goes.
  final FullPlayerPanelRule panel;

  /// These rules with some replaced.
  FullPlayerPolicy copyWith({
    FullPlayerFormRule? form,
    PlaybackQueueRules? queue,
    PlayerBarTextRule? text,
    bool? hasSteps,
    bool? hasRepeat,
    bool? resetsWhenChosenAgain,
    FullPlayerSeekRule? Function()? seek,
    Duration? Function()? speedFrom,
    PlayerBarSpeedRule? Function()? speed,
    bool? closesUnderVoice,
    FullPlayerListRule? Function()? list,
    Set<FullPlayerAction>? actions,
    FullPlayerPanelRule? panel,
  }) => FullPlayerPolicy(
    form: form ?? this.form,
    queue: queue ?? this.queue,
    text: text ?? this.text,
    hasSteps: hasSteps ?? this.hasSteps,
    hasRepeat: hasRepeat ?? this.hasRepeat,
    resetsWhenChosenAgain: resetsWhenChosenAgain ?? this.resetsWhenChosenAgain,
    seek: seek == null ? this.seek : seek(),
    speedFrom: speedFrom == null ? this.speedFrom : speedFrom(),
    speed: speed == null ? this.speed : speed(),
    closesUnderVoice: closesUnderVoice ?? this.closesUnderVoice,
    list: list == null ? this.list : list(),
    actions: actions ?? this.actions,
    panel: panel ?? this.panel,
  );
}
