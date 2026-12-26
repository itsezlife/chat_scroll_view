import 'package:chat_scroll_view_example/src/feature/audio/controller/app_playback.dart';
import 'package:chat_ui/chat_ui.dart';
import 'package:chrome_foundation/chrome_foundation.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';

/// The player's bar as a row under a screen's header.
///
/// The screen lays [builder]'s stack over its list and keeps its height clear:
/// the bar comes and goes with what plays, in the platform's motion.
class SoundBars extends StatefulWidget {
  /// The bar of [playback] on a screen whose panels follow [policy] and look
  /// as [style] says.
  const SoundBars({
    required this.playback,
    required this.policy,
    required this.builder,
    this.style,
    super.key,
  });

  /// What plays.
  final AppPlayback playback;

  /// How the screen's panels stand and move.
  final HeaderPanelPolicy policy;

  /// How they look; the platform's over a chat when null.
  final HeaderPanelStyle? style;

  /// Builds the screen with the bar's stack and the height it takes now.
  final Widget Function(
    BuildContext context,
    Widget stack,
    ValueListenable<double> height,
  )
  builder;

  @override
  State<SoundBars> createState() => _SoundBarsState();
}

class _SoundBarsState extends State<SoundBars>
    with SingleTickerProviderStateMixin {
  late final PlayerBarPanel _bar = PlayerBarPanel(
    bar: widget.playback.bar,
    style: PlayerBarStyle.of(widget.playback.platform),
  );
  late final HeaderPanelController _panels = HeaderPanelController(
    vsync: this,
    policy: widget.policy,
    rows: _bar.rows,
  );

  @override
  void initState() {
    super.initState();
    _bar.addListener(_onBar);
  }

  void _onBar() => _panels.update(_bar.rows);

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _bar.width = ChromeWidthClass.of(context);
  }

  @override
  void didUpdateWidget(SoundBars oldWidget) {
    super.didUpdateWidget(oldWidget);
    _panels.policy = widget.policy;
  }

  @override
  void dispose() {
    _bar
      ..removeListener(_onBar)
      ..dispose();
    _panels.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => widget.builder(
    context,
    HeaderPanelStack(controller: _panels, style: widget.style),
    _panels.height,
  );
}
