import 'package:chat_scroll_view_example/src/feature/audio/controller/app_playback.dart';
import 'package:chat_ui/chat_ui.dart';
import 'package:chrome_foundation/chrome_foundation.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';

/// The player's bar as a row under a screen's header.
///
/// The screen lays [builder]'s stack over its list and keeps the panels'
/// height clear: the bar comes and goes with what plays, in the platform's
/// motion, among the screen's own [rows].
class SoundBars extends StatefulWidget {
  /// The bar of [playback] on a screen whose panels follow [policy] and look
  /// as [style] says.
  const SoundBars({
    required this.playback,
    required this.policy,
    required this.builder,
    this.style,
    this.rows = const [],
    super.key,
  });

  /// What plays; null for a screen with no player.
  final AppPlayback? playback;

  /// How the screen's panels stand and move.
  final HeaderPanelPolicy policy;

  /// How they look; the platform's over a chat when null.
  final HeaderPanelStyle? style;

  /// The screen's own panels beside the bar.
  final List<HeaderPanelRow> rows;

  /// Builds the screen with the panels, as they are now, and their stack.
  final Widget Function(
    BuildContext context,
    HeaderPanelController panels,
    Widget stack,
  )
  builder;

  @override
  State<SoundBars> createState() => _SoundBarsState();
}

class _SoundBarsState extends State<SoundBars>
    with SingleTickerProviderStateMixin {
  late final PlayerBarPanel? _bar = switch (widget.playback) {
    final playback? => PlayerBarPanel(
      bar: playback.bar,
      style: PlayerBarStyle.of(playback.platform),
    ),
    null => null,
  };
  late final HeaderPanelController _panels = HeaderPanelController(
    vsync: this,
    policy: widget.policy,
    rows: _rows,
  );

  @override
  void initState() {
    super.initState();
    _bar?.addListener(_onRows);
  }

  List<HeaderPanelRow> get _rows => [...widget.rows, ...?_bar?.rows];

  void _onRows() {
    if (mounted) _panels.update(_rows);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _bar?.width = ChromeWidthClass.of(context);
  }

  @override
  void didUpdateWidget(SoundBars oldWidget) {
    super.didUpdateWidget(oldWidget);
    _panels.policy = widget.policy;
    if (!listEquals(oldWidget.rows, widget.rows)) {
      // What follows the panels is laid out by them: not while it builds.
      WidgetsBinding.instance.addPostFrameCallback((_) => _onRows());
    }
  }

  @override
  void dispose() {
    _bar
      ?..removeListener(_onRows)
      ..dispose();
    _panels.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => widget.builder(
    context,
    _panels,
    HeaderPanelStack(controller: _panels, style: widget.style),
  );
}
