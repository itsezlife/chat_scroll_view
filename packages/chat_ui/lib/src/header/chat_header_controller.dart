import 'package:chat_ui/src/header/chat_header_state.dart';
import 'package:chat_ui/src/header/header_tap_guard.dart';
import 'package:flutter/foundation.dart';

/// Hears a header go [from] one state [to] another as its search or its
/// selection starts or ends.
typedef ChatHeaderTransitionListener<A> =
    void Function(ChatHeaderState<A> from, ChatHeaderState<A> to);

/// The modes of a chat's header, with no widget: what it shows, what a
/// selection that has ended leaves on screen while it fades, and the guard
/// on its buttons. [A] is what the host's skin draws an action from.
///
/// [addListener] hears every change of [value]; [addTransitionListener] only
/// the search or the selection starting or ending, with both states, which
/// is when a skin plays an animation. A listener added twice hears once, and
/// after [dispose] every call is a silent no-op.
final class ChatHeaderController<A>
    implements ValueListenable<ChatHeaderState<A>> {
  /// A header over the chat, its search open when [searchOpen].
  ChatHeaderController({bool searchOpen = false})
    : _$value = ChatHeaderState(searchOpen: searchOpen);

  ChatHeaderState<A> _$value;
  final HeaderTapGuard _guard = HeaderTapGuard();
  final List<VoidCallback> _$listeners = [];
  final List<ChatHeaderTransitionListener<A>> _$transitionListeners = [];
  bool _$disposed = false;

  @override
  ChatHeaderState<A> get value => _$value;

  /// Whether a tap on one of the header's buttons would be dropped now.
  bool get isBusy => _guard.isBusy;

  /// Whether [dispose] ran.
  bool get isDisposed => _$disposed;

  @override
  void addListener(VoidCallback listener) {
    if (_$disposed || _$listeners.contains(listener)) return;
    _$listeners.add(listener);
  }

  @override
  void removeListener(VoidCallback listener) => _$listeners.remove(listener);

  /// Hears the search and the selection start and end, after [addListener]'s
  /// listeners.
  void addTransitionListener(ChatHeaderTransitionListener<A> listener) {
    if (_$disposed || _$transitionListeners.contains(listener)) return;
    _$transitionListeners.add(listener);
  }

  /// Stops [listener] hearing them.
  void removeTransitionListener(ChatHeaderTransitionListener<A> listener) =>
      _$transitionListeners.remove(listener);

  /// The search opened or closed.
  void setSearchOpen({required bool open}) => _set(
    ChatHeaderState(
      searchOpen: open,
      selecting: _$value.selecting,
      selection: _$value.selection,
    ),
  );

  /// The selection is [count] messages now, with [actions] on them; 0 ends
  /// it, and what it showed stays in [value] ([actions] are not read).
  void setSelection(int count, {List<A> actions = const []}) {
    final now = _$value;
    final selecting = count > 0;
    _set(
      ChatHeaderState(
        searchOpen: now.searchOpen,
        selecting: selecting,
        selection: selecting
            ? ChatHeaderSelectionState(
                count: count,
                actions: List.unmodifiable(actions),
                run: now.selecting ? now.selection.run : now.selection.run + 1,
              )
            : now.selection,
      ),
    );
  }

  /// The back button was tapped: runs [onBack], which returns whether it
  /// left the page. A burst of taps runs it once, and a back that left from
  /// the chat's own mode keeps the header shut: the page is on its way out.
  void back(Future<bool> Function() onBack) {
    if (_$disposed) return;
    _guard.run(onBack, leaves: _$value.mode == ChatHeaderMode.chat);
  }

  /// Another button was tapped: runs [action], which completes once what it
  /// opened has gone. A tap on any button meanwhile does nothing.
  void tap(Future<void> Function() action) {
    if (_$disposed) return;
    _guard.run(action);
  }

  /// Stops telling anyone.
  void dispose() {
    _$disposed = true;
    _$listeners.clear();
    _$transitionListeners.clear();
  }

  void _set(ChatHeaderState<A> next) {
    final before = _$value;
    if (_$disposed || next == before) return;
    _$value = next;
    for (final listener in List.of(_$listeners, growable: false)) {
      listener();
    }
    if (next.searchOpen == before.searchOpen &&
        next.selecting == before.selecting) {
      return;
    }
    for (final listener in List.of(_$transitionListeners, growable: false)) {
      listener(before, next);
    }
  }
}
