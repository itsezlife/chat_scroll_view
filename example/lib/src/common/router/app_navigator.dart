import 'package:flutter/widgets.dart';

/// How the app opens pages, sheets and dialogs, and how a page's own back
/// leaves it: the one place that pushes on a navigator, and the guard
/// against a burst of taps.
///
/// A page opens one thing at a time. What it opened through [push] or
/// [open] keeps it busy until that has gone, so two taps in one frame, on
/// the same button or on two, open one page; the page that opened opens its
/// own meanwhile. A [back] that left a page leaves it busy for good: the
/// page is on its way out, and a second back would leave the one under it.
///
/// | Opens | Through |
/// |---|---|
/// | a page, from a tap | [push] |
/// | a package's surface (an alert, a box, the media viewer), from a tap | [open], around its own `show` |
/// | an app sheet | `AppSheet.show`, which goes through [open] |
/// | a surface no tap asked for (a running save's progress) | [raise], never dropped |
/// | a chat from the list | `HeldOpen.push`, which has the guard of its own |
///
/// The keyboard goes down on every open by the navigator's observer
/// (`AppSurfaceKeyboard`), not here: it covers what packages push too.
abstract final class AppNavigator {
  /// Pushes [route] over the page around [context]; completes with what it
  /// pops, or with null at once when the page is already opening something.
  static Future<T?> push<T>(BuildContext context, Route<T> route) =>
      open(context, () => Navigator.of(context).push(route));

  /// Runs [show], which opens a surface over the page around [context] and
  /// completes once it has gone; answers null at once, running nothing,
  /// when the page is already opening something.
  static Future<T?> open<T>(
    BuildContext context,
    Future<T?> Function() show,
  ) async {
    final page = _AppPage.of(context);
    if (page.isBusy) return null;
    page.opening = true;
    try {
      return await show();
    } finally {
      page.opening = false;
    }
  }

  /// Leaves the page around [context], as its back button does: once, only
  /// while it is the page on top, and not while it is opening something. A
  /// page that keeps the back for itself (its `PopScope`) stays as it was.
  static Future<void> back(BuildContext context) async {
    final page = _AppPage.of(context);
    final navigator = Navigator.of(context);
    final top = _topOf(navigator);
    if (page.isBusy || top == null || !page.isOf(top)) return;
    await navigator.maybePop();
    if (!top.isActive) page.left = true;
  }

  /// Pushes [route] on [navigator] over whatever is open: for a surface the
  /// app raises by itself, which a page busy with another must not drop.
  static Future<T?> raise<T>(NavigatorState navigator, Route<T> route) =>
      navigator.push(route);

  // The route on top: `popUntil` tests it first and pops nothing on a yes.
  static Route<Object?>? _topOf(NavigatorState navigator) {
    Route<Object?>? top;
    navigator.popUntil((route) {
      top = route;
      return true;
    });
    return top;
  }
}

/// What a page is opening, for as long as the page lives.
///
/// Told by the storage bucket every route gives its page: the only mark of
/// a route its page's contexts read without depending on it. Through
/// `ModalRoute.of` the page would rebuild whenever something opens over it
/// or closes, in the very frame the transition starts.
final class _AppPage {
  _AppPage._(this._bucket);

  /// The page around [context]; outside a route, its navigator.
  factory _AppPage.of(BuildContext context) {
    final bucket = PageStorage.maybeOf(context) ?? Navigator.of(context);
    return _pages[bucket] ??= _AppPage._(bucket);
  }

  static final Expando<_AppPage> _pages = Expando('AppNavigator pages');

  final Object _bucket;

  /// Whether what the page opened is still there.
  bool opening = false;

  /// Whether the page's own back has left it.
  bool left = false;

  /// Whether the page opens nothing now.
  bool get isBusy => opening || left;

  /// Whether this is the page of [route].
  bool isOf(Route<Object?> route) => switch (route) {
    ModalRoute(:final subtreeContext?) => identical(
      PageStorage.maybeOf(subtreeContext),
      _bucket,
    ),
    _ => false,
  };
}
