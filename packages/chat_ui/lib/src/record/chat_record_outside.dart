import 'package:chat_ui/src/record/chat_record_controller.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/widgets.dart';

/// Goes around the chat's page and gives the record control the presses
/// beside its recording: where the policy says so
/// (`ChatRecordPolicy.asksOnPressOutside`), one asks whether to throw the
/// recording away, and nothing under it is pressed.
///
/// ```dart
/// ChatRecordOutside(
///   controller: record,
///   child: Column(children: [
///     Expanded(child: chat),
///     ChatRecordInside(controller: record, child: composer),
///   ]),
/// )
/// ```
///
/// A mouse asks as it goes down, with any of its buttons; a finger or a pen
/// as it taps, so that the chat still scrolls under it. The wheel is left
/// alone. It goes inside the route, under its menus and dialogs: around a
/// whole navigator it would take the presses of the question too.
///
/// It draws nothing, and does nothing while nothing is recorded.
class ChatRecordOutside extends StatelessWidget {
  /// Takes the presses beside [controller]'s recording from [child]; with
  /// none it is [child] alone.
  const ChatRecordOutside({
    required this.controller,
    required this.child,
    super.key,
  });

  /// The chat's record control, or null in a host that does not record.
  final ChatRecordController? controller;

  /// The page of the chat, or more of the window: all of it is outside but
  /// the control's own parts and what is in a [ChatRecordInside].
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final controller = this.controller;
    if (controller == null) return child;
    final settings = MediaQuery.maybeGestureSettingsOf(context);
    return RawGestureDetector(
      behavior: HitTestBehavior.translucent,
      excludeFromSemantics: true,
      gestures: {
        _OutsidePress: GestureRecognizerFactoryWithHandlers<_OutsidePress>(
          _OutsidePress.new,
          (press) => press
            ..gestureSettings = settings
            ..controller = controller,
        ),
      },
      child: child,
    );
  }
}

/// Goes around the composer, which belongs to the recording it shows: a press
/// anywhere on it is not outside.
///
/// The parts of the stock control know themselves; this is for the edges
/// around them and for parts of the host's own.
class ChatRecordInside extends StatefulWidget {
  /// Makes [child] a part of [controller]'s recording; with none it is
  /// [child] alone.
  const ChatRecordInside({
    required this.controller,
    required this.child,
    super.key,
  });

  /// The chat's record control, or null in a host that does not record.
  final ChatRecordController? controller;

  /// The composer.
  final Widget child;

  @override
  State<ChatRecordInside> createState() => _ChatRecordInsideState();
}

class _ChatRecordInsideState extends State<ChatRecordInside> {
  @override
  void initState() {
    super.initState();
    widget.controller?.addInside(_contains);
  }

  @override
  void didUpdateWidget(ChatRecordInside oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (identical(oldWidget.controller, widget.controller)) return;
    oldWidget.controller?.removeInside(_contains);
    widget.controller?.addInside(_contains);
  }

  @override
  void dispose() {
    widget.controller?.removeInside(_contains);
    super.dispose();
  }

  bool _contains(Offset position) => switch (context.findRenderObject()) {
    final RenderBox box when box.hasSize => box.size.contains(
      box.globalToLocal(position),
    ),
    _ => false,
  };

  @override
  Widget build(BuildContext context) => widget.child;
}

/// Wins a press beside the recording from everything under it: a mouse's at
/// once, a finger's as it is lifted where it went down.
///
/// A tap recognizer would not do: the row under the finger is asked first and
/// would win.
final class _OutsidePress extends OneSequenceGestureRecognizer {
  ChatRecordController? controller;

  int? _pointer;
  Offset _origin = Offset.zero;

  @override
  bool isPointerAllowed(PointerDownEvent event) =>
      _pointer == null &&
      (controller?.isPressOutside(event.position) ?? false) &&
      super.isPointerAllowed(event);

  @override
  void addAllowedPointer(PointerDownEvent event) {
    super.addAllowedPointer(event);
    _pointer = event.pointer;
    _origin = event.position;
    if (event.kind == PointerDeviceKind.mouse) _take();
  }

  void _take() {
    resolve(GestureDisposition.accepted);
    controller?.pressOutside();
  }

  @override
  void handleEvent(PointerEvent event) {
    if (event.pointer == _pointer && event.kind != PointerDeviceKind.mouse) {
      if (event is PointerUpEvent) {
        _take();
      } else if (event is PointerMoveEvent &&
          (event.position - _origin).distance >
              computeHitSlop(event.kind, gestureSettings)) {
        resolve(GestureDisposition.rejected);
      }
    }
    stopTrackingIfPointerNoLongerDown(event);
  }

  // Something under it won: a scroll, a long press.
  @override
  void rejectGesture(int pointer) {
    if (pointer == _pointer) stopTrackingPointer(pointer);
  }

  @override
  void didStopTrackingLastPointer(int pointer) {
    _pointer = null;
    resolve(GestureDisposition.rejected);
  }

  @override
  String get debugDescription => 'press beside a recording';
}
