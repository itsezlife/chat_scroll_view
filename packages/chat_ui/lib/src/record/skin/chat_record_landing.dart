import 'package:chat_ui/src/record/skin/record_flight.dart';
import 'package:chrome_foundation/chrome_foundation.dart';
import 'package:content_model/content_model.dart' show MediaItemId;
import 'package:flutter/widgets.dart';
import 'package:message_media/message_media.dart'
    show MessageMediaStateScope, SendFlightCourse, SendFlightKind;

/// The control or the picture of a row a sent recording lands on.
///
/// It goes around that part of every voice message's and round video's row, by
/// the slots of the row's policy:
///
/// ```dart
/// MediaVoiceRowSlots(
///   control: (context, data, stock) => ChatRecordLanding(
///     flyer: skin,
///     kind: SendFlightKind.voice,
///     itemId: data.item.id,
///     child: stock,
///   ),
/// )
/// ```
///
/// Built for the first time it asks the chat's media state for the item's
/// send origin, once. Without one it is [child] and nothing else. With one,
/// and a [flyer] that waits, it leaves [child] out of its place until the
/// flight is over; the flight has [child] in it, over what flies, until that
/// is gone.
///
/// Whether it flies this far, and where to while the list moves, is the policy
/// of the `SendFlightScope` around the list.
class ChatRecordLanding extends StatefulWidget {
  /// The landing place [child] of [itemId].
  const ChatRecordLanding({
    required this.flyer,
    required this.kind,
    required this.itemId,
    required this.child,
    this.color,
    super.key,
  });

  /// What flies here.
  final RecordFlyer flyer;

  /// What was recorded.
  final SendFlightKind kind;

  /// The row's item.
  final MediaItemId itemId;

  /// The row's own control or picture.
  final Widget child;

  /// What the flying circle turns into; null for the colour it has.
  final Color? color;

  @override
  State<ChatRecordLanding> createState() => _ChatRecordLandingState();
}

class _ChatRecordLandingState extends State<ChatRecordLanding> {
  final OverlayPortalController _portal = OverlayPortalController();
  bool _hasAsked = false;

  // Decided before the first build and kept: the wrapper that comes or goes
  // later would build the row's control anew.
  bool _hasPortal = false;
  bool _isAwaited = false;
  late final SendFlightCourse _course;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_hasAsked) return;
    _hasAsked = true;
    final origin = MessageMediaStateScope.maybeOf(
      context,
    )?.takeSendOrigin(widget.itemId);
    if (origin == null ||
        widget.flyer.flight.value != RecordFlight.waiting ||
        Overlay.maybeOf(context) == null) {
      return;
    }
    _hasPortal = true;
    _isAwaited = true;
    _course = SendFlightCourse.of(context, widget.kind);
    widget.flyer.flight.addListener(_onFlight);
    WidgetsBinding.instance.addPostFrameCallback((_) => _land());
  }

  @override
  void dispose() {
    widget.flyer.flight.removeListener(_onFlight);
    super.dispose();
  }

  void _land() {
    if (!mounted || !_isAwaited) return;
    widget.flyer.land(
      _rect,
      flies: _course.reaches(context),
      color: widget.color,
    );
    if (widget.flyer.flight.value == RecordFlight.flying) {
      _portal.show();
    } else {
      _end();
    }
  }

  void _onFlight() {
    switch (widget.flyer.flight.value) {
      case RecordFlight.waiting || RecordFlight.flying:
        break;
      // What flew fades off the row under the child it has over it.
      case RecordFlight.landed:
        if (mounted && _isAwaited) setState(() => _isAwaited = false);
      case RecordFlight.none:
        _end();
    }
  }

  void _end() {
    widget.flyer.flight.removeListener(_onFlight);
    if (!mounted) return;
    if (_portal.isShowing) _portal.hide();
    if (_isAwaited) setState(() => _isAwaited = false);
  }

  Rect? _rect() {
    if (!mounted) return null;
    return switch (context.findRenderObject()) {
      final RenderBox box when box.attached && box.hasSize => _course.aimAt(
        MatrixUtils.transformRect(
          box.getTransformTo(null),
          Offset.zero & box.size,
        ),
      ),
      _ => null,
    };
  }

  Widget _flying(BuildContext context) => ListenableBuilder(
    listenable: widget.flyer,
    builder: (context, child) {
      final arriving = widget.flyer.arriving;
      final page = Overlay.of(this.context).context.findRenderObject();
      final box = this.context.findRenderObject();
      if (arriving == null ||
          page is! RenderBox ||
          box is! RenderBox ||
          !box.hasSize) {
        return const SizedBox.shrink();
      }
      final rect = arriving.rect.shift(-page.localToGlobal(Offset.zero));
      return Stack(
        children: [
          Positioned.fromRect(
            rect: Rect.fromCenter(
              center: rect.center,
              width: box.size.width,
              height: box.size.height,
            ),
            child: Opacity(
              opacity: arriving.shown.clamp(0, 1),
              child: Transform.scale(
                scale: box.size.height <= 0 ? 0 : rect.height / box.size.height,
                child: child,
              ),
            ),
          ),
        ],
      );
    },
    child: IgnorePointer(
      child: ExcludeSemantics(child: ChromeTextRoot(child: widget.child)),
    ),
  );

  @override
  Widget build(BuildContext context) => _hasPortal
      ? OverlayPortal(
          controller: _portal,
          overlayChildBuilder: _flying,
          child: Visibility(
            visible: !_isAwaited,
            maintainState: true,
            maintainAnimation: true,
            maintainSize: true,
            maintainSemantics: true,
            child: widget.child,
          ),
        )
      : widget.child;
}
