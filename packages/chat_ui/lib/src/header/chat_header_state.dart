import 'package:flutter/foundation.dart';

/// What a chat's header shows: the chat, the search or the message
/// selection.
enum ChatHeaderMode {
  /// The chat's back, avatar and title, search and more options.
  chat,

  /// The search field across the bar, after the back.
  search,

  /// An X, the count of selected messages and the actions on them.
  selection,
}

/// The message selection as a header shows it.
@immutable
final class ChatHeaderSelectionState<A> {
  /// [count] messages with [actions] on them, in the selection number [run].
  const ChatHeaderSelectionState({
    this.count = 0,
    this.actions = const [],
    this.run = 0,
  });

  /// How many messages are selected.
  final int count;

  /// The actions on them, in order.
  final List<A> actions;

  /// Which selection it is, counted from 1 (0 before the first): the actions
  /// of a new one come in together, those of the same one by one.
  final int run;

  @override
  bool operator ==(Object other) =>
      other is ChatHeaderSelectionState<A> &&
      other.count == count &&
      other.run == run &&
      listEquals(other.actions, actions);

  @override
  int get hashCode => Object.hash(count, run, Object.hashAll(actions));

  @override
  String toString() =>
      'ChatHeaderSelectionState(count: $count, actions: $actions, run: $run)';
}

/// What a chat's header shows, whatever draws it.
@immutable
final class ChatHeaderState<A> {
  /// A header over a chat whose search is open or not ([searchOpen]) and
  /// whose messages are being selected or not ([selecting]).
  const ChatHeaderState({
    this.searchOpen = false,
    this.selecting = false,
    this.selection = const ChatHeaderSelectionState(),
  });

  /// Whether the search is open; it stays so under a selection.
  final bool searchOpen;

  /// Whether messages are selected.
  final bool selecting;

  /// The selection to draw. Once it has ended it stays as it last was, for
  /// the count and the actions to fade out unchanged.
  final ChatHeaderSelectionState<A> selection;

  /// What the header shows: the selection over the search over the chat.
  ChatHeaderMode get mode => switch ((selecting, searchOpen)) {
    (true, _) => ChatHeaderMode.selection,
    (false, true) => ChatHeaderMode.search,
    (false, false) => ChatHeaderMode.chat,
  };

  @override
  bool operator ==(Object other) =>
      other is ChatHeaderState<A> &&
      other.searchOpen == searchOpen &&
      other.selecting == selecting &&
      other.selection == selection;

  @override
  int get hashCode => Object.hash(searchOpen, selecting, selection);

  @override
  String toString() =>
      'ChatHeaderState(${mode.name}, searchOpen: $searchOpen, $selection)';
}
