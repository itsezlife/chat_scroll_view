import 'dart:async';

import 'package:chat_scroll_view/chat_scroll_view.dart';
import 'package:chat_ui/src/page_down/page_down_viewport.dart';
import 'package:flutter/foundation.dart';

/// A [PageDownViewport] a test moves by hand: it sets where the list stands
/// ([isAtTail], [visibleRange]), tells its events ([emit]) and ends its
/// flights ([land], [stop]).
final class PageDownViewport$Fake implements PageDownViewport {
  @override
  final ValueNotifier<bool> isAtTail = ValueNotifier(false);

  @override
  final ValueNotifier<ChatVisibleRange?> visibleRange = ValueNotifier(null);

  /// The message of every flight asked for, in order.
  final List<int> flights = [];

  final List<ValueChanged<ChatScrollEvent>> _listeners = [];
  ({int id, Completer<void> done})? _flight;

  /// Whether anything still listens to the list's events.
  bool get isListened => _listeners.isNotEmpty;

  /// A range from [first] to [last], whose rows show whole and measure
  /// [height] in a band of [band]; [firstShown] and [lastShown] are the
  /// shares of its ends in view, [next] the row after the one the list is
  /// anchored on.
  static ChatVisibleRange rangeOf(
    int first,
    int last, {
    double firstShown = 1,
    double lastShown = 1,
    double height = 60,
    double? lastHeight,
    double band = 600,
    bool? filled,
    ChatVisibleRow? next,
  }) => (
    firstId: first,
    lastId: last,
    paintBandHeight: band,
    anyRowFillsBand: filled ?? (height >= band || (lastHeight ?? 0) >= band),
    firstRow: (id: first, visibleFraction: firstShown, height: height),
    lastRow: (
      id: last,
      visibleFraction: lastShown,
      height: lastHeight ?? height,
    ),
    anchorNextRow: next,
  );

  /// Tells [event] to the listeners.
  void emit(ChatScrollEvent event) {
    for (final listener in List.of(_listeners, growable: false)) {
      listener(event);
    }
  }

  @override
  void addScrollListener(ValueChanged<ChatScrollEvent> listener) {
    if (!_listeners.contains(listener)) _listeners.add(listener);
  }

  @override
  void removeScrollListener(ValueChanged<ChatScrollEvent> listener) =>
      _listeners.remove(listener);

  @override
  Future<void> flyToNewest(int id) {
    flights.add(id);
    final flight = _flight = (id: id, done: Completer<void>());
    emit(ChatAnimateStart(id, const Duration(milliseconds: 300)));
    return flight.done.future;
  }

  /// Ends the flight at the tail.
  void land() {
    isAtTail.value = true;
    _end();
  }

  /// Ends the flight where the list is, as a drag that stops it does.
  void stop() {
    emit(const ChatUserDragStart());
    _end();
  }

  void _end() {
    final flight = _flight;
    if (flight == null) return;
    _flight = null;
    emit(ChatAnimateEnd(flight.id, path: AnimateToPath.close));
    flight.done.complete();
  }

  /// Frees the listenables.
  void dispose() {
    isAtTail.dispose();
    visibleRange.dispose();
  }
}

/// [PageDownFrames] a test ends by hand.
final class PageDownFrames$Fake implements PageDownFrames {
  final List<VoidCallback> _callbacks = [];

  @override
  bool isBuilding = false;

  /// How many callbacks wait for the frame's end.
  int get pending => _callbacks.length;

  @override
  void afterFrame(VoidCallback callback) => _callbacks.add(callback);

  /// Ends [count] frames: each runs the callbacks asked for before it.
  void pump([int count = 1]) {
    for (var frame = 0; frame < count; frame++) {
      isBuilding = false;
      final due = [..._callbacks];
      _callbacks.clear();
      for (final callback in due) {
        callback();
      }
    }
  }
}
