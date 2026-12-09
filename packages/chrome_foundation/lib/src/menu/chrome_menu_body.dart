import 'dart:async';

import 'package:chrome_foundation/src/menu/chrome_menu_entry.dart';
import 'package:chrome_foundation/src/menu/chrome_menu_gesture.dart';
import 'package:chrome_foundation/src/menu/chrome_menu_pages.dart';
import 'package:chrome_foundation/src/menu/chrome_menu_style.dart';
import 'package:chrome_foundation/src/menu/classic_menu_look.dart';
import 'package:chrome_foundation/src/motion/chrome_menu_timing.dart';
import 'package:chrome_foundation/src/motion/chrome_motion_scope.dart';
import 'package:chrome_foundation/src/theme/chrome_theme_scope.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';

/// The rows, pages and gesture of a **chrome menu** without its overlay:
/// the menu a surface embeds beside its own content (a peek's card), placed
/// and moved by that surface, inside that surface's overlay.
///
/// The owner gives the press and the outside to it: [track], [release] and
/// [cancel] slide a held press over the rows as `ChromeMenuHandle` does,
/// [back] steps a page back, and the menu reads the one table
/// ([ChromeMenuGesture]). It has no entry, no outside layer, no back
/// listener and no close animation of its own: when the table closes it,
/// it tells [onClose] (nothing chosen) or [onChoose] (a row's work, which
/// the owner runs once it has started its own close), and the owner takes
/// it away with its surface.
final class ChromeMenuBodyController implements ChromeMenuRowHandle {
  /// A body of [entries], measured by [style]. [held] when a press that is
  /// still down opened it (its lift chooses the row it marked; past the
  /// rows, it pins the menu when [pinsOnLift]).
  ///
  /// [onChoose] gets the chosen row's work; null runs it after [onClose].
  ChromeMenuBodyController({
    required List<ChromeMenuEntry> entries,
    required VoidCallback onClose,
    ValueChanged<VoidCallback>? onChoose,
    ChromeMenuStyle style = ChromeMenuStyle.standard,
    bool held = false,
    bool pinsOnLift = true,
  }) : _onClose = onClose,
       _onChoose = onChoose,
       pager = ChromeMenuPager(entries: entries, style: style) {
    _dispatch(ChromeMenuEvent.open(byHold: held, pinsOnLift: pinsOnLift));
  }

  /// The pages and the marked row, for the body's view.
  @internal
  final ChromeMenuPager pager;

  final VoidCallback _onClose;
  final ValueChanged<VoidCallback>? _onChoose;
  final ValueNotifier<ChromeMenuPhase> _$phase = ValueNotifier(
    const ChromeMenuPhase.closed(),
  );
  final List<ValueChanged<ChromeMenuBodyChange>> _$changeListeners = [];
  var _$disposed = false;

  /// Where the menu is in [ChromeMenuGesture]'s table.
  ValueListenable<ChromeMenuPhase> get phase => _$phase;

  /// Whether the menu has closed or been disposed: it takes no input.
  bool get isClosed => _$disposed || _$phase.value is! ChromeMenuPhase$Open;

  /// The held press moved to [global]: marks the row under it.
  void track(Offset global) =>
      _dispatch(ChromeMenuEvent.slide(pager.hitAt(global)));

  /// The held press lifted: chooses the row it marked, or pins or closes
  /// as the controller was opened.
  void release() => _dispatch(const ChromeMenuEvent.lift());

  /// The held press was cancelled: unmarks the row.
  void cancel() => _dispatch(const ChromeMenuEvent.cancel());

  /// Steps a page back; false on the menu's own rows (the owner closes).
  bool back() {
    if (_$phase.value case ChromeMenuPhase$Open(:final depth) when depth > 0) {
      _dispatch(const ChromeMenuEvent.back());
      return true;
    }
    return false;
  }

  /// A row tapped.
  void tap(ChromeMenuHit hit) => _dispatch(ChromeMenuEvent.tap(hit));

  /// Closes the menu, as a chosen action does.
  @override
  void close() => _dispatch(const ChromeMenuEvent.close());

  /// Puts [entries] in place of the menu's first rows.
  void replaceEntries(List<ChromeMenuEntry> entries) {
    if (isClosed) return;
    if (pager.pages.length == 1) {
      _dispatch(const ChromeMenuEvent.slide(ChromeMenuHit.none()));
    }
    pager.replaceRoot(entries);
    _notify(ChromeMenuBodyChange.rowsReplaced);
  }

  /// Tells [listener] each time the rows shown change. Registering it
  /// twice is a no-op.
  void addChangeListener(ValueChanged<ChromeMenuBodyChange> listener) {
    if (!_$changeListeners.contains(listener)) _$changeListeners.add(listener);
  }

  /// Stops telling [listener].
  void removeChangeListener(ValueChanged<ChromeMenuBodyChange> listener) =>
      _$changeListeners.remove(listener);

  /// Lets go of the menu; further calls do nothing.
  void dispose() {
    if (_$disposed) return;
    _$disposed = true;
    _$changeListeners.clear();
    _$phase.dispose();
    pager.dispose();
  }

  void _notify(ChromeMenuBodyChange change) {
    for (final listener in List.of(_$changeListeners, growable: false)) {
      listener(change);
    }
  }

