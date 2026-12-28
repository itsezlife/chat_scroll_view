import 'package:chat_ui/src/view_once/skin/view_once_frame.dart';
import 'package:chat_ui/src/view_once/skin/view_once_slots.dart';
import 'package:chat_ui/src/view_once/skin/view_once_style.dart';
import 'package:chat_ui/src/view_once/view_once_controller.dart';
import 'package:chat_ui/src/view_once/view_once_request.dart';
import 'package:chat_ui/src/view_once/view_once_state.dart';
import 'package:flutter/widgets.dart';

/// The view-once surface a widget is on: its item, its look and how far it
/// has come.
class ViewOnceScope extends InheritedWidget {
  /// Tells [child] of the surface of [request].
  const ViewOnceScope({
    required this.controller,
    required this.request,
    required this.style,
    required this.slots,
    required this.open,
    required this.ringOpen,
    required super.child,
    super.key,
  });

  /// The nearest surface.
  static ViewOnceScope of(BuildContext context) {
    final scope = maybeOf(context);
    assert(scope != null, 'A part of a view-once surface is outside of one.');
    return scope!;
  }

  /// The nearest surface, or null outside of one.
  static ViewOnceScope? maybeOf(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<ViewOnceScope>();

  /// The item's play.
  final ViewOnceController controller;

  /// What is shown.
  final ViewOnceRequest request;

  /// Its look.
  final ViewOnceStyle style;

  /// The host's parts.
  final ViewOnceSlots slots;

  /// How far the surface has come, 0 to 1, its curve in it.
  final Animation<double> open;

  /// The same for the ring of a round video.
  final Animation<double> ringOpen;

  /// Whether the item waits for a press to go on.
  bool get isHeld => switch (controller.value) {
    ViewOnceState$Shown(phase: ViewOncePhase.held) => true,
    _ => false,
  };

  /// How far the draining parts have turned, 0 to 1; read while painting.
  double get drain => ViewOnceDrain.at(
    open.value,
    style.motion,
    back: controller.value is! ViewOnceState$Shown,
  );

  @override
  bool updateShouldNotify(ViewOnceScope oldWidget) =>
      controller != oldWidget.controller ||
      request != oldWidget.request ||
      style != oldWidget.style ||
      slots != oldWidget.slots ||
      open != oldWidget.open ||
      ringOpen != oldWidget.ringOpen;
}
