import 'package:chat_ui/src/player/player_bar_notice.dart';
import 'package:chat_ui/src/player/player_bar_speed.dart';
import 'package:chat_ui/src/player/player_bar_text.dart';
import 'package:flutter/foundation.dart';
import 'package:mpx_core/mpx_core.dart' show SoundKind, SoundPlatform;
import 'package:mpx_player/mpx_player.dart' show PlaybackOrder, PlaybackRepeat;

/// How the player bar goes to the previous and the next item.
enum PlayerBarSteps {
  /// Not at all.
  none,

  /// By a swipe over the text.
  swipe,

  /// By buttons that are always there, greyed while they lead nowhere.
  buttons,

  /// By buttons that are both gone while neither leads anywhere.
  buttonsWhenLeading,
}

/// The line that tells how far an item is.
enum PlayerBarProgress {
  /// There is none.
  none,

  /// It shows the progress.
  shown,

  /// It shows the progress, and the user moves the position with it.
  seeks,
}

/// Where a press on the player bar's text goes.
enum PlayerBarOpens {
  /// Nowhere.
  nothing,

  /// To the item in its chat.
  item,

  /// To the full player.
  player,
}

/// What the player bar's close ends.
enum PlayerBarCloses {
  /// The slot the bar shows; the other one comes back into the bar.
  shown,

  /// Both slots.
  everything,
}

/// What the user does on the player bar that a host may be asked about first.
enum PlayerBarAction {
  /// Play or pause.
  toggle,

  /// To the next item.
  next,

  /// To the previous item.
  previous,

  /// Close the bar.
  close,

  /// Open the item or the full player.
  open,
}

/// How the player bar shows and works one kind of item.
@immutable
final class PlayerBarKindRule {
  /// The rule of a kind.
  const PlayerBarKindRule({
    required this.text,
    this.speedFrom = Duration.zero,
    this.steps = PlayerBarSteps.none,
    this.orders = const [],
    this.repeats = const [],
    this.hasVolume = false,
    this.progress = PlayerBarProgress.shown,
    this.opens = PlayerBarOpens.item,
    this.opensElsewhere = PlayerBarOpens.item,
    this.hoverOpens,
  });

  /// How it is named.
  final PlayerBarTextRule text;

  /// The shortest item with a speed button, zero for every one; null for no
  /// button. An item whose length is not known has none unless this is zero.
  final Duration? speedFrom;

  /// How the user goes to its neighbours.
  final PlayerBarSteps steps;

  /// What the menu of the order button offers, the normal order aside: choosing
  /// the active one again goes back to it. Empty for no button.
  final List<PlaybackOrder> orders;

  /// What the repeat button goes through; empty for no button.
  final List<PlaybackRepeat> repeats;

  /// Whether the bar has the app's own volume.
  final bool hasVolume;

  /// The line that tells how far it is.
  final PlayerBarProgress progress;

  /// Where a press on its text goes.
  final PlayerBarOpens opens;

  /// The same for an item of another account.
  final PlayerBarOpens opensElsewhere;

  /// How long a pointer rests on the text until the full player is asked for;
  /// null for never.
  final Duration? hoverOpens;

  /// This rule with some parts replaced.
  PlayerBarKindRule copyWith({
    PlayerBarTextRule? text,
    Duration? Function()? speedFrom,
    PlayerBarSteps? steps,
    List<PlaybackOrder>? orders,
    List<PlaybackRepeat>? repeats,
    bool? hasVolume,
    PlayerBarProgress? progress,
    PlayerBarOpens? opens,
    PlayerBarOpens? opensElsewhere,
    Duration? Function()? hoverOpens,
  }) => PlayerBarKindRule(
    text: text ?? this.text,
    speedFrom: speedFrom == null ? this.speedFrom : speedFrom(),
    steps: steps ?? this.steps,
    orders: orders ?? this.orders,
    repeats: repeats ?? this.repeats,
    hasVolume: hasVolume ?? this.hasVolume,
    progress: progress ?? this.progress,
    opens: opens ?? this.opens,
    opensElsewhere: opensElsewhere ?? this.opensElsewhere,
    hoverOpens: hoverOpens == null ? this.hoverOpens : hoverOpens(),
  );

  @override
  bool operator ==(Object other) =>
      other is PlayerBarKindRule &&
      other.text == text &&
      other.speedFrom == speedFrom &&
      other.steps == steps &&
      listEquals(other.orders, orders) &&
      listEquals(other.repeats, repeats) &&
      other.hasVolume == hasVolume &&
      other.progress == progress &&
      other.opens == opens &&
      other.opensElsewhere == opensElsewhere &&
      other.hoverOpens == hoverOpens;