  void _dispatch(ChromeMenuEvent event) {
    if (_$disposed) return;
    final step = ChromeMenuGesture.step(_$phase.value, event);
    _$phase.value = step.phase;
    switch (step.effect) {
      case ChromeMenuEffect$None() || ChromeMenuEffect$Show():
        break;
      case ChromeMenuEffect$Mark(:final hit):
        pager.marked.value = hit;
      case ChromeMenuEffect$Choose(:final row):
        pager.marked.value = const ChromeMenuHit.none();
        final work = switch (pager.page[row]) {
          ChromeMenuAction(:final onSelected) => onSelected,
          _ => () {},
        };
        switch (_onChoose) {
          case final onChoose?:
            onChoose(work);
          case null:
            _onClose();
            work();
        }
      case ChromeMenuEffect$OpenPage(:final row):
        pager.marked.value = const ChromeMenuHit.none();
        if (pager.push(row)) _notify(ChromeMenuBodyChange.pageOpened);
      case ChromeMenuEffect$ClosePage():
        pager.marked.value = const ChromeMenuHit.none();
        if (pager.pop()) _notify(ChromeMenuBodyChange.pageClosed);
      case ChromeMenuEffect$Close():
        pager.marked.value = const ChromeMenuHit.none();
        _onClose();
    }
  }
}

/// How the rows of a [ChromeMenuBodyController] changed.
enum ChromeMenuBodyChange {
  /// A page opened over the rows shown.
  pageOpened,

  /// The page shown closed.
  pageClosed,

  /// The menu's first rows were replaced.
  rowsReplaced,
}

/// The card of a [ChromeMenuBodyController]'s menu at its natural size:
/// the rows of the page shown on the classic popup's surface, its corners
/// and shadow, resizing and sliding as a page opens or closes. The owner
/// places it and plays its appearance.
class ChromeMenuBody extends StatefulWidget {
  /// The body of [controller] in [look]'s colours and corners, at most
  /// [maxWidth] wide.
  const ChromeMenuBody({
    required this.controller,
    this.look = const ClassicMenuLook(),
    this.maxWidth = double.infinity,
    super.key,
  });

  /// The menu.
  final ChromeMenuBodyController controller;

  /// The colours, the corner radius and the palette of the card.
  final ClassicMenuLook look;

  /// The widest the card may be.
  final double maxWidth;

  @override
  State<ChromeMenuBody> createState() => _ChromeMenuBodyState();
}

class _ChromeMenuBodyState extends State<ChromeMenuBody>
    with SingleTickerProviderStateMixin {
  late final AnimationController _$page = AnimationController(
    vsync: this,
    value: 1,
  );
  Size? _pageFrom;
  Size _size = Size.zero;
  Curve _pageCurve = Curves.linear;
  bool _forward = true;

  @override
  void initState() {
    super.initState();
    _$page.addListener(_relayout);
    widget.controller.addChangeListener(_changed);
  }

  @override
  void didUpdateWidget(ChromeMenuBody oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (identical(oldWidget.controller, widget.controller)) return;
    oldWidget.controller.removeChangeListener(_changed);
    widget.controller.addChangeListener(_changed);
  }

  @override
  void dispose() {
    widget.controller.removeChangeListener(_changed);
    _$page.dispose();
    super.dispose();
  }

  void _relayout() {
    if (mounted) setState(() {});
  }

  void _changed(ChromeMenuBodyChange change) {
    if (!mounted) return;
    final forward = switch (change) {
      ChromeMenuBodyChange.pageOpened => true,
      ChromeMenuBodyChange.pageClosed => false,
      ChromeMenuBodyChange.rowsReplaced => null,
    };
    if (forward == null) {
      setState(() {});
      return;
    }
    final speed = ChromeMotionScope.of(context).speed;
    final page = ChromeMenuTiming.page.withSpeed(speed);
    setState(() {
      _pageFrom = _size;
      _forward = forward;
    });
    _pageCurve = page.curve;
    _$page
      ..duration = page.duration
      ..value = 0;
    unawaited(_$page.forward().orCancel.then((_) {}, onError: (Object _) {}));
  }

  @override
  Widget build(BuildContext context) {
    final controller = widget.controller;
    final look = widget.look;
    final palette = look.palette ?? ChromeThemeScope.paletteOf(context);
    final colors = look.colorsOf(palette);
    final target = controller.pager.sizeOf(context, widget.maxWidth);
    final t = _pageCurve.transform(_$page.value);
    final size = switch (_pageFrom) {
      final from? when _$page.isAnimating => Size.lerp(from, target, t)!,
      _ => target,
    };
    _size = size;
    final radius = BorderRadius.circular(look.cornerRadius);
    Widget card = DecoratedBox(
      decoration: BoxDecoration(
        borderRadius: radius,
        boxShadow: [
          BoxShadow(
            color: palette.shadow.withValues(alpha: 0.18),
            blurRadius: 12,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: ClipRRect(
        borderRadius: radius,
        child: ColoredBox(
          color: palette.surface,
          child: SizedBox.fromSize(
            size: size,
            child: ChromeMenuRowsScope(
              colors: colors,
              child: ChromeMenuPageRows(
                pager: controller.pager,
                handle: controller,
                onTap: controller.tap,
                colors: colors,
                height: size.height,
                width: target.width,
                slide: _$page.isAnimating ? (1 - t) * (_forward ? 1 : -1) : 0,
              ),
            ),
          ),
        ),
      ),
    );
    if (look.palette case final own?) {
      card = ChromeThemeScope(palette: own, child: card);
    }
    return Semantics(container: true, explicitChildNodes: true, child: card);
  }
}
