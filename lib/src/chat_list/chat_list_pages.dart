import 'package:chat_scroll_view/src/chat_list/chat_list_controller.dart';
import 'package:chat_scroll_view/src/chat_list/chat_list_scope.dart';
import 'package:chat_scroll_view/src/chat_list/chat_swipe_action.dart';
import 'package:content_model/content_model.dart' show ChatFilters;
import 'package:flutter/foundation.dart' show ValueChanged, listEquals;

/// The pages of a chat list that pages between folders: "All chats" and
/// the user's chat filters, one [ChatListController] per page, and the one
/// shown ([current]). Headless: a pager and a tab strip are one skin over
/// it, and a host's own tabs another.
///
/// ## Pages
///
/// [scopes] are the pages in order: [first] (the main list), then each of
/// the user's filters ([showFilters], in the filters' order). A list whose
/// [first] is not the main list (the archive's own page) has no other
/// page. A filter that goes takes its page and its controller with it; the
/// current page gone, the first is shown.
///
/// ## A controller per page
///
/// Each page has its own controller ([controllerOf]), made by the host's
/// `create` the first time the page is asked for and kept until its page
/// goes or [dispose]: each keeps its own offset, so a page shown again
/// starts where the user left it, and its own archive row, swipe and lift.
/// The host makes them all alike (the same opens, the same commands), each
/// for its scope. [swipeAction] sets the user's swipe action on all of
/// them.
///
/// ## Selection and back
///
/// Selection is a page's: [select] ends the selection of the page it
/// leaves. [backStep] is what a back does: with chats selected on the
/// current page it ends the selection; on any page but the first it shows
/// the first; else it is the host's page's. [back] carries it out.
///
/// | Trigger | Current | The page left |
/// | --- | --- | --- |
/// | [select] another page | that page | its selection ended |
/// | [select] the current page | unchanged (false) | — |
/// | [showFilters] without the current filter | [first] | its controller disposed |
/// | [back] with chats selected | unchanged | — (selection ended) |
/// | [back] on a page but the first | [first] | its selection ended |
///
/// ## Listeners
///
/// Typed channels: registering the same callback twice is a no-op; each is
/// notified from a snapshot.
///
/// | Channel | Payload | When |
/// | --- | --- | --- |
/// | [addCurrentListener] | the page shown | [select], [back] or [showFilters] changed it |
/// | [addScopesListener] | the pages | [showFilters] changed them (added, removed, reordered) |
///
/// After [dispose] every call is a silent no-op.
final class ChatListPages {
  /// The pages of a list starting at [first], with [filters]' pages after
  /// it when [first] is the main list; [create] makes a page's controller.
  ChatListPages({
    required ChatListController Function(ChatListScope scope) create,
    this.first = ChatListScope.main,
    ChatFilters filters = ChatFilters.empty,
  }) : _$create = create {
    _$scopes = _scopesOf(filters);
  }

  /// The first page: the main list ("All chats"), or the only page of a
  /// list that does not page (the archive).
  final ChatListScope first;

  final ChatListController Function(ChatListScope scope) _$create;
  late List<ChatListScope> _$scopes;
  int _$index = 0;
  final Map<ChatListScope, ChatListController> _$controllers = {};
  ChatSwipeAction? _$swipeAction;
  bool _$swipeActionSet = false;
  bool _$disposed = false;
  final List<ValueChanged<ChatListScope>> _$currentListeners = [];
  final List<ValueChanged<List<ChatListScope>>> _$scopesListeners = [];

  /// Whether [dispose] ran.
  bool get isDisposed => _$disposed;

  // --- Pages ----------------------------------------------------------------

  /// The pages, [first] first.
  List<ChatListScope> get scopes => _$scopes;

  /// Whether there is more than one page: the tabs show.
  bool get paged => _$scopes.length > 1;

  /// Where the page shown is among [scopes].
  int get index => _$index;

  /// The page shown.
  ChatListScope get current => _$scopes[_$index];

  /// The controller of the page shown.
  ChatListController get controller => _controllerAt(_$index);

  /// The controller of [scope]'s page, made on the first ask; null for a
  /// scope that is not a page.
  ChatListController? controllerOf(ChatListScope scope) {
    final at = _$scopes.indexOf(scope);
    return at < 0 ? null : _controllerAt(at);
  }

  /// The controller of the page at [index] among [scopes].
  ChatListController controllerAt(int index) => _controllerAt(index);

