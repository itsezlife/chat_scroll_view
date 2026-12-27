import 'package:chat_scroll_view/chat_scroll_view.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:message_media/src/outgoing/send_flight_policy.dart';

/// The list what was sent flies into, and the policy it flies by.
///
/// It goes around the chat's list. The media cells and the landing places of
/// recordings read it; without one everything that has a flight flies.
///
/// ```dart
/// SendFlightScope(
///   scroll: scroll,
///   rowSlide: rowSlide,
///   child: ChatScrollView(controller: scroll, rowSlide: rowSlide, ...),
/// )
/// ```
class SendFlightScope extends InheritedWidget {
  /// The scope of the list [scroll] scrolls, its rows drawn [rowSlide] below
  /// their places; [policy] is the platform's by default.
  SendFlightScope({
    required this.scroll,
    required super.child,
    this.rowSlide,
    SendFlightPolicy? policy,
    super.key,
  }) : policy = policy ?? SendFlightPolicy.platform();

  /// The list's controller.
  final ChatScrollController scroll;

  /// The list's own `rowSlide`.
  final ValueListenable<double>? rowSlide;

  /// What flies from how far.
  final SendFlightPolicy policy;

  /// The scope around [context], which is not told of a change: a flight is
  /// decided once.
  static SendFlightScope? maybeOf(BuildContext context) =>
      context.getInheritedWidgetOfExactType<SendFlightScope>();

  /// How far below their places the rows are drawn now.
  double get left => scroll.travelLeft + (rowSlide?.value ?? 0);

  /// How far the row [part] is in has to come. [isAtEnd] is whether the list
  /// showed its newest message before the row. Outside a list the row is the
  /// part.
  SendFlightDistance distanceOf(BuildContext part, {required bool isAtEnd}) {
    RenderObject? list;
    part.visitAncestorElements((element) {
      if (element.widget is! ChatScrollView) return true;
      list = element.renderObject;
      return false;
    });
    var row = part.findRenderObject();
    if (list != null) {
      while (row != null && !identical(row.parent, list)) {
        row = row.parent;
      }
    }
    return SendFlightDistance(
      isAtEnd: isAtEnd,
      left: left,
      row: _heightOf(row),
      list: _heightOf(list),
    );
  }

  static double _heightOf(RenderObject? object) => switch (object) {
    final RenderBox box when box.hasSize => box.size.height,
    _ => 0,
  };

  @override
  bool updateShouldNotify(SendFlightScope oldWidget) => false;
}

/// One flight's reading of its [SendFlightScope]: made as its row is first
/// built, asked once the row is laid out.
final class SendFlightCourse {
  SendFlightCourse._(this._scope, this._kind, {required bool isAtEnd})
    : _isAtEnd = isAtEnd;

  /// The course of a [kind] into the row being built at [context].
  factory SendFlightCourse.of(BuildContext context, SendFlightKind kind) {
    final scope = SendFlightScope.maybeOf(context);
    return SendFlightCourse._(
      scope,
      kind,
      // The place before this row was laid out.
      isAtEnd: scope?.scroll.isAtTail.value ?? true,
    );
  }

  final SendFlightScope? _scope;
  final SendFlightKind _kind;
  final bool _isAtEnd;

  /// Whether it flies to [part] of the row, which is laid out.
  bool reaches(BuildContext part) => switch (_scope) {
    final scope? =>
      scope.policy
          .of(_kind)
          .reach
          .reaches(scope.distanceOf(part, isAtEnd: _isAtEnd)),
    null => true,
  };

  /// Where it flies to, [drawn] being where that part is drawn now, in the
  /// window.
  Rect aimAt(Rect drawn) => switch (_scope) {
    final scope? when scope.policy.of(_kind).aim == SendFlightAim.place =>
      drawn.shift(Offset(0, -scope.left)),
    _ => drawn,
  };
}
