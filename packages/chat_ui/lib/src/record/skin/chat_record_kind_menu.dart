import 'dart:async';

import 'package:chat_ui/src/record/skin/chat_record_skin.dart';
import 'package:chrome_foundation/chrome_foundation.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/widgets.dart';
import 'package:mpx_core/mpx_core.dart'
    show RecordIntent, RecordIntent$OfferKinds, RecordKind, RecordPhase$Idle;

/// The rows of a menu of what to record.
typedef ChatRecordKindEntries =
    List<ChromeMenuEntry> Function(BuildContext context, ChatRecordSkin skin);

/// Lets the user choose what to record, from the button at [anchor] on the
/// screen; `skin.record.switchKind` makes the choice.
typedef ChatRecordKindsPresenter =
    void Function(BuildContext context, ChatRecordSkin skin, Rect anchor);

/// The menu over the record button where a click records and so cannot switch
/// the kind: it opens when the gesture asks to offer the kinds, on a
/// secondary click or a long press.
///
/// A press that opened it by a hold may slide on to a row; let go anywhere
/// else it leaves the menu open. There is one menu at a time, and it goes as
/// soon as something is recorded.
///
/// `ChatRecordButton` has one inside; a host with a button of its own puts it
/// around that.
class ChatRecordKindMenu extends StatefulWidget {
  /// The menu of [skin] over [child].
  const ChatRecordKindMenu({
    required this.skin,
    required this.child,
    this.look,
    this.entries,
    this.onOffer,
    super.key,
  });

  /// Whose kinds are offered.
  final ChatRecordSkin skin;

  /// The record button.
  final Widget child;

  /// How the menu looks; null for [stockLook].
  final ChromeMenuLook? look;

  /// The classic popup over the button.
  static const ChromeMenuLook stockLook = ChromeMenuLook.classic(
    placement: ChromeMenuPlacement(side: ChromeMenuSide.above),
  );

  /// Its rows; null for [entriesOf].
  final ChatRecordKindEntries? entries;

  /// Offers the kinds in place of the menu; null for the menu.
  final ChatRecordKindsPresenter? onOffer;

  /// The stock rows: every kind but the one that is recorded now.
  static List<ChromeMenuEntry> entriesOf(
    BuildContext context,
    ChatRecordSkin skin,
  ) {
    final strings = ChromeStringsScope.recordOf(context);
    final record = skin.record;
    return [
      for (final kind in RecordKind.values)
        if (record.kinds.contains(kind) && kind != record.value.kind)
          ChromeMenuEntry.action(
            id: 'record-${kind.name}',
            label: switch (kind) {
              RecordKind.voice => strings.voiceKind,
              RecordKind.round => strings.roundKind,
            },
            icon: ChromeIcon(skin.style.circle.iconOf(kind)),
            onSelected: () => record.switchKind(kind),
          ),
    ];
  }

  @override
  State<ChatRecordKindMenu> createState() => _ChatRecordKindMenuState();
}

class _ChatRecordKindMenuState extends State<ChatRecordKindMenu> {
  ChromeMenuHandle? _menu;

  /// The press that opened the menu and is still down.
  int? _pointer;

  /// The last press on the button.
  int? _pressed;

  @override
  void initState() {
    super.initState();
    _attach(widget.skin);
  }

  @override
  void didUpdateWidget(ChatRecordKindMenu oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (identical(oldWidget.skin, widget.skin)) return;
    _detach(oldWidget.skin);
    _attach(widget.skin);
  }

  @override
  void dispose() {
    _detach(widget.skin);
    super.dispose();
  }

  void _attach(ChatRecordSkin skin) => skin.record
    ..addRequestListener(_onRequest)
    ..addListener(_onState);

  void _detach(ChatRecordSkin skin) {
    skin.record
      ..removeRequestListener(_onRequest)
      ..removeListener(_onState);
    _follow(null);
    // Its close asks for the page, which is on its way out in a dispose.
    if (_menu case final menu?) {
      WidgetsBinding.instance.addPostFrameCallback((_) => menu.close());
    }
    _menu = null;
  }

  void _onState() {
    if (widget.skin.record.value.phase is! RecordPhase$Idle) _menu?.close();
  }

  void _onRequest(RecordIntent intent) {
    if (intent is! RecordIntent$OfferKinds || !mounted || _menu != null) return;
    final box = context.findRenderObject();
    if (box is! RenderBox || !box.hasSize) return;
    final skin = widget.skin;
    final anchor = box.localToGlobal(Offset.zero) & box.size;
    if (widget.onOffer case final onOffer?) {
      return onOffer(context, skin, anchor);
    }
    final entries = (widget.entries ?? ChatRecordKindMenu.entriesOf)(
      context,
      skin,
    );
    if (entries.isEmpty) return;
    final byHold = _pressed != null;
    final menu = _menu = ChromeMenu.show(
      context,
      anchor: anchor,
      entries: entries,
      look: widget.look ?? ChatRecordKindMenu.stockLook,
      byHold: byHold,
      pinsOnLift: true,
    );
    if (byHold) _follow(_pressed);
    unawaited(
      menu.closed.then((_) {
        if (identical(_menu, menu)) _menu = null;
      }),
    );
  }

  /// Slides [pointer] over the rows until it is lifted.
  void _follow(int? pointer) {
    final router = GestureBinding.instance.pointerRouter;
    if (_pointer case final last?) router.removeRoute(last, _onPointer);
    _pointer = pointer;
    if (pointer != null) router.addRoute(pointer, _onPointer);
  }

  void _onPointer(PointerEvent event) {
    switch (event) {
      case PointerMoveEvent():
        _menu?.track(event.position);
      case PointerUpEvent():
        _menu?.release();
        _follow(null);
      case PointerCancelEvent():
        _menu?.cancel();
        _follow(null);
    }
  }

  void _onDown(PointerDownEvent event) =>
      _pressed = event.buttons & kSecondaryButton == 0 ? event.pointer : null;

  void _onEnd(PointerEvent event) {
    if (event.pointer == _pressed) _pressed = null;
  }

  @override
  Widget build(BuildContext context) => Listener(
    onPointerDown: _onDown,
    onPointerUp: _onEnd,
    onPointerCancel: _onEnd,
    child: widget.child,
  );
}
