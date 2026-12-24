import 'package:chat_scroll_view/chat_scroll_view.dart' show ReactionChipPerson;
import 'package:chat_ui/src/reactions/reactors_state.dart';
import 'package:content_model/content_model.dart';
import 'package:control/control.dart';
import 'package:flutter/foundation.dart' show immutable;

/// Who reacted to one message: what the message menu and its chips offer of
/// it, and the lists themselves. Rules only; `ReactorsPage` and
/// `ReactorsPopup` draw them.
///
/// | Offered | When |
/// | --- | --- |
/// | a row in the message menu ([hasMenuRow]) | a group's message with reactions, its list readable |
/// | a popup from a chip ([opensFrom]) | a direct chat's always, a group's while the list is readable, a channel's never |
/// | tabs on the menu's page ([hasTabs]) | more than [tabsFrom] reactions of more than one kind |
///
/// A direct chat has no row: its chips show who reacted already.
@immutable
final class MessageReactors {
  /// The reactors of [message] in [chat], which shows [reactions].
  const MessageReactors({
    required this.source,
    required this.chat,
    required this.message,
    required this.reactions,
    required this.kind,
  });

  /// More reactions than this, of more than one kind, are parted by tabs.
  static const int tabsFrom = 10;

  /// Asked for the lists.
  final ReactorsSource source;

  /// The chat.
  final CachedChatId chat;

  /// The message, by its server id.
  final int message;

  /// What the message shows.
  final MessageReactions reactions;

  /// The chat's kind.
  final ChatKind kind;

  /// Whether the message menu has a row that opens the page.
  bool get hasMenuRow =>
      !reactions.isEmpty && reactions.canSeeList && kind == ChatKind.group;

  /// Whether the chip of [reaction] opens who chose it.
  bool opensFrom(Reaction reaction) =>
      reactions.countOf(reaction) != null &&
      switch (kind) {
        ChatKind.direct => true,
        ChatKind.group => reactions.canSeeList,
        ChatKind.channel => false,
      };

  /// Whether the page has a tab for each reaction beside everyone's.
  bool get hasTabs => reactions.total > tabsFrom && reactions.counts.length > 1;

  /// How many reacted: with [only], or at all.
  int countOf(Reaction? only) => switch (only) {
    final only? => reactions.countOf(only)?.count ?? 0,
    null => reactions.total,
  };

  /// Whose [reactor] is, as the chips say it.
  ReactionChipPerson personOf(Reactor reactor) => switch (kind) {
    _ when reactor.mine => const ReactionChipPerson.me(),
    ChatKind.direct => const ReactionChipPerson.peer(),
    _ => ReactionChipPerson.member(reactor.user),
  };

  /// The list of everyone, or of who chose [only]. The caller disposes it.
  ReactorsController list({Reaction? only}) =>
      ReactorsController(of: this, only: only);
}

/// One list of who reacted to a message, read page by page.
///
/// It starts with the message's recent reactors when they are the whole
/// list, and then asks nothing. [load] asks for the next page; one that
/// comes while a page is on its way is dropped. A page that fails keeps what
/// was read, and the next [load] asks for it again.
final class ReactorsController extends StateController<ReactorsState>
    with DroppableControllerHandler {
  /// The list [of] a message's reactors, those who chose [only] when given.
  ReactorsController({required MessageReactors of, Reaction? only})
    : _of = of,
      super(
        initialState: ReactorsState.initial(
          data: _seedOf(of, only),
          message: 'Reactors of message ${of.message} of chat ${of.chat}',
        ),
      );

  /// How many a page of everyone holds.
  static const int pageOfAll = 100;

  /// How many a page of one reaction holds.
  static const int pageOfOne = 50;

  final MessageReactors _of;

  static ReactorsStateEntity _seedOf(MessageReactors of, Reaction? only) {
    final count = of.countOf(only);
    final recent = [
      for (final reactor in of.reactions.recent.reversed)
        if (only == null || reactor.reaction == only) reactor,
    ];
    return recent.length == count
        ? ReactorsStateEntity(
            only: only,
            expected: count,
            reactors: List.unmodifiable(recent),
            hasMore: false,
          )
        : ReactorsStateEntity(only: only, expected: count);
  }

  /// Asks for the next page; nothing once the list is whole.
  Future<void> load() async {
    if (isDisposed || !state.data.hasMore) return;
    final MessageReactors(:source, :chat, :message) = _of;
    await handle(
      () async {
        final data = state.data;
        setState(
          ReactorsState.processing(
            data: data,
            message:
                'Reading the reactors of message $message of chat $chat '
                'after ${data.reactors.length}',
          ),
        );
        final page = await source.page(
          chat,
          message,
          limit: data.only == null ? pageOfAll : pageOfOne,
          only: data.only,
          cursor: data.cursor,
        );
        if (isDisposed) return;
        final next = data.withPage(page);
        setState(
          ReactorsState.idle(
            data: next,
            message:
                'Read ${next.reactors.length} of ${next.expected} reactors '
                'of message $message of chat $chat',
          ),
        );
      },
      error: (error, _) async {
        if (isDisposed) return;
        setState(
          ReactorsState.failed(
            data: state.data,
            message:
                'Failed to read the reactors of message $message of chat '
                '$chat',
            error: error,
          ),
        );
      },
      name: 'load',
      meta: {'chat': '$chat', 'message': message},
    );
  }
}

/// The lists of one message's reactors while they are looked at: each made
/// at its first ask and kept, so a tab opened again shows what it read.
final class ReactorsLists {
  /// The lists [of] a message's reactors.
  ReactorsLists(this.of);

  /// Whose lists.
  final MessageReactors of;

  final Map<Reaction?, ReactorsController> _$lists = {};
  var _$disposed = false;

  /// Everyone's list, or that of those who chose [only]; its first page is
  /// asked for as it is made. After [dispose] a list keeps what it read, and
  /// a new one asks for nothing.
  ReactorsController listOf(Reaction? only) => _$lists.putIfAbsent(only, () {
    final list = of.list(only: only);
    _$disposed ? list.dispose() : list.load().ignore();
    return list;
  });

  /// Lets go of every list; a menu on its way out may still draw them.
  void dispose() {
    if (_$disposed) return;
    _$disposed = true;
    for (final list in _$lists.values) {
      list.dispose();
    }
  }
}
