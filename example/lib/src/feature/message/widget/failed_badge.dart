import 'package:chat_scroll_view/chat_scroll_view.dart';
import 'package:chat_scroll_view_example/src/common/strings/demo_chrome_strings.dart';
import 'package:chat_scroll_view_example/src/feature/app/model/app_platform_policy.dart';
import 'package:chat_scroll_view_example/src/feature/message/widget/message_meta.dart';
import 'package:chat_scroll_view_example/src/feature/outbox/model/message_delivery.dart';
import 'package:chrome_foundation/chrome_foundation.dart'
    show ChromeInputClass, ChromeWidthClass;
import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';

/// Where a failed message's error badge goes.
enum DemoErrorBadgePlacement {
  /// In the time, where the sent checks would be: inside the bubble, or in
  /// the time pill over media.
  time,

  /// Outside the bubble, past its trailing edge and level with its bottom;
  /// the bubble gives up the badge's width. The time shows no status.
  besideBubble,
}

/// How a failed message's error badge looks on each platform, and where it
/// goes.
///
/// | | Android | iOS | Desktop |
/// | --- | --- | --- | --- |
/// | badge | a 14 px red square, 1 px corners, white "!" | a 22 px red circle, white "!" | a 16 px red circle, white "!" |
/// | where | in the time, in place of the checks | beside the bubble, 2 px off its trailing edge, level with its bottom | in the time |
/// | red | `#DB3535` | `#FF3B30` (light), `#EB5545` (dark) | `#E53935` |
/// | press area | 24 px | the badge | 24 px |
///
/// Every platform has a badge. A tap on it opens the message menu on a
/// phone; a click on the desktop's opens nothing, and the message's menu is
/// its secondary click ([opensMenu]; the menu's policy decides). The web is
/// not the desktop: a compact window used by touch shows Android's look,
/// any other window the desktop's ([of]).
@immutable
final class DemoErrorBadgeStyle {
  /// A look of the given values.
  const DemoErrorBadgeStyle({
    required this.placement,
    this.size = 14,
    this.hitSize = 24,
    this.cornerRadius = 1,
    this.glyphSize = 12,
    this.lightColor = const Color(0xFFDB3535),
    this.darkColor = const Color(0xFFDB3535),
    this.gap = 0,
    this.opensMenu = true,
  });

  /// Android's.
  const DemoErrorBadgeStyle.android()
    : this(placement: DemoErrorBadgePlacement.time);

  /// iOS's.
  const DemoErrorBadgeStyle.ios()
    : this(
        placement: DemoErrorBadgePlacement.besideBubble,
        size: 22,
        hitSize: 22,
        cornerRadius: 11,
        glyphSize: 16,
        lightColor: const Color(0xFFFF3B30),
        darkColor: const Color(0xFFEB5545),
        gap: 2,
      );

  /// The desktop's.
  const DemoErrorBadgeStyle.desktop()
    : this(
        placement: DemoErrorBadgePlacement.time,
        size: 16,
        cornerRadius: 8,
        lightColor: const Color(0xFFE53935),
        darkColor: const Color(0xFFE53935),
        opensMenu: false,
      );

  /// The look of [platform] (the running app's unless given) at [context].
  factory DemoErrorBadgeStyle.of(
    BuildContext context, {
    AppPlatformPolicy? platform,
  }) => switch (platform ?? AppPlatformPolicy.current()) {
    AppPlatformPolicy$Mobile(android: true) =>
      const DemoErrorBadgeStyle.android(),
    AppPlatformPolicy$Mobile(android: false) => const DemoErrorBadgeStyle.ios(),
    AppPlatformPolicy$Desktop(web: false) =>
      const DemoErrorBadgeStyle.desktop(),
    AppPlatformPolicy$Desktop(web: true) =>
      ChromeWidthClass.of(context).isCompact &&
              ChromeInputClass.of(context).isTouch
          ? const DemoErrorBadgeStyle.android()
          : const DemoErrorBadgeStyle.desktop(),
  };

  /// Where the badge goes.
  final DemoErrorBadgePlacement placement;

  /// The drawn badge's side.
  final double size;

  /// The square a press finds the badge in, around the drawn badge: a
  /// badge in the time is smaller than a finger, so its square is larger;
  /// one beside the bubble is its own square.
  final double hitSize;

  /// The drawn badge's corner radius: half its [size] is a circle.
  final double cornerRadius;

  /// The "!" glyph's size.
  final double glyphSize;

  /// The badge's red in a light theme.
  final Color lightColor;

  /// The badge's red in a dark theme.
  final Color darkColor;

  /// The space between the bubble and a badge [besideBubble].
  final double gap;

