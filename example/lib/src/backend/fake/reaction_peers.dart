import 'dart:async';

import 'package:chat_scroll_view_example/src/backend/fake/chat_server_people.dart';
import 'package:chat_scroll_view_example/src/backend/fake/sync_source.dart';
import 'package:chat_scroll_view_example/src/common/model/chat_id.dart';
import 'package:content_model/content_model.dart';
import 'package:flutter/foundation.dart';

/// A message the demo's peers can react to: its server id, and whether it is
/// the user's own.
typedef ReactionPeersTarget = ({int id, bool own});

/// The peers of one demo chat reacting to its messages, by hand or on their
/// own, through the account's update log ([SyncSource$Fake.peerReacts]).
///
/// On their own ([start]) they take one [step] every [pace]: over and over a
/// peer reacts to a recent message, another joins, one changes its mind, one
/// takes its reaction off. So chips appear, counts change both ways and
/// chips go, with nobody at the other end.
final class ReactionPeers {
  /// The peers of [chatId] on [log]. [recent] answers the chat's newest
  /// messages the server stores, the newest first; the peers choose from
  /// [reactions].
  ReactionPeers({
    required this.log,
    required this.chatId,
    required this.recent,
    required this.reactions,
    this.pace = const Duration(seconds: 2),
  });

  /// The account's update log.
  final SyncSource$Fake log;

  /// The chat.
  final ChatId chatId;

  /// See [ReactionPeers.new].
  final List<ReactionPeersTarget> Function() recent;

  /// What the peers choose from.
  final List<Reaction> reactions;

  /// The time between two steps.
  final Duration pace;

  /// How many of the recent messages the peers react to on their own.
  static const int _reach = 4;

  static const int _firstPeer = ChatServerPerson.firstId + 600;

  final ValueNotifier<bool> _$running = ValueNotifier(false);
  Timer? _$timer;
  int _$step = 0;
  int _$mine = 0;

  /// Whether the peers react on their own.
  ValueListenable<bool> get running => _$running;

  static UserId _peer(int index) => UserId(_firstPeer + index);

  /// A peer reacts to the user's newest message, each time with the next
  /// reaction. False when the user has none among the recent ones.
  bool reactToOwn() {
    final own = recent().where((message) => message.own).firstOrNull;
    if (own == null) return false;
    _react(own, _peer(0), [reactions[_$mine++ % reactions.length]]);
    return true;
  }

  /// Two peers react to the user's oldest message among the recent ones: one
  /// scrolled away, for the way to an unread reaction. False when the user
  /// has none.
  bool reactToOlder() {
    final own = recent().where((message) => message.own).lastOrNull;
    if (own == null) return false;
    final set = [reactions[_$mine++ % reactions.length]];
    _react(own, _peer(0), set);
    _react(own, _peer(1), set);
    return true;
  }

  /// Fills the newest message up to [distinct] different reactions, a peer
  /// each. False for an empty chat.
  bool fill(int distinct) {
    final message = recent().firstOrNull;
    if (message == null) return false;
    final on = {
      for (final ReactionCount(:reaction)
          in log.reactionsOn(chatId, message.id)?.counts ?? const [])
        reaction,
    };
    final missing = [
      for (final reaction in reactions)
        if (!on.contains(reaction)) reaction,
    ].take(distinct - on.length);
    for (final (index, reaction) in missing.indexed) {
      _react(message, _peer(100 + on.length + index), [reaction]);
    }
    return true;
  }

  /// One turn of the peers' own play.
  void step() {
    final messages = recent().take(_reach).toList();
    if (messages.isEmpty) return;
    const turns = 4;
    final round = _$step ~/ turns;
    final message = messages[round % messages.length];
    final reaction = reactions[round % reactions.length];
    switch (_$step % turns) {
      case 0:
        _react(message, _peer(1), [reaction]);
      case 1:
        _react(message, _peer(2), [reaction]);
      case 2:
        _react(message, _peer(1), [reactions[(round + 1) % reactions.length]]);
      case _:
        _react(message, _peer(2), const []);
    }
    _$step++;
  }

  /// The peers react on their own from now on.
  void start() {
    if (_$running.value) return;
    _$running.value = true;
    step();
    _$timer = Timer.periodic(pace, (_) => step());
  }

  /// The peers stop reacting on their own; what they chose stays.
  void stop() {
    _$timer?.cancel();
    _$timer = null;
    _$running.value = false;
  }

  /// Stops the peers.
  void dispose() {
    _$timer?.cancel();
    _$running.dispose();
  }

  void _react(ReactionPeersTarget message, UserId peer, List<Reaction> set) =>
      log.peerReacts(
        chatId,
        message.id,
        peer: peer,
        reactions: set,
        toUser: message.own,
      );
}
