import 'package:chat_scroll_view/chat_scroll_view.dart';
import 'package:chat_scroll_view_example/src/feature/chat/widget/scroll_to_bottom_button.dart';
import 'package:chat_ui/chat_ui.dart';
import 'package:flutter/foundation.dart' show ValueListenable;
import 'package:flutter/widgets.dart';

/// The page-down button over a list of its own test, with the controller an
/// open chat would hold: made as the rig mounts, and made anew for another
/// source, list or baseline.
class PageDownRig extends StatefulWidget {
  /// The page-down of the list [controller] moves over [dataSource].
  const PageDownRig({
    required this.controller,
    required this.dataSource,
    this.bottomInset,
    this.isSelfMessage,
    this.lastSeenNewestId,
    this.reading,
    this.serverUnread,
    this.interceptTap,
    super.key,
  });

  /// The list.
  final ChatScrollController controller;

  /// Its messages.
  final ChatDataSource dataSource;

  /// The composer's room below the button.
  final ValueListenable<double>? bottomInset;

  /// Which messages are the user's own.
  final bool Function(IChatMessage message)? isSelfMessage;

  /// The newest message counted as seen; the controller's own when null.
  final ValueNotifier<int?>? lastSeenNewestId;

  /// Whether the chat can be seen; always when null.
  final ValueListenable<bool>? reading;

  /// The server's unread count.
  final ValueListenable<int?>? serverUnread;

  /// Asked before each press.
  final bool Function()? interceptTap;

  @override
  State<PageDownRig> createState() => _PageDownRigState();
}

class _PageDownRigState extends State<PageDownRig> {
  late PageDownController _pageDown;

  PageDownController _make() => PageDownController(
    viewport: PageDownViewport.of(widget.controller),
    dataSource: widget.dataSource,
    baseline: widget.lastSeenNewestId,
    isSelfMessage: widget.isSelfMessage,
    reading: widget.reading,
    serverUnread: widget.serverUnread,
    onPress: () => widget.interceptTap?.call() ?? false,
  );

  @override
  void initState() {
    super.initState();
    // Before the list's first layout, as an open chat makes it.
    _pageDown = _make();
  }

  @override
  void didUpdateWidget(PageDownRig oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (identical(oldWidget.controller, widget.controller) &&
        identical(oldWidget.dataSource, widget.dataSource) &&
        identical(oldWidget.lastSeenNewestId, widget.lastSeenNewestId) &&
        identical(oldWidget.reading, widget.reading)) {
      return;
    }
    _pageDown.dispose();
    _pageDown = _make();
  }

  @override
  void dispose() {
    _pageDown.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => ChatScrollToBottomButton(
    controller: _pageDown,
    bottomInset: widget.bottomInset,
  );
}