  /// Whether a press on the badge opens the message menu, so a pointer
  /// over it shows the click cursor. The menu's policy decides what the
  /// press does; this follows it for the look.
  final bool opensMenu;

  /// The badge's red under [brightness].
  Color color(Brightness brightness) => switch (brightness) {
    Brightness.light => lightColor,
    Brightness.dark => darkColor,
  };

  @override
  bool operator ==(Object other) =>
      other is DemoErrorBadgeStyle &&
      other.placement == placement &&
      other.size == size &&
      other.hitSize == hitSize &&
      other.cornerRadius == cornerRadius &&
      other.glyphSize == glyphSize &&
      other.lightColor == lightColor &&
      other.darkColor == darkColor &&
      other.gap == gap &&
      other.opensMenu == opensMenu;

  @override
  int get hashCode => Object.hash(
    placement,
    size,
    hitSize,
    cornerRadius,
    glyphSize,
    lightColor,
    darkColor,
    gap,
    opensMenu,
  );

  @override
  String toString() => 'DemoErrorBadgeStyle(${placement.name}, $size)';
}

/// [bubble] with a failed message's [badge] beside it, as a
/// [DemoErrorBadgePlacement.besideBubble] look places it: past the bubble's
/// trailing edge, level with its bottom, [DemoErrorBadgeStyle.gap] off it.
/// The bubble gives up the badge's width.
class DemoErrorBadgeBeside extends StatelessWidget {
  /// [bubble] with [badge] beside it.
  const DemoErrorBadgeBeside({
    required this.bubble,
    required this.badge,
    super.key,
  });

  /// The message's bubble.
  final Widget bubble;

  /// The badge.
  final DemoErrorBadge badge;

  @override
  Widget build(BuildContext context) => Row(
    mainAxisSize: MainAxisSize.min,
    crossAxisAlignment: CrossAxisAlignment.end,
    children: [
      Flexible(child: bubble),
      SizedBox(width: badge.style.gap),
      badge,
    ],
  );
}

/// [time] with a failed message's [badge] after it, the badge centred on
/// the middle of the time's digits rather than on the time's box
/// ([DemoMessageMeta.lineMiddleAboveBaseline] above the time's baseline).
///
/// The pair is exactly as tall as [time]: the badge's box (its press
/// square is taller than the time's line) hangs over the pair's top and
/// bottom instead of growing it. A row that grew with the badge and
/// centred the time in it lifted the whole meta in a bubble that sets its
/// meta on the last line's bottom, so a failed message's time sat higher
/// than a sent one's. The badge is still hit where it is drawn, over the
/// pair's edges too. A font that sets its digits low or high in the
/// label's box carries the badge with them.
class DemoErrorBadgeAfterTime extends MultiChildRenderObjectWidget {
  /// [time] and [badge] in a row, [gap] apart.
  DemoErrorBadgeAfterTime({
    required Widget time,
    required Widget badge,
    this.gap = 0,
    super.key,
  }) : super(children: [time, badge]);

  /// The space between the time and the badge's box.
  final double gap;

  @override
  RenderObject createRenderObject(BuildContext context) =>
      _RenderBadgeAfterTime(
        gap: gap,
        scaler: MediaQuery.textScalerOf(context),
        direction: Directionality.of(context),
      );

  @override
  void updateRenderObject(
    BuildContext context,
    // The render object is this widget's own.
    // ignore: library_private_types_in_public_api
    covariant _RenderBadgeAfterTime renderObject,
  ) {
    renderObject
      ..gap = gap
      ..scaler = MediaQuery.textScalerOf(context)
      ..direction = Directionality.of(context);
  }
}