  @override
  int get hashCode => Object.hash(
    text,
    speedFrom,
    steps,
    Object.hashAll(orders),
    Object.hashAll(repeats),
    hasVolume,
    progress,
    opens,
    opensElsewhere,
    hoverOpens,
  );
}

/// How the user moves the position on the player bar's line. Nothing is heard
/// while the line is held.
@immutable
final class PlayerBarSeekRule {
  /// The rule.
  const PlayerBarSeekRule({
    this.isLive = false,
    this.playsAfter = false,
    this.endGap = Duration.zero,
  });

  /// Whether the item follows the finger, not only its release.
  final bool isLive;

  /// Whether a paused item plays once the line is let go.
  final bool playsAfter;

  /// How far before its end the item is moved at most, so that it does not
  /// end under the finger.
  final Duration endGap;

  @override
  bool operator ==(Object other) =>
      other is PlayerBarSeekRule &&
      other.isLive == isLive &&
      other.playsAfter == playsAfter &&
      other.endGap == endGap;

  @override
  int get hashCode => Object.hash(isLive, playsAfter, endGap);
}

/// Which gesture opens a button's menu, beside the tap that does.
enum PlayerBarMenuGesture {
  /// Only that tap.
  none,

  /// Holding the button.
  hold,

  /// Resting a pointer on it.
  hover,
}

/// The speed button and its menu.
@immutable
final class PlayerBarSpeedRule {
  /// The rule.
  const PlayerBarSpeedRule({
    required this.tap,
    required this.menu,
    required this.steps,
    this.slider,
    this.notices = const PlayerBarSpeedNotices$None(),
    this.hint,
  });

  /// What a press on the button does.
  final PlayerBarSpeedTap tap;

  /// What opens the menu.
  final PlayerBarMenuGesture menu;

  /// The menu's steps, in order.
  final List<double> steps;

  /// The menu's slider, or null.
  final PlayerBarSpeedSlider? slider;

  /// What a change tells the user.
  final PlayerBarSpeedNotices notices;

  /// When a press on the button also tells that holding it offers more; null
  /// for never.
  final PlayerBarHintRule? hint;

  /// This rule with some parts replaced.
  PlayerBarSpeedRule copyWith({
    PlayerBarSpeedTap? tap,
    PlayerBarMenuGesture? menu,
    List<double>? steps,
    PlayerBarSpeedSlider? Function()? slider,
    PlayerBarSpeedNotices? notices,
    PlayerBarHintRule? Function()? hint,
  }) => PlayerBarSpeedRule(
    tap: tap ?? this.tap,
    menu: menu ?? this.menu,
    steps: steps ?? this.steps,
    slider: slider == null ? this.slider : slider(),
    notices: notices ?? this.notices,
    hint: hint == null ? this.hint : hint(),
  );
}

/// What a user has seen of the hint beside the speed button; the host keeps
/// it.
@immutable
final class PlayerBarHintRecord {
  /// [taps] on the button and [shown] hints so far.
  const PlayerBarHintRecord({this.taps = 0, this.shown = 0});

  /// How often the button was pressed.
  final int taps;

  /// How often the hint was shown.
  final int shown;

  @override
  bool operator ==(Object other) =>
      other is PlayerBarHintRecord &&
      other.taps == taps &&
      other.shown == shown;

  @override
  int get hashCode => Object.hash(taps, shown);

  @override
  String toString() => 'PlayerBarHintRecord(taps: $taps, shown: $shown)';
}

/// When a press on the speed button tells that holding it offers more.
@immutable
final class PlayerBarHintRule {
  /// The rule.
  const PlayerBarHintRule({
    this.fromTap = 1,
    this.most = 1,
    this.chance = 1,
    this.quietFor = Duration.zero,
  });

  /// The first press, of all ever, it may follow.
  final int fromTap;

  /// How often it is shown in all.
  final int most;

  /// How likely a press shows it, from 0 to 1.
  final double chance;

  /// How long the button was left alone before the press: not in the middle of
  /// a burst.
  final Duration quietFor;

  @override
  bool operator ==(Object other) =>
      other is PlayerBarHintRule &&
      other.fromTap == fromTap &&
      other.most == most &&
      other.chance == chance &&
      other.quietFor == quietFor;

  @override
  int get hashCode => Object.hash(fromTap, most, chance, quietFor);
}

