import 'package:chat_ui/chat_ui.dart' show HeldOpenRoute;
import 'package:flutter/cupertino.dart';

/// The route every page of the app is pushed with, a chat first of all: the
/// iOS slide with its parallax and edge-swipe back, over a page that keeps
/// painting.
///
/// Mirrors the route the product this demo measures against opens its chats
/// with, because the cost of opening a chat is mostly what the transition
/// makes the wallpaper, the glass and the first rows do:
///
/// - **Not opaque.** The chat list goes on painting under the sliding chat,
///   as it does in the product, so a suite measures both layers.
/// - **220 ms** both ways, shorter than the platform's 500 ms: long enough
///   to read as a slide, short enough that a slow first frame shows as a
///   visible hitch rather than hiding in the curve.
/// - **Held.** Opened through a `HeldOpen`, the chat is built at the tap
///   and slides in once its first rows are laid out (or the hold's timeout
///   passes), never as an empty page.
class AppPageRoute<T> extends PageRoute<T>
    with CupertinoRouteTransitionMixin<T>, HeldOpenRoute<T> {
  /// Slides [builder]'s page in.
  ///
  /// [overChat] for a page that opens over a chat and stops its animations.
  AppPageRoute({required this.builder, this.overChat = false, super.settings})
    : expanded = false;

  /// The page of a chat preview opened fully: the card already fills the
  /// window, so it comes in with no transition (and still slides out on
  /// back).
  AppPageRoute.expanded({required this.builder, super.settings})
    : expanded = true,
      overChat = false;

  /// Whether the page came from a preview, with no push transition.
  final bool expanded;

  /// Whether the page is laid over a chat, whose animations stand still
  /// while it is open; a chat and the pages around the list are not.
  final bool overChat;

  /// Builds the page.
  final WidgetBuilder builder;

  /// Length of the push and the pop.
  static const Duration duration = Duration(milliseconds: 220);

  @override
  Widget buildContent(BuildContext context) => builder(context);

  @override
  String? get title => null;

  @override
  bool get opaque => false;

  @override
  Color? get barrierColor => null;

  @override
  bool get maintainState => true;

  @override
  Duration get transitionDuration => expanded ? Duration.zero : duration;

  @override
  Duration get reverseTransitionDuration => duration;
}
