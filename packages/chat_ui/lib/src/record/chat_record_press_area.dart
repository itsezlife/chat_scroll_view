import 'package:chat_ui/src/record/chat_record_controller.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

/// Goes around the composer's button of a record action, for what raw pointer
/// events cannot give: a tap for assistive technology and the keyboard, the
/// press kept from the page's own gestures, and where the button is.
///
/// It draws nothing. The composer's action wraps its button in it:
///
/// ```dart
/// ActionDescriptor(
///   id: 'record',
///   onPointer: record.onPointer,
///   wrap: (context, button) =>
///       ChatRecordPressArea(controller: record, child: button),
///   …
/// )
/// ```
///
/// Activated, the idle button starts a recording that goes on by itself, and
/// the button of one that does sends it: a hold cannot be made without a
/// pointer. The action's label says which.
///
/// A press that moves is claimed before a drag around the composer could
/// begin, so a slide to cancel never swipes the page back.
class ChatRecordPressArea extends StatefulWidget {
  /// An area around [child] for [controller]; with none it is [child] alone.
  const ChatRecordPressArea({
    required this.controller,
    required this.child,
    this.onFocusHighlight,
    super.key,
  });

  /// The chat's record control, or null in a host that does not record.
  final ChatRecordController? controller;

  /// Hears whether the keyboard's focus is to be shown on the button.
  final ValueChanged<bool>? onFocusHighlight;

  /// The composer's button.
  final Widget child;

  @override
  State<ChatRecordPressArea> createState() => _ChatRecordPressAreaState();
}

class _ChatRecordPressAreaState extends State<ChatRecordPressArea> {
  // A key held down starts one recording: its repeats would send it.
  static const _shortcuts = <ShortcutActivator, Intent>{
    SingleActivator(LogicalKeyboardKey.enter, includeRepeats: false):
        ActivateIntent(),
    SingleActivator(LogicalKeyboardKey.numpadEnter, includeRepeats: false):
        ActivateIntent(),
    SingleActivator(LogicalKeyboardKey.space, includeRepeats: false):
        ActivateIntent(),
    SingleActivator(LogicalKeyboardKey.enter): DoNothingIntent(),
    SingleActivator(LogicalKeyboardKey.numpadEnter): DoNothingIntent(),
    SingleActivator(LogicalKeyboardKey.space): DoNothingIntent(),
  };

  late final Map<Type, Action<Intent>> _actions = {
    ActivateIntent: CallbackAction<ActivateIntent>(
      onInvoke: (_) {
        widget.controller?.activate();
        return null;
      },
    ),
    DoNothingIntent: DoNothingAction(),
  };

  @override
  void initState() {
    super.initState();
    widget.controller?.addRegion(_contains);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _mirror();
  }

  @override
  void didUpdateWidget(ChatRecordPressArea oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (identical(oldWidget.controller, widget.controller)) return;
    oldWidget.controller?.removeRegion(_contains);
    widget.controller?.addRegion(_contains);
    _mirror();
  }

  @override
  void dispose() {
    widget.controller?.removeRegion(_contains);
    super.dispose();
  }

  void _mirror() => widget.controller?.isMirrored =
      Directionality.of(context) == TextDirection.rtl;

  bool _contains(Offset position) => switch (context.findRenderObject()) {
    final RenderBox box when box.hasSize => box.size.contains(
      box.globalToLocal(position),
    ),
    _ => false,
  };

  @override
  Widget build(BuildContext context) {
    final controller = widget.controller;
    if (controller == null) return widget.child;
    return RawGestureDetector(
      gestures: {
        _PressClaim: GestureRecognizerFactoryWithHandlers<_PressClaim>(
          _PressClaim.new,
          (claim) => claim.gestureSettings = MediaQuery.maybeGestureSettingsOf(
            context,
          ),
        ),
      },
      excludeFromSemantics: true,
      // One node with the button's own: its label, the focus and this tap.
      child: MergeSemantics(
        child: FocusableActionDetector(
          shortcuts: _shortcuts,
          actions: _actions,
          onShowFocusHighlight: widget.onFocusHighlight,
          child: Semantics(onTap: controller.activate, child: widget.child),
        ),
      ),
    );
  }
}

/// Wins the pointer for the record button as soon as it moves, and does
/// nothing with it: the button follows it by its raw events.
///
/// Not at once, so that the button still shows a press that stands still.
final class _PressClaim extends OneSequenceGestureRecognizer {
  Offset _origin = Offset.zero;

  @override
  void addAllowedPointer(PointerDownEvent event) {
    super.addAllowedPointer(event);
    _origin = event.position;
  }

  @override
  void handleEvent(PointerEvent event) {
    if (event is PointerMoveEvent &&
        (event.position - _origin).distance >
            computeHitSlop(event.kind, gestureSettings) / 2) {
      resolve(GestureDisposition.accepted);
    }
    stopTrackingIfPointerNoLongerDown(event);
  }

  // A press that never moved is nobody's drag: whoever else wants it may.
  @override
  void didStopTrackingLastPointer(int pointer) =>
      resolve(GestureDisposition.rejected);

  @override
  String get debugDescription => 'record press';
}