/// The player bar's rules, each a value a host may replace.
@immutable
final class PlayerBarPolicy {
  /// The rules.
  const PlayerBarPolicy({
    required this.voice,
    required this.round,
    required this.music,
    required this.speed,
    this.orderMenu = PlayerBarMenuGesture.hover,
    this.seek = const PlayerBarSeekRule(),
    this.closes = PlayerBarCloses.shown,
    this.asks = const {PlayerBarAction.close, PlayerBarAction.open},
    this.loadingAfter,
  });

  /// The preset of [platform]; [hasTouch] is whether the user works it by
  /// touch, as on a phone's browser.
  factory PlayerBarPolicy.of(SoundPlatform platform, {bool hasTouch = false}) =>
      switch (platform) {
        SoundPlatform.android => android,
        SoundPlatform.ios => ios,
        SoundPlatform.desktop => desktop,
        SoundPlatform.web => hasTouch ? webTouch : web,
      };

  /// Android.
  static const PlayerBarPolicy android = PlayerBarPolicy(
    voice: PlayerBarKindRule(text: PlayerBarTextRule$Android()),
    round: PlayerBarKindRule(text: PlayerBarTextRule$Android()),
    music: PlayerBarKindRule(
      text: PlayerBarTextRule$Android(),
      speedFrom: Duration(minutes: 10),
      opens: PlayerBarOpens.player,
      opensElsewhere: PlayerBarOpens.player,
    ),
    speed: PlayerBarSpeedRule(
      tap: PlayerBarSpeedTap$Cycle([1, 1.5, 2], countsUp: true),
      menu: PlayerBarMenuGesture.hold,
      steps: [0.5, 1, 1.2, 1.5, 1.7, 2],
      slider: PlayerBarSpeedSlider(0.2, 3),
      notices: PlayerBarSpeedNotices$Android(),
      hint: PlayerBarHintRule(
        most: 3,
        chance: 0.2,
        quietFor: Duration(milliseconds: 300),
      ),
    ),
  );

  /// iOS.
  static const PlayerBarPolicy ios = PlayerBarPolicy(
    voice: PlayerBarKindRule(
      text: PlayerBarTextRule$Ios(),
      steps: PlayerBarSteps.swipe,
    ),
    round: PlayerBarKindRule(
      text: PlayerBarTextRule$Ios(),
      steps: PlayerBarSteps.swipe,
      progress: PlayerBarProgress.none,
    ),
    music: PlayerBarKindRule(
      text: PlayerBarTextRule$Ios(),
      speedFrom: Duration(minutes: 10),
      steps: PlayerBarSteps.swipe,
      opens: PlayerBarOpens.player,
      opensElsewhere: PlayerBarOpens.player,
    ),
    speed: PlayerBarSpeedRule(
      tap: PlayerBarSpeedTap$Cycle([0.5, 1, 1.5, 2]),
      menu: PlayerBarMenuGesture.hold,
      steps: [0.5, 1, 1.5, 2],
      slider: PlayerBarSpeedSlider(0.2, 2.5),
      notices: PlayerBarSpeedNotices$Ios(),
      hint: PlayerBarHintRule(fromTap: 3),
    ),
    asks: {
      PlayerBarAction.toggle,
      PlayerBarAction.next,
      PlayerBarAction.previous,
      PlayerBarAction.close,
      PlayerBarAction.open,
    },
    loadingAfter: Duration(milliseconds: 100),
  );

  /// The desktop.
  static const PlayerBarPolicy desktop = PlayerBarPolicy(
    voice: PlayerBarKindRule(
      text: PlayerBarTextRule$Desktop(),
      steps: PlayerBarSteps.buttonsWhenLeading,
      hasVolume: true,
      progress: PlayerBarProgress.none,
    ),
    round: PlayerBarKindRule(
      text: PlayerBarTextRule$Desktop(),
      steps: PlayerBarSteps.buttonsWhenLeading,
      hasVolume: true,
      progress: PlayerBarProgress.none,
    ),
    music: PlayerBarKindRule(
      text: PlayerBarTextRule$Desktop(),
      speedFrom: Duration(minutes: 20),
      steps: PlayerBarSteps.buttonsWhenLeading,
      orders: [PlaybackOrder.reversed, PlaybackOrder.shuffled],
      repeats: [PlaybackRepeat.off, PlaybackRepeat.one, PlaybackRepeat.all],
      hasVolume: true,
      progress: PlayerBarProgress.seeks,
      opens: PlayerBarOpens.nothing,
      hoverOpens: Duration(milliseconds: 300),
    ),
    speed: PlayerBarSpeedRule(
      tap: PlayerBarSpeedTap$Switch(),
      menu: PlayerBarMenuGesture.hover,
      steps: [0.5, 1, 1.2, 1.5, 1.7, 2],
      slider: PlayerBarSpeedSlider(
        0.5,
        2.5,
        sticksTo: [0.8, 1, 1.2, 1.5, 1.7, 2, 2.2],
        settlesAfter: Duration(seconds: 1),
      ),
    ),
    seek: PlayerBarSeekRule(playsAfter: true),
    loadingAfter: Duration.zero,
  );

