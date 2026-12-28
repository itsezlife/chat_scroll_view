import 'dart:ui' show PointerDeviceKind;

import 'package:attach_sheet/src/panel/attach_timer_range.dart';
import 'package:chrome_foundation/chrome_foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

/// Asks for the seconds an item stays after it is opened: a wheel of them in a
/// chrome alert, turned by a drag, the mouse's wheel or the arrow keys.
abstract final class AttachTimerBox {
  /// The key of the wheel.
  static const ValueKey<String> wheelKey = ValueKey('attach-timer-wheel');

  /// Asks over [context] for one of [range], from [initial] on; null when it
  /// is dismissed.
  static Future<Duration?> show(
    BuildContext context, {
    required AttachTimerRange range,
    Duration? initial,
  }) => ChromeAlert.open<Duration>(
    context,
    barrierLabel: ChromeStringsScope.attachOf(context).cancelAction,
    builder: (context) => _Box(range: range, initial: initial),
  );
}

class _Box extends StatefulWidget {
  const _Box({required this.range, required this.initial});

  final AttachTimerRange range;
  final Duration? initial;

  @override
  State<_Box> createState() => _BoxState();
}

class _BoxState extends State<_Box> {
  static const double _row = 36;
  static const double _height = _row * 5;

  late int _seconds = (widget.initial?.inSeconds ?? widget.range.initial).clamp(
    widget.range.least,
    widget.range.most,
  );
  late final FixedExtentScrollController _wheel = FixedExtentScrollController(
    initialItem: _seconds - widget.range.least,
  );
  bool _isAnswered = false;

  @override
  void dispose() {
    _wheel.dispose();
    super.dispose();
  }

  // The alert's own signature.
  // ignore: avoid_positional_boolean_parameters
  void _answer(bool save) {
    if (_isAnswered) return;
    _isAnswered = true;
    Navigator.of(context).pop(save ? Duration(seconds: _seconds) : null);
  }

  KeyEventResult _onKey(FocusNode node, KeyEvent event) {
    if (event is KeyUpEvent) return KeyEventResult.ignored;
    final by = switch (event.logicalKey) {
      LogicalKeyboardKey.arrowDown => 1,
      LogicalKeyboardKey.arrowUp => -1,
      LogicalKeyboardKey.enter || LogicalKeyboardKey.numpadEnter => 0,
      _ => null,
    };
    if (by == null) return KeyEventResult.ignored;
    if (by == 0) {
      _answer(true);
      return KeyEventResult.handled;
    }
    final item = (_seconds + by - widget.range.least).clamp(
      0,
      widget.range.count - 1,
    );
    _wheel.jumpToItem(item);
    return KeyEventResult.handled;
  }

  @override
  Widget build(BuildContext context) {
    final strings = ChromeStringsScope.attachOf(context);
    final palette = ChromeThemeScope.paletteOf(context);
    final style = ChromeTypography.of(
      context,
    ).copyWith(fontSize: 17, color: palette.onSurface);
    final line = BorderSide(color: palette.accent, width: 1.5);
    return ChromeAlert(
      title: strings.setTimer,
      confirm: strings.box.save,
      cancel: strings.cancelAction,
      destructive: false,
      onAnswer: _answer,
      content: Focus(
        autofocus: true,
        onKeyEvent: _onKey,
        child: Semantics(
          label: strings.timer.about,
          value: strings.timer.seconds(_seconds),
          excludeSemantics: true,
          child: SizedBox(
            height: _height,
            child: Stack(
              alignment: Alignment.center,
              children: [
                IgnorePointer(
                  child: Container(
                    height: _row,
                    width: 160,
                    decoration: BoxDecoration(
                      border: Border(top: line, bottom: line),
                    ),
                  ),
                ),
                ScrollConfiguration(
                  behavior: const _WheelBehavior(),
                  child: ListWheelScrollView.useDelegate(
                    key: AttachTimerBox.wheelKey,
                    controller: _wheel,
                    itemExtent: _row,
                    physics: const FixedExtentScrollPhysics(),
                    onSelectedItemChanged: (item) =>
                        setState(() => _seconds = item + widget.range.least),
                    childDelegate: ListWheelChildBuilderDelegate(
                      childCount: widget.range.count,
                      builder: (context, item) => Center(
                        child: Text(
                          strings.timer.seconds(item + widget.range.least),
                          style: style,
                          maxLines: 1,
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

// A mouse drags the wheel too, and it has no bar.
class _WheelBehavior extends ScrollBehavior {
  const _WheelBehavior();

  @override
  Set<PointerDeviceKind> get dragDevices => PointerDeviceKind.values.toSet();

  @override
  Widget buildScrollbar(
    BuildContext context,
    Widget child,
    ScrollableDetails details,
  ) => child;

  @override
  Widget buildOverscrollIndicator(
    BuildContext context,
    Widget child,
    ScrollableDetails details,
  ) => child;
}
