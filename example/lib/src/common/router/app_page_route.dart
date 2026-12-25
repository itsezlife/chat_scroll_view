import 'package:chat_scroll_view_example/src/common/router/app_dismissible_page.dart';
import 'package:chat_ui/chat_ui.dart' show HeldOpenRoute;
import 'package:chrome_foundation/chrome_foundation.dart' show ChromeThemeScope;
import 'package:dismissible_page/dismissible_page.dart';
import 'package:flutter/widgets.dart';

/// The route every page of the app is pushed with, a chat first of all.
///
/// - **Each platform's own transition** ([DismissibleRouteStyle.platform]),
///   adapted to a slow device and a low battery.
/// - **Closed by a drag** from any point of the page ([AppDismissiblePage]):
///   the page below shows and grows back as the page goes.
/// - **Pulled by the system's back swipe** (Android 14 and later), unless a
///   pop entry refuses the pop: the back then closes what is open in the page
///   and nothing moves.
/// - **Held.** Opened through a `HeldOpen`, the chat is built at the tap
///   and comes in once its first rows are laid out (or the hold's timeout
///   passes), never as an empty page.
class AppPageRoute<T> extends PageRoute<T>
    with DismissibleRouteTransitionMixin<T>, HeldOpenRoute<T> {
  /// Opens [builder]'s page.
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

  /// The platform's, over the colour the app's pages stand on: what shows
  /// around a page below that a drag scales down.
  @override
  DismissibleRouteStyle get style => switch (navigator) {
    final navigator? => DismissibleRouteStyle.platform.withBelowBackground(
      ChromeThemeScope.chatListOf(navigator.context).background,
    ),
    null => DismissibleRouteStyle.platform,
  };

  @override
  Widget buildContent(BuildContext context) =>
      AppDismissiblePage(child: Builder(builder: builder));

  @override
  bool get maintainState => true;

  @override
  Duration get transitionDuration =>
      expanded ? Duration.zero : super.transitionDuration;
}