  /// A browser with a pointer.
  static const PlayerBarPolicy web = PlayerBarPolicy(
    voice: _webRule,
    round: _webRule,
    music: _webMusic,
    speed: _webSpeed,
    seek: _webSeek,
    closes: PlayerBarCloses.everything,
  );

  /// A browser worked by touch: the device's keys change the volume.
  static const PlayerBarPolicy webTouch = PlayerBarPolicy(
    voice: _webTouchRule,
    round: _webTouchRule,
    music: _webTouchMusic,
    speed: _webSpeed,
    seek: _webSeek,
    closes: PlayerBarCloses.everything,
  );

  static const PlayerBarKindRule _webRule = PlayerBarKindRule(
    text: PlayerBarTextRule$Web(),
    steps: PlayerBarSteps.buttons,
    hasVolume: true,
    progress: PlayerBarProgress.seeks,
  );

  static const PlayerBarKindRule _webTouchRule = PlayerBarKindRule(
    text: PlayerBarTextRule$Web(),
    steps: PlayerBarSteps.buttons,
    progress: PlayerBarProgress.seeks,
  );

  static const PlayerBarKindRule _webMusic = PlayerBarKindRule(
    text: PlayerBarTextRule$Web(),
    steps: PlayerBarSteps.buttons,
    repeats: _webRepeats,
    hasVolume: true,
    progress: PlayerBarProgress.seeks,
  );

  static const PlayerBarKindRule _webTouchMusic = PlayerBarKindRule(
    text: PlayerBarTextRule$Web(),
    steps: PlayerBarSteps.buttons,
    repeats: _webRepeats,
    progress: PlayerBarProgress.seeks,
  );

  static const List<PlaybackRepeat> _webRepeats = [
    PlaybackRepeat.off,
    PlaybackRepeat.all,
    PlaybackRepeat.one,
  ];

  static const PlayerBarSpeedRule _webSpeed = PlayerBarSpeedRule(
    tap: PlayerBarSpeedTap$Menu(),
    menu: PlayerBarMenuGesture.none,
    steps: [0.5, 1, 1.5, 2],
  );

  static const PlayerBarSeekRule _webSeek = PlayerBarSeekRule(
    isLive: true,
    endGap: Duration(milliseconds: 100),
  );

  /// A voice message.
  final PlayerBarKindRule voice;

  /// A round video.
  final PlayerBarKindRule round;

  /// Music.
  final PlayerBarKindRule music;

  /// The speed button and its menu.
  final PlayerBarSpeedRule speed;

  /// Which gesture opens the menu of the order button, beside a press.
  final PlayerBarMenuGesture orderMenu;

  /// How the line moves the position.
  final PlayerBarSeekRule seek;

  /// What the close ends.
  final PlayerBarCloses closes;

  /// What the host is asked about first.
  final Set<PlayerBarAction> asks;

  /// How long an item loads until the bar says so; null for never.
  final Duration? loadingAfter;

  /// The rule of an item of [kind].
  PlayerBarKindRule kindOf(SoundKind kind) => switch (kind) {
    SoundKind.music => music,
    SoundKind.roundMessage => round,
    _ => voice,
  };

  /// These rules with some parts replaced.
  PlayerBarPolicy copyWith({
    PlayerBarKindRule? voice,
    PlayerBarKindRule? round,
    PlayerBarKindRule? music,
    PlayerBarSpeedRule? speed,
    PlayerBarMenuGesture? orderMenu,
    PlayerBarSeekRule? seek,
    PlayerBarCloses? closes,
    Set<PlayerBarAction>? asks,
    Duration? Function()? loadingAfter,
  }) => PlayerBarPolicy(
    voice: voice ?? this.voice,
    round: round ?? this.round,
    music: music ?? this.music,
    speed: speed ?? this.speed,
    orderMenu: orderMenu ?? this.orderMenu,
    seek: seek ?? this.seek,
    closes: closes ?? this.closes,
    asks: asks ?? this.asks,
    loadingAfter: loadingAfter == null ? this.loadingAfter : loadingAfter(),
  );
}