/// Render object of [DemoErrorBadgeAfterTime]: its first child is the time,
/// its second the badge.
class _RenderBadgeAfterTime extends RenderBox
    with
        ContainerRenderObjectMixin<RenderBox, _BadgeAfterTimeParentData>,
        RenderBoxContainerDefaultsMixin<RenderBox, _BadgeAfterTimeParentData> {
  _RenderBadgeAfterTime({
    required double gap,
    required TextScaler scaler,
    required TextDirection direction,
  }) : _gap = gap,
       _scaler = scaler,
       _direction = direction;

  double _gap;
  set gap(double value) {
    if (value == _gap) return;
    _gap = value;
    markNeedsLayout();
  }

  TextScaler _scaler;
  set scaler(TextScaler value) {
    if (value == _scaler) return;
    _scaler = value;
    markNeedsLayout();
  }

  TextDirection _direction;
  set direction(TextDirection value) {
    if (value == _direction) return;
    _direction = value;
    markNeedsLayout();
  }

  RenderBox get _time => firstChild!;

  RenderBox get _badge => lastChild!;

  @override
  void setupParentData(RenderBox child) {
    if (child.parentData is! _BadgeAfterTimeParentData) {
      child.parentData = _BadgeAfterTimeParentData();
    }
  }

  Offset _offsetOf(RenderBox child) =>
      (child.parentData! as _BadgeAfterTimeParentData).offset;

  @override
  double computeMinIntrinsicWidth(double height) =>
      _time.getMinIntrinsicWidth(height) +
      _gap +
      _badge.getMinIntrinsicWidth(double.infinity);

  @override
  double computeMaxIntrinsicWidth(double height) =>
      _time.getMaxIntrinsicWidth(height) +
      _gap +
      _badge.getMaxIntrinsicWidth(double.infinity);

  // The badge adds no height: it hangs over the time's line.
  @override
  double computeMinIntrinsicHeight(double width) =>
      _time.getMinIntrinsicHeight(width);

  @override
  double computeMaxIntrinsicHeight(double width) =>
      _time.getMaxIntrinsicHeight(width);

  @override
  Size computeDryLayout(covariant BoxConstraints constraints) {
    final loose = constraints.loosen();
    final time = _time.getDryLayout(loose);
    final badge = _badge.getDryLayout(const BoxConstraints());
    return constraints.constrain(
      Size(time.width + _gap + badge.width, time.height),
    );
  }

  @override
  double? computeDryBaseline(
    covariant BoxConstraints constraints,
    TextBaseline baseline,
  ) => _time.getDryBaseline(constraints.loosen(), baseline);

  @override
  double? computeDistanceToActualBaseline(TextBaseline baseline) =>
      _time.getDistanceToActualBaseline(baseline);

  @override
  void performLayout() {
    _time.layout(constraints.loosen(), parentUsesSize: true);
    _badge.layout(const BoxConstraints(), parentUsesSize: true);
    final time = _time.size;
    final badge = _badge.size;
    size = constraints.constrain(
      Size(time.width + _gap + badge.width, time.height),
    );
    // The digits' middle: the time's baseline less half the digits'
    // height. A time without a baseline centres the badge on its box.
    final line = switch (_time.getDistanceToBaseline(
      TextBaseline.alphabetic,
      onlyReal: true,
    )) {
      final baseline? =>
        baseline - DemoMessageMeta.lineMiddleAboveBaseline(_scaler),
      null => time.height / 2,
    };
    final ltr = _direction == TextDirection.ltr;
    (_time.parentData! as _BadgeAfterTimeParentData).offset = Offset(
      ltr ? 0 : size.width - time.width,
      0,
    );
    (_badge.parentData! as _BadgeAfterTimeParentData).offset = Offset(
      ltr ? time.width + _gap : 0,
      line - badge.height / 2,
    );
  }

  @override
  void paint(PaintingContext context, Offset offset) =>
      defaultPaint(context, offset);

  // The badge hangs over the pair's top and bottom; a press there is still
  // the badge's.
  @override
  bool hitTest(BoxHitTestResult result, {required Offset position}) {
    final onBadge = (_offsetOf(_badge) & _badge.size).contains(position);
    if (!onBadge && !size.contains(position)) return false;
    if (hitTestChildren(result, position: position) || hitTestSelf(position)) {
      result.add(BoxHitTestEntry(this, position));
      return true;
    }
    return false;
  }

  @override
  bool hitTestChildren(BoxHitTestResult result, {required Offset position}) =>
      defaultHitTestChildren(result, position: position);
}

class _BadgeAfterTimeParentData extends ContainerBoxParentData<RenderBox> {}

/// The error badge of a failed message, drawn as its [style] says, beside
/// the time or beside the bubble ([DemoErrorBadgeStyle]).
///
/// A tap on it opens the message's menu where the platform's menu policy
/// says so (on a phone, Retry and Delete; a desktop click opens nothing):
/// the badge registers with the selection facade as a part of the message's
/// body with the `menu` role, so the viewport arbitrates the tap as for any
/// part and hands it to the host's own menu entry, with a
/// [DemoErrorBadgePart] on the request. It takes no tap of its own,
/// so in message selection a tap on it toggles the row as anywhere else on
/// the message.
///
/// Over media the media is the message's one non-text body, so the badge
/// does not register: given a [hitArea], it answers through it, and the
/// media asks the area ahead of its own parts (`chromeHitAt`).
///
/// To assistive technology it carries a retry hint and a custom action
/// that calls [onRetry]; the status itself, "not sent", is the time's.
class DemoErrorBadge extends StatefulWidget {
  /// The badge of the message [messageId], registered with [selection], or
  /// answering through [hitArea] when one is given.
  const DemoErrorBadge({
    required this.messageId,
    required this.selection,
    required this.onRetry,
    this.style = const DemoErrorBadgeStyle.android(),
    this.hitArea,
    super.key,
  });

