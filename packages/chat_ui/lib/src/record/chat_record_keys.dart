import 'package:chat_ui/src/record/chat_record_controller.dart';
import 'package:chat_ui/src/record/chat_record_focus_policy.dart';
import 'package:chat_ui/src/record/chat_record_state.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:mpx_core/mpx_core.dart' show RecordKey;

/// Which keys mean what to a record control.
///
/// The rules of what each does are the gesture policy's: a platform whose
/// policy has no keys takes none, whatever is bound here.
@immutable
final class ChatRecordKeyMap {
  /// Exactly [bindings].
  const ChatRecordKeyMap(this.bindings);

  /// The keys of a desktop on [platform]:
  ///
  /// | Key | Means |
  /// | --- | --- |
  /// | Ctrl+R, on a Mac Cmd+R | record a voice message, locked at once |
  /// | Space | play or pause the take that waits |
  /// | Enter | send; with [submitsWithModifier] Ctrl or Cmd and Enter |
  /// | Ctrl or Cmd, Shift and Enter | send |
  /// | Escape | ask whether to throw it away |
  ///
  /// [submitsWithModifier] is the user's own choice of how the composer sends.
  /// [RecordKey.recordRound] has no key: a host that wants one adds it with
  /// [copyWith].
  factory ChatRecordKeyMap.standard({
    required TargetPlatform platform,
    bool submitsWithModifier = false,
  }) {
    final isMac =
        platform == TargetPlatform.macOS || platform == TargetPlatform.iOS;
    return ChatRecordKeyMap({
      SingleActivator(LogicalKeyboardKey.keyR, control: !isMac, meta: isMac):
          RecordKey.recordVoice,
      const SingleActivator(LogicalKeyboardKey.space): RecordKey.togglePreview,
      const SingleActivator(LogicalKeyboardKey.escape): RecordKey.dismiss,
      for (final enter in const [
        LogicalKeyboardKey.enter,
        LogicalKeyboardKey.numpadEnter,
      ]) ...{
        if (submitsWithModifier) ...{
          SingleActivator(enter, control: true): RecordKey.submit,
          SingleActivator(enter, meta: true): RecordKey.submit,
        } else
          SingleActivator(enter): RecordKey.submit,
        SingleActivator(enter, control: true, shift: true): RecordKey.submit,
        SingleActivator(enter, meta: true, shift: true): RecordKey.submit,
      },
    });
  }

  /// What each key means.
  final Map<ShortcutActivator, RecordKey> bindings;

  /// These bindings with [more]. To take one away, make a map without it.
  ChatRecordKeyMap copyWith(Map<ShortcutActivator, RecordKey> more) =>
      ChatRecordKeyMap({...bindings, ...more});

  @override
  bool operator ==(Object other) =>
      other is ChatRecordKeyMap && mapEquals(other.bindings, bindings);

  @override
  int get hashCode => Object.hashAllUnordered(bindings.values);
}

/// Gives the record control its keys while the focus is anywhere in [child],
/// the chat's page.
///
/// A recording takes the focus, so that its keys do not go into the text
/// under it; a take that waits keeps it. A policy whose text field keeps the
/// focus (`ChatRecordFocusHold.keeps`) leaves it there, and with it the keys
/// that are text. Where it goes afterwards is `ChatRecordFocus`'s. Where the
/// platform's policy has no keys nothing happens at all.
///
/// A field that is typed in meanwhile keeps the keys it types with. A key the
/// control has no use for goes on to the page; one it used is its own until
/// it is let go.
class ChatRecordKeys extends StatefulWidget {
  /// The keys of [controller] over [child]; with none it is [child] alone.
  const ChatRecordKeys({
    required this.controller,
    required this.keys,
    required this.child,
    super.key,
  });

  /// The chat's record control, or null in a host that does not record.
  final ChatRecordController? controller;

  /// Which key means what.
  final ChatRecordKeyMap keys;

  /// The page of the chat.
  final Widget child;

  @override
  State<ChatRecordKeys> createState() => _ChatRecordKeysState();
}

class _ChatRecordKeysState extends State<ChatRecordKeys> {
  final FocusNode _node = FocusNode(
    debugLabel: 'ChatRecordKeys',
    skipTraversal: true,
  );

  /// The keys that are down and did something.
  final Set<PhysicalKeyboardKey> _used = {};
  ChatRecordPanel _panel = ChatRecordPanel.none;

  @override
  void initState() {
    super.initState();
    widget.controller?.addListener(_onState);
  }

  @override
  void didUpdateWidget(ChatRecordKeys oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (identical(oldWidget.controller, widget.controller)) return;
    oldWidget.controller?.removeListener(_onState);
    widget.controller?.addListener(_onState);
    _panel = ChatRecordPanel.none;
  }

  @override
  void dispose() {
    widget.controller?.removeListener(_onState);
    _node.dispose();
    super.dispose();
  }

  void _onState() {
    final controller = widget.controller;
    if (controller == null) return;
    final panel = controller.value.panel;
    if (panel == _panel) return;
    _panel = panel;
    if (panel == ChatRecordPanel.none) return;
    if (controller.policy.gesture.keys.isEmpty) return;
    if (!(ModalRoute.isCurrentOf(context) ?? true)) return;
    // The button that was pressed with the keyboard keeps it.
    if (_node.hasFocus && !_isTyping) return;
    final hold = controller.focusRules.hold;
    if (hold == ChatRecordFocusHold.keeps && _isTyping) return;
    _node.requestFocus();
  }

  /// Whether the focus is in a text field, of any kind.
  bool get _isTyping {
    final focused = FocusManager.instance.primaryFocus?.context;
    if (focused == null || identical(focused, _node.context)) return false;
    var isField = false;
    focused.visitAncestorElements((element) {
      isField = element is StatefulElement && element.state is TextInputClient;
      return !isField && !identical(element.widget, widget);
    });
    return isField;
  }

  KeyEventResult _onKey(FocusNode node, KeyEvent event) {
    final controller = widget.controller;
    if (controller == null) return KeyEventResult.ignored;
    final key = event.physicalKey;
    if (event is KeyUpEvent) {
      return _used.remove(key)
          ? KeyEventResult.handled
          : KeyEventResult.ignored;
    }
    if (event is KeyRepeatEvent && _used.contains(key)) {
      return KeyEventResult.handled;
    }
    final keyboard = HardwareKeyboard.instance;
    if (_isText(event, keyboard) && _isTyping) return KeyEventResult.ignored;
    for (final MapEntry(key: activator, value: meaning)
        in widget.keys.bindings.entries) {
      if (!activator.accepts(event, keyboard)) continue;
      if (!controller.key(meaning, isRepeat: event is KeyRepeatEvent)) continue;
      _used.add(key);
      return KeyEventResult.handled;
    }
    return KeyEventResult.ignored;
  }

  static bool _isText(KeyEvent event, HardwareKeyboard keyboard) =>
      event.logicalKey != LogicalKeyboardKey.escape &&
      !keyboard.isControlPressed &&
      !keyboard.isAltPressed &&
      !keyboard.isMetaPressed;

  @override
  Widget build(BuildContext context) => widget.controller == null
      ? widget.child
      : Focus(focusNode: _node, onKeyEvent: _onKey, child: widget.child);
}
