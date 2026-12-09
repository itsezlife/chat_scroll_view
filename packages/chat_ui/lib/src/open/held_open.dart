import 'dart:async';

import 'package:chat_ui/src/open/chat_preview.dart';
import 'package:chat_ui/src/open/held_open_policy.dart';
import 'package:flutter/widgets.dart';

/// Opens pages held: each page is pushed at the tap, so it starts preparing
/// at once, but its open transition waits at its start until the page calls
/// [HeldOpenScope.ready] or [timeout] passes. A chat then slides in with
/// its messages already laid out instead of an empty page.
///
/// One per page that opens others (a chat list), living as long as it. It
/// is also the guard against repeated taps: while an open is held or
/// sliding in, [push] refuses another, the same page or a different one,
/// and the held page refuses back ([HeldOpenPolicy]).
///
/// ```dart
/// onTap: () => opens.push(Navigator.of(context), ChatRoute(chat)),
/// // In the chat, once its first frame is ready:
/// HeldOpenScope.ready(context);
/// ```
final class HeldOpen {
  /// Opens pages held for at most [timeout].
  HeldOpen({this.timeout = HeldOpenPolicy.timeout});

  /// The longest a page's transition waits for its ready.
  final Duration timeout;

  /// Where the current open stands.
  HeldOpenPhase get phase => _$phase;
  HeldOpenPhase _$phase = HeldOpenPhase.idle;

  /// The page of the open in flight.
  HeldOpenRoute<Object?>? _$route;
  Timer? _$timeout;

  /// Pushes [route] on [navigator] with its transition held, and answers
  /// the route's result; or answers null, pushing nothing, while another
  /// open is in flight.
  Future<T?>? push<T>(NavigatorState navigator, HeldOpenRoute<T> route) {
    if (_$on(HeldOpenTrigger.open) != HeldOpenEffect.push) return null;
    _$route = route;
    route._$hold = this;
    _$timeout = Timer(timeout, () => _$on(HeldOpenTrigger.timeout));
    final popped = navigator.push(route);
    route.animation?.addStatusListener(_$onStatus);
    return popped;
  }

  /// Cancels the timeout; a page still held is released, so it never
  /// stays at its start.
  void dispose() {
    if (_$phase == HeldOpenPhase.holding) _$on(HeldOpenTrigger.timeout);
    _$timeout?.cancel();
  }

  void _$onStatus(AnimationStatus status) {
    if (status.isCompleted || status.isDismissed) {
      _$on(HeldOpenTrigger.transitionEnd);
    }
  }

  /// The page of the open in flight went away.
  void _$removed(HeldOpenRoute<Object?> route) {
    if (identical(route, _$route)) _$on(HeldOpenTrigger.transitionEnd);
  }

  /// The page of the open in flight said it is ready.
  void _$ready(HeldOpenRoute<Object?> route) {
    if (identical(route, _$route)) _$on(HeldOpenTrigger.ready);
  }

  HeldOpenEffect _$on(HeldOpenTrigger trigger) {
    final (:phase, :effect) = HeldOpenPolicy.step(_$phase, trigger);
    _$phase = phase;
    switch (effect) {
      case HeldOpenEffect.startTransition:
        _$timeout?.cancel();
        _$route?._$startTransition();
      case HeldOpenEffect.none when trigger == HeldOpenTrigger.transitionEnd:
        _$timeout?.cancel();
        _$route?.animation?.removeStatusListener(_$onStatus);
        _$route = null;
      case HeldOpenEffect.none || HeldOpenEffect.push || HeldOpenEffect.refuse:
        break;
    }
    return effect;
  }
}

/// A page route whose open transition a [HeldOpen] can hold.
///
/// Mixed into the host's own page route; pushed with [HeldOpen.push] it
/// waits at the start of its transition, and pushed any other way (a deep
/// link, a restored route) it opens as before. The page under it keeps
/// painting while it waits (as for any route not yet sliding), and the
/// held page takes the taps, so the page under it gets none.
mixin HeldOpenRoute<T> on ModalRoute<T> {
  HeldOpen? _$hold;

  bool get _$held => _$hold?._$route == this;

  @override
  TickerFuture didPush() {
    final pushed = super.didPush();
    if (_$held && _$hold?.phase == HeldOpenPhase.holding) controller?.stop();
    return pushed;
  }

  @override
  RoutePopDisposition get popDisposition => switch (_$hold) {
    final hold?
        when _$held &&
            HeldOpenPolicy.step(hold.phase, HeldOpenTrigger.back).effect ==
                HeldOpenEffect.refuse =>
      RoutePopDisposition.doNotPop,
    _ => super.popDisposition,
  };

  @override
  Widget buildPage(
    BuildContext context,
    Animation<double> animation,
    Animation<double> secondaryAnimation,
  ) => HeldOpenScope._(
    route: this,
    child: super.buildPage(context, animation, secondaryAnimation),
  );

  @override
  void dispose() {
    _$hold?._$removed(this);
    super.dispose();
  }

  void _$startTransition() {
    final controller = this.controller;
    if (!isActive || controller == null || controller.isCompleted) return;
    unawaited(controller.forward());
  }
}

/// The page of a [HeldOpenRoute]: where the page says it is ready.
final class HeldOpenScope extends InheritedWidget {
  const HeldOpenScope._({required this.route, required super.child});

  /// The route the page is the page of.
  final HeldOpenRoute<Object?> route;

  /// Says the page around [context] has its first frame ready: a held
  /// transition starts now. No change for a page that is not held, or no
  /// longer is (pushed without a hold, already opening, the root page).
  ///
  /// A chat shown as a preview hears the same call
  /// (`ChatPreviewScope.ready`): its card opens now. A page says it once,
  /// whichever way it was opened.
  static void ready(BuildContext context) {
    ChatPreviewScope.ready(context);
    final route = context.getInheritedWidgetOfExactType<HeldOpenScope>()?.route;
    if (route case final route? when route._$held) {
      route._$hold?._$ready(route);
    }
  }

  @override
  bool updateShouldNotify(HeldOpenScope oldWidget) =>
      !identical(route, oldWidget.route);
}
