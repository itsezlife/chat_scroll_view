import 'package:chat_scroll_view/chat_scroll_view.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/scheduler.dart';

/// The list a page-down control reads and moves.
abstract interface class PageDownViewport {
  /// The viewport of a chat's scroll [controller].
  const factory PageDownViewport.of(ChatScrollController controller) =
      PageDownViewport$Controller;

  /// Whether the newest message stands at the viewport's bottom. It may
  /// flicker near the tail while rows settle.
  ValueListenable<bool> get isAtTail;

  /// The rows on screen, or null before the first layout.
  ValueListenable<ChatVisibleRange?> get visibleRange;

  /// Hears the viewport's drags, flings and flights.
  void addScrollListener(ValueChanged<ChatScrollEvent> listener);

  /// Stops hearing them.
  void removeScrollListener(ValueChanged<ChatScrollEvent> listener);

  /// Flies to the newest message [id], without a highlight; completes when
  /// the flight ends, cancelled or not.
  Future<void> flyToNewest(int id);
}

/// A [PageDownViewport] over a [ChatScrollController].
final class PageDownViewport$Controller implements PageDownViewport {
  /// The viewport of [controller], which stays the host's.
  const PageDownViewport$Controller(this.controller);

  /// The chat's scroll controller.
  final ChatScrollController controller;

  @override
  ValueListenable<bool> get isAtTail => controller.isAtTail;

  @override
  ValueListenable<ChatVisibleRange?> get visibleRange =>
      controller.visibleRange;

  @override
  void addScrollListener(ValueChanged<ChatScrollEvent> listener) =>
      controller.addScrollListener(listener);

  @override
  void removeScrollListener(ValueChanged<ChatScrollEvent> listener) =>
      controller.removeScrollListener(listener);

  @override
  Future<void> flyToNewest(int id) => controller.animateTo(
    id,
    highlight: false,
    loadPolicy: AnimateToLoadPolicy.preferBuilt,
  );
}

/// The frames a page-down control waits on: layout publishes where the list
/// stands frame by frame, and a decision taken on one frame may not hold on
/// the next.
abstract interface class PageDownFrames {
  /// The app's own frames.
  const factory PageDownFrames.scheduler() = PageDownFrames$Scheduler;

  /// Whether a frame is being built or laid out now: listeners that rebuild
  /// widgets wait for its end.
  bool get isBuilding;

  /// Runs [callback] once at the end of this frame, or of the next one when
  /// none is running. Asks for no frame.
  void afterFrame(VoidCallback callback);
}

/// The [PageDownFrames] of the scheduler binding.
final class PageDownFrames$Scheduler implements PageDownFrames {
  /// The app's own frames.
  const PageDownFrames$Scheduler();

  @override
  bool get isBuilding =>
      SchedulerBinding.instance.schedulerPhase ==
      SchedulerPhase.persistentCallbacks;

  @override
  void afterFrame(VoidCallback callback) =>
      SchedulerBinding.instance.addPostFrameCallback(
        (_) => callback(),
        debugLabel: 'PageDownFrames.afterFrame',
      );
}
