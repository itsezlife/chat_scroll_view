import 'package:chrome_foundation/chrome_foundation.dart' show ChromeBackClaim;
import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';

/// The chat's say in its page's back.
///
/// The page pops by itself only while [leaves] says a back would leave it:
/// then the platform's back swipe pulls the page as it goes. With a layer of
/// the chat open the pop is refused, so the swipe pulls nothing, and [onBack]
/// closes that layer.
///
/// [leaves] is asked at each back, not followed as `PopScope.canPop` is: what
/// a back would close is spread over the chat's session, the keyboard and the
/// menus, and is only of interest at that moment.
class ChatBackScope extends StatefulWidget {
  /// Asks [leaves] and [onBack] for the page around [child].
  const ChatBackScope({
    required this.leaves,
    required this.onBack,
    required this.child,
    super.key,
  });

  /// Whether the system's back would leave the page now.
  final ValueGetter<bool> leaves;

  /// Runs a back the page did not take.
  final VoidCallback onBack;

  /// The chat.
  final Widget child;

  @override
  State<ChatBackScope> createState() => _ChatBackScopeState();
}

class _ChatBackScopeState extends State<ChatBackScope>
    implements PopEntry<Object?>, ValueListenable<bool> {
  ModalRoute<Object?>? _route;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final route = ModalRoute.of(context);
    if (identical(route, _route)) return;
    _route?.unregisterPopEntry(this);
    _route = route?..registerPopEntry(this);
  }

  // Before another page of the chat takes its place in the same frame: a page
  // on its way out is not asked. One that only moved registers again as its
  // dependencies change.
  @override
  void deactivate() {
    _route?.unregisterPopEntry(this);
    _route = null;
    super.deactivate();
  }

  @override
  ValueListenable<bool> get canPopNotifier => this;

  @override
  bool get value => widget.leaves();

  // It is read, never heard.
  @override
  void addListener(VoidCallback listener) {}

  @override
  void removeListener(VoidCallback listener) {}

  @override
  void onPopInvokedWithResult(bool didPop, Object? result) {
    // A popup, a menu or a peek over the chat closes itself.
    if (didPop || ChromeBackClaim.isHeldOn(_route)) return;
    widget.onBack();
  }

  @override
  void onPopInvoked(bool didPop) {}

  @override
  Widget build(BuildContext context) => widget.child;
}