  /// The badge's look.
  final DemoErrorBadgeStyle style;

  /// Where the badge answers its hits instead of registering a body of its
  /// own: a body that owns the message's hits (its media) asks it first.
  final DemoErrorBadgeHitArea? hitArea;

  /// The failed message.
  final int messageId;

  /// The facade the badge registers its part with.
  final ChatSelectionController selection;

  /// Sends the message again: the retry semantics action.
  final VoidCallback onRetry;

  @override
  State<DemoErrorBadge> createState() => _DemoErrorBadgeState();
}

/// The hits of an error badge drawn inside another body, which asks
/// [inlineHitAt] before its own parts; null while no badge is mounted.
final class DemoErrorBadgeHitArea {
  _DemoErrorBadgeState? _$badge;

  /// The badge's hit at [globalOffset], or null off it (or with none).
  ChatInlineHit? inlineHitAt(Offset globalOffset) =>
      _$badge?.inlineHitAt(globalOffset);
}

class _DemoErrorBadgeState extends State<DemoErrorBadge>
    implements ChatNonTextBody {
  final GlobalKey _hitBox = GlobalKey();
  Object? _token;
  ChatSelectionController? _registeredWith;
  int? _registeredId;
  DemoErrorBadgeHitArea? _area;

  // The kind of the press under way, recorded before the viewport asks for
  // the part: this leaf's listener sees the down before its ancestors do.
  PointerDeviceKind _pointerKind = PointerDeviceKind.touch;

  @override
  void initState() {
    super.initState();
    _register();
  }

  @override
  void didUpdateWidget(covariant DemoErrorBadge oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!identical(oldWidget.selection, widget.selection) ||
        oldWidget.messageId != widget.messageId ||
        !identical(oldWidget.hitArea, widget.hitArea)) {
      _unregister();
      _register();
    }
  }

  @override
  void dispose() {
    _unregister();
    super.dispose();
  }

  void _register() {
    if (widget.hitArea case final area?) {
      _area = area.._$badge = this;
      return;
    }
    _registeredWith = widget.selection;
    _registeredId = widget.messageId;
    _token = widget.selection.putNonTextBody(widget.messageId, this);
  }

  void _unregister() {
    if (_area case final area? when identical(area._$badge, this)) {
      area._$badge = null;
    }
    _area = null;
    if ((_registeredWith, _registeredId) case (final selection?, final id?)) {
      selection.removeNonTextBody(id, token: _token);
    }
    _registeredWith = null;
    _registeredId = null;
    _token = null;
  }

  // --- ChatNonTextBody ------------------------------------------------------

  Rect? get _hitRect => switch (_hitBox.currentContext?.findRenderObject()) {
    final RenderBox box when box.attached && box.hasSize =>
      box.localToGlobal(Offset.zero) & box.size,
    _ => null,
  };

  @override
  Rect? get globalBounds => _hitRect;

  @override
  ChatInlineHit? inlineHitAt(Offset globalOffset) {
    final rect = _hitRect;
    if (rect == null || !mounted || !rect.contains(globalOffset)) return null;
    return ChatInlineHit.bodyPart(
      messageId: widget.messageId,
      partId: DemoErrorBadgePart(widget.messageId, pointerKind: _pointerKind),
      role: ChatBodyPartRole.menu,
      rect: rect,
    );
  }

  // --- Build ----------------------------------------------------------------

  @override
  Widget build(BuildContext context) {
    final style = widget.style;
    final red = style.color(Theme.of(context).brightness);
    return Semantics(
      container: true,
      hint: DemoOutgoingStrings.retryHint,
      customSemanticsActions: {
        const CustomSemanticsAction(label: DemoOutgoingStrings.retry):
            widget.onRetry,
      },
      child: Listener(
        behavior: HitTestBehavior.opaque,
        onPointerDown: (event) => _pointerKind = event.kind,
        child: MouseRegion(
          cursor: style.opensMenu
              ? SystemMouseCursors.click
              : MouseCursor.defer,
          child: SizedBox.square(
            key: _hitBox,
            dimension: style.hitSize,
            child: Center(
              child: SizedBox.square(
                dimension: style.size,
                child: DecoratedBox(
                  decoration: style.cornerRadius * 2 >= style.size
                      ? BoxDecoration(color: red, shape: BoxShape.circle)
                      : BoxDecoration(
                          color: red,
                          borderRadius: BorderRadius.circular(
                            style.cornerRadius,
                          ),
                        ),
                  child: Icon(
                    Icons.priority_high_rounded,
                    size: style.glyphSize,
                    color: const Color(0xFFFFFFFF),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
