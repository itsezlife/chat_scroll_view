import 'package:chat_ui/src/player/player_bar_controller.dart';
import 'package:chat_ui/src/player/player_bar_facts.dart';
import 'package:chat_ui/src/player/player_bar_notice.dart';
import 'package:chat_ui/src/player/player_bar_policy.dart';
import 'package:chat_ui/src/player/player_bar_state.dart';
import 'package:flutter/foundation.dart';
import 'package:mpx_core/mpx_core.dart' show MediaKey, SoundKind;
import 'package:mpx_player/mpx_player.dart';
import 'package:mpx_player/testing.dart';

/// A bar over a fake player, and what it told.
final class PlayerBarRig {
  PlayerBarRig({
    this.policy = PlayerBarPolicy.android,
    this.filter,
    this.mayAct,
    this.otherSpeed,
    SharedPlayer? player,
  }) : _player =
           player ?? FakeSharedPlayer(policy: SharedPlayerPolicy.$Android);

  final PlayerBarPolicy policy;
  final PlayerBarFilter? filter;
  final PlayerBarVeto? mayAct;
  final double? otherSpeed;
  final SharedPlayer _player;

  /// The fake, unless the test gave a player of its own.
  FakeSharedPlayer get player => _player as FakeSharedPlayer;

  /// The facts by item, changed by hand.
  final Map<PlaybackItemKey, FactsNotifier> facts = {};

  /// Every state the bar told, in order.
  final List<PlayerBarState> told = [];

  /// Where the user wanted to go, in order.
  final List<PlayerBarDestination> opened = [];

  /// What the user was told, in order.
  final List<PlayerBarNotice> notices = [];

  /// How often the speed menu was asked for.
  int menus = 0;

  /// What the host keeps of the hint.
  PlayerBarHintRecord hint = const PlayerBarHintRecord();

  /// What the next throw of the dice gives.
  double chance = 0;

  /// The clock.
  Duration now = Duration.zero;

  late final PlayerBarController bar = _made
    ..addListener(() => told.add(_made.value))
    ..addOpenListener(opened.add)
    ..addNoticeListener(notices.add)
    ..addSpeedMenuListener(() => menus++);

  late final PlayerBarController _made = PlayerBarController(
    player: _player,
    policy: policy,
    factsOf: factsOf,
    filter: filter,
    mayAct: mayAct,
    otherSpeed: otherSpeed,
    hint: hint,
    onHint: (record) => hint = record,
    random: () => chance,
    clock: () => now,
  );

  FactsNotifier factsOf(PlaybackItem item) => facts.putIfAbsent(
    item.key,
    () => FactsNotifier(PlayerBarFacts(sender: item.key.id)),
  );

  /// The bar while it shows.
  PlayerBarState$Shown get shown => bar.value as PlayerBarState$Shown;

  bool get isHidden => bar.value is PlayerBarState$Hidden;

  static PlaybackItem voice(
    String id, {
    Duration? length = const Duration(seconds: 10),
  }) => _item(id, SoundKind.voiceMessage, length);

  static PlaybackItem round(String id) =>
      _item(id, SoundKind.roundMessage, const Duration(seconds: 20));

  static PlaybackItem music(
    String id, {
    Duration? length = const Duration(minutes: 3),
  }) => _item(id, SoundKind.music, length);

  static PlaybackItem _item(String id, SoundKind kind, Duration? length) =>
      PlaybackItem(
        key: PlaybackItemKey('me/chat', id),
        kind: kind,
        media: MediaKey.remote(id),
        mimeType: 'audio/ogg',
        duration: length,
      );
}

/// What is known of an item, and whether anything still listens to it.
final class FactsNotifier extends ValueNotifier<PlayerBarFacts?> {
  FactsNotifier(super.value);

  bool get isListened => hasListeners;
}
