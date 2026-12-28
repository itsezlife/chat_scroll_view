import 'package:chat_ui/src/player/player_bar_controller.dart';
import 'package:chat_ui/src/player/player_bar_state.dart';
import 'package:chat_ui/src/player/skin/player_bar_row.dart';
import 'package:chat_ui/src/player/skin/player_bar_slots.dart';
import 'package:chat_ui/src/player/skin/player_bar_style.dart';
import 'package:chrome_foundation/chrome_foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:mpx_player/mpx_player.dart' show PlaybackSlotKind;

/// The player bar for a screen's own header panel stack: no row while the bar
/// is hidden, one while it shows.
///
/// ```dart
/// final player = PlayerBarPanel(bar: bar, style: style);
/// final stack = HeaderPanelController(
///   vsync: this,
///   policy: policy,
///   rows: [...pins, ...player.rows],
/// );
/// player.addListener(() => stack.update([...pins, ...player.rows]));
/// ```
///
/// A stack made with [rows] has the row open on its first frame. Listeners
/// hear only what the stack has to know: that the row comes, goes or changes
/// its place; what it shows it follows itself.
class PlayerBarPanel extends ChangeNotifier {
  /// The panel of [bar], whose owner disposes it.
  PlayerBarPanel({
    required this.bar,
    required PlayerBarStyle style,
    this.slots = const PlayerBarSlots(),
  }) : _style = style {
    bar.addListener(_refresh);
    _refresh();
    _enters = true;
  }

  /// The row's id in its stack.
  static const Object id = 'player bar';

  /// What it shows.
  final PlayerBarController bar;

  /// The parts the host draws.
  final PlayerBarSlots slots;

  bool _enters = false;
  bool _isDisposed = false;

  /// How the row looks.
  PlayerBarStyle get style => _style;
  PlayerBarStyle _style;
  set style(PlayerBarStyle value) {
    if (value == _style) return;
    _style = value;
    _row = null;
    _refresh(isNew: false);
  }

  /// The window's width class, for a style with no bar in a narrow one; null
  /// where the screen does not ask.
  ChromeWidthClass? get width => _width;
  ChromeWidthClass? _width;
  set width(ChromeWidthClass? value) {
    if (value == _width) return;
    _width = value;
    _refresh(isNew: false);
  }

  /// The row, or none.
  List<HeaderPanelRow> get rows => _rows;
  List<HeaderPanelRow> _rows = const [];
  HeaderPanelRow? _row;

  void _refresh({bool isNew = true}) {
    if (_isDisposed) return;
    final kind = switch (bar.value) {
      PlayerBarState$Shown(:final slot)
          when _width == null || _style.showsAt(_width!) =>
        switch (slot) {
          PlaybackSlotKind.voice => HeaderPanelKind.listening,
          PlaybackSlotKind.music => HeaderPanelKind.playing,
        },
      _ => null,
    };
    final row = kind == null
        ? null
        : _row?.kind == kind
        ? _row
        : _make(kind, enters: isNew && _enters && _rows.isEmpty);
    if (identical(row, _rows.firstOrNull)) return;
    _row = row;
    _rows = [?row];
    notifyListeners();
  }

  HeaderPanelRow _make(HeaderPanelKind kind, {required bool enters}) {
    final style = _style;
    return HeaderPanelRow(
      id: id,
      kind: kind,
      extent: style.extent,
      leaveHold: style.leaveHold,
      builder: (_) =>
          PlayerBarRow(bar: bar, style: style, slots: slots, enters: enters),
    );
  }

  @override
  void dispose() {
    _isDisposed = true;
    bar.removeListener(_refresh);
    super.dispose();
  }
}