  ChatListController _controllerAt(int index) {
    final scope = _$scopes[index];
    return _$controllers[scope] ??= () {
      final controller = _$create(scope);
      if (_$swipeActionSet) controller.swipeAction = _$swipeAction;
      // Asked after [dispose]: a controller whose calls are no-ops.
      if (_$disposed) controller.dispose();
      return controller;
    }();
  }

  List<ChatListScope> _scopesOf(ChatFilters filters) => [
    first,
    if (first == ChatListScope.main)
      for (final id in filters.ids) ChatListScope.filter(id),
  ];

  /// The user's filters changed: their pages follow them, in their order.
  /// Nothing changes for a list whose [first] is not the main list.
  void showFilters(ChatFilters filters) {
    if (_$disposed) return;
    final next = _scopesOf(filters);
    if (listEquals(next, _$scopes)) return;
    final shown = current;
    _$scopes = List.unmodifiable(next);
    final kept = _$scopes.indexOf(shown);
    _$index = kept < 0 ? 0 : kept;
    final gone = [
      for (final scope in _$controllers.keys)
        if (!_$scopes.contains(scope)) scope,
    ];
    for (final scope in gone) {
      _$controllers.remove(scope)?.dispose();
    }
    _notify(_$scopesListeners, _$scopes);
    if (kept < 0) _notify(_$currentListeners, current);
  }

  /// Hears each change of [scopes].
  void addScopesListener(ValueChanged<List<ChatListScope>> listener) =>
      _add(_$scopesListeners, listener);

  /// Stops [listener] hearing [scopes].
  void removeScopesListener(ValueChanged<List<ChatListScope>> listener) =>
      _$scopesListeners.remove(listener);

  // --- The page shown -------------------------------------------------------

  /// Shows [scope]'s page; the selection of the page left ends. False when
  /// it is shown already or is not a page.
  bool select(ChatListScope scope) {
    final at = _$scopes.indexOf(scope);
    return at >= 0 && selectAt(at);
  }

  /// Shows the page at [index] (see [select]).
  bool selectAt(int index) {
    if (_$disposed ||
        index < 0 ||
        index >= _$scopes.length ||
        index == _$index) {
      return false;
    }
    _$controllers[current]?.clearSelection();
    _$index = index;
    _notify(_$currentListeners, current);
    return true;
  }

  /// Hears each change of [current].
  void addCurrentListener(ValueChanged<ChatListScope> listener) =>
      _add(_$currentListeners, listener);

  /// Stops [listener] hearing [current].
  void removeCurrentListener(ValueChanged<ChatListScope> listener) =>
      _$currentListeners.remove(listener);

  // --- Back -----------------------------------------------------------------

  /// What a back does now (see the class docs).
  ChatListBackStep get backStep {
    if (_$controllers[current]?.selecting ?? false) {
      return ChatListBackStep.endSelection;
    }
    return _$index == 0 ? ChatListBackStep.leave : ChatListBackStep.allChats;
  }

  /// Takes a back: carries out [backStep] and answers whether the pages
  /// took it (false: the host's page's to handle).
  bool back() {
    if (_$disposed) return false;
    switch (backStep) {
      case ChatListBackStep.endSelection:
        controller.clearSelection();
        return true;
      case ChatListBackStep.allChats:
        return selectAt(0);
      case ChatListBackStep.leave:
        return false;
    }
  }

  // --- Swipe action ---------------------------------------------------------

  /// Sets the user's swipe action on every page's controller, and on those
  /// made later.
  set swipeAction(ChatSwipeAction? action) {
    if (_$disposed) return;
    _$swipeAction = action;
    _$swipeActionSet = true;
    for (final controller in _$controllers.values) {
      controller.swipeAction = action;
    }
  }

  // --- Listeners ------------------------------------------------------------

  void _add<T>(List<T> listeners, T listener) {
    if (_$disposed || listeners.contains(listener)) return;
    listeners.add(listener);
  }

  void _notify<T>(List<ValueChanged<T>> listeners, T value) {
    for (final listener in List.of(listeners, growable: false)) {
      listener(value);
    }
  }

  /// Disposes every page's controller and drops every listener; later
  /// calls are silent no-ops (a controller asked for then is a disposed
  /// one). Idempotent.
  void dispose() {
    if (_$disposed) return;
    _$disposed = true;
    for (final controller in _$controllers.values) {
      controller.dispose();
    }
    _$currentListeners.clear();
    _$scopesListeners.clear();
  }
}
