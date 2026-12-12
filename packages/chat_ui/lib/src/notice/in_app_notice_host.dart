import 'dart:async';

import 'package:chat_ui/src/notice/in_app_notice_banner.dart';
import 'package:chat_ui/src/notice/in_app_notice_controller.dart';
import 'package:chat_ui/src/notice/notification_strings_words.dart';
import 'package:chrome_foundation/chrome_foundation.dart';
import 'package:content_model/content_model.dart';
import 'package:flutter/widgets.dart';

/// Where the in-app notice banner shows: over [child], at the top of the
/// window, inside its top inset.
///
/// A window-level notice: it belongs to no route or surface, so the host
/// puts it above its navigator (an app's `builder`), where every route is
/// [child]. It puts the chrome's text root under itself.
///
/// It draws [controller]'s banner and moves it:
///
/// - a banner slides down from above the window
///   ([ChromeNoticeBannerTiming.slide]); a newer one slides in as the old
///   one slides out;
/// - a tap opens the banner's chat ([InAppNoticeController.open]), once: a
///   leaving banner takes no touch;
/// - a drag past [InAppNoticeBannerMetrics.holdAfter] stops the timer; up
///   follows the finger, down rubber-bands; let go far or fast enough up it
///   goes, down it opens the chat, otherwise it settles back
///   ([ChromeNoticeBannerTiming.settle]) and shows its whole time again.
///
/// The look is [InAppNoticeBanner] in [metrics] and [form] unless
/// [bannerBuilder] draws its own.
class InAppNoticeHost extends StatefulWidget {
  /// A host of [controller]'s banners over [child].
  const InAppNoticeHost({
    required this.controller,
    required this.child,
    this.metrics = InAppNoticeBannerMetrics.ios,
    this.form = NoticeTitleForm.apple,
    this.bannerBuilder,
    this.avatarBuilder,
    super.key,
  });

  /// The banner's behaviour.
  final InAppNoticeController controller;

  /// The app under the banner.
  final Widget child;

  /// The banner's geometry and drag rules.
  final InAppNoticeBannerMetrics metrics;

  /// How the title and body are put together.
  final NoticeTitleForm form;

  /// Draws a banner of its own in place of [InAppNoticeBanner], within
  /// [metrics]' box.
  final Widget Function(BuildContext context, MessageNotice notice)?
  bannerBuilder;

  /// Draws the chat's picture in the stock banner.
  final Widget Function(BuildContext context, MessageNotice notice)?
  avatarBuilder;

  @override
  State<InAppNoticeHost> createState() => _InAppNoticeHostState();
}

class _InAppNoticeHostState extends State<InAppNoticeHost>
    with TickerProviderStateMixin {
  final List<_Entry> _$entries = [];
  bool _$started = false;

  @override
  void initState() {
    super.initState();
    widget.controller.addListener(_changed);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    // The motion speed is read from the tree, so a banner already showing
    // is picked up here, not in initState.
    if (_$started) return;
    _$started = true;
    _changed(build: false);
  }

  @override
  void didUpdateWidget(InAppNoticeHost oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!identical(oldWidget.controller, widget.controller)) {
      oldWidget.controller.removeListener(_changed);
      widget.controller.addListener(_changed);
      _changed();
    }
  }

  @override
  void dispose() {
    widget.controller.removeListener(_changed);
    for (final entry in _$entries) {
      entry.dispose();
    }
    super.dispose();
  }

  _Entry? get _current => switch (_$entries) {
    [..., final last] when !last.leaving => last,
    _ => null,
  };

  void _changed({bool build = true}) {
    final next = widget.controller.value;
    final current = _current;
    if (current?.banner == next) return;
    if (current != null) _leave(current);
    if (next != null) {
      final speed = ChromeMotionScope.of(context).speed;
      final entry = _Entry(
        next,
        slide: AnimationController(
          vsync: this,
          duration: ChromeNoticeBannerTiming.slide.withSpeed(speed).duration,
        ),
        settle: AnimationController(
          vsync: this,
          duration: ChromeNoticeBannerTiming.settle.withSpeed(speed).duration,
        ),
      );
      entry.settle.addListener(() {
        entry.drag =
            entry.settleFrom *
            (1 -
                ChromeNoticeBannerTiming.settle.curve.transform(
                  entry.settle.value,
                ));
        if (mounted) setState(() {});
      });
      _$entries.add(entry);
      unawaited(entry.slide.forward());
    }
    if (build) setState(() {});
  }

  void _leave(_Entry entry) {
    entry
      ..leaving = true
      ..settle.stop();
    unawaited(
      entry.slide.reverse().whenComplete(() {
        if (!mounted || !_$entries.remove(entry)) return;
        entry.dispose();
        setState(() {});
      }),
    );
  }

  // --- Gestures ---------------------------------------------------------------

  void _dragUpdate(_Entry entry, DragUpdateDetails details) {
    if (entry.leaving) return;
    entry.settle.stop();
    entry.drag += details.delta.dy;
    if (!entry.held && entry.drag.abs() > widget.metrics.holdAfter) {
      entry.held = true;
      widget.controller.hold();
    }
    setState(() {});
  }

  void _dragEnd(_Entry entry, DragEndDetails details) {
    if (entry.leaving) return;
    final metrics = widget.metrics;
    final offset = metrics.offsetOf(entry.drag);
    final velocity = details.velocity.pixelsPerSecond.dy;
    if (offset < -metrics.dismissDistance ||
        velocity < -metrics.dismissVelocity) {
      widget.controller.dismiss();
      return;
    }
    if (offset > metrics.openDistance || velocity > metrics.openVelocity) {
      widget.controller.open();
      return;
    }
    _settle(entry, resume: true);
  }

  void _settle(_Entry entry, {required bool resume}) {
    if (entry.leaving) return;
    entry.settleFrom = entry.drag;
    unawaited(entry.settle.forward(from: 0));
    if (entry.held && resume) widget.controller.release();
    entry.held = false;
  }

  // --- Drawing ----------------------------------------------------------------

  @override
  Widget build(BuildContext context) {
    final metrics = widget.metrics;
    final top = metrics.topOf(MediaQuery.paddingOf(context).top);
    return Stack(
      children: [
        widget.child,
        for (final entry in _$entries)
          Positioned(
            key: ObjectKey(entry),
            top: 0,
            left: 0,
            right: 0,
            child: ChromeTextRoot(
              child: AnimatedBuilder(
                animation: entry.slide,
                builder: (context, child) {
                  final shown = ChromeNoticeBannerTiming.slide.curve.transform(
                    entry.slide.value,
                  );
                  final hidden = -(top + metrics.height);
                  return Transform.translate(
                    offset: Offset(
                      0,
                      top + hidden * (1 - shown) + metrics.offsetOf(entry.drag),
                    ),
                    child: child,
                  );
                },
                child: Align(
                  alignment: Alignment.topCenter,
                  child: ConstrainedBox(
                    constraints: BoxConstraints(maxWidth: metrics.maxWidth),
                    child: Padding(
                      padding: EdgeInsets.symmetric(
                        horizontal: metrics.sideInset,
                      ),
                      child: IgnorePointer(
                        ignoring: entry.leaving,
                        child: _gestures(context, entry),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
      ],
    );
  }

  Widget _gestures(BuildContext context, _Entry entry) {
    final notice = entry.banner.notice;
    final text = NoticeText.of(
      notice,
      strings: NotificationStringsWords.of(ChromeStringsScope.of(context)),
      form: widget.form,
    );
    return Semantics(
      container: true,
      liveRegion: true,
      button: true,
      label: '${text.title}: ${text.body}',
      hint: ChromeStringsScope.notificationOf(context).bannerHint,
      onTap: widget.controller.open,
      child: ExcludeSemantics(
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: widget.controller.open,
          onVerticalDragUpdate: (details) => _dragUpdate(entry, details),
          onVerticalDragEnd: (details) => _dragEnd(entry, details),
          onVerticalDragCancel: () => _settle(entry, resume: false),
          child:
              widget.bannerBuilder?.call(context, notice) ??
              InAppNoticeBanner(
                notice: notice,
                metrics: widget.metrics,
                form: widget.form,
                avatarBuilder: widget.avatarBuilder,
              ),
        ),
      ),
    );
  }
}

/// One banner on screen: coming, shown, or leaving.
final class _Entry {
  _Entry(this.banner, {required this.slide, required this.settle});

  final InAppNotice banner;

  /// 0 above the window, 1 in place.
  final AnimationController slide;

  /// A let-go card's way back to its place.
  final AnimationController settle;

  /// How far the finger moved it, down positive.
  double drag = 0;

  /// Where [settle] brings [drag] back from.
  double settleFrom = 0;

  /// Whether a drag stopped its timer.
  bool held = false;

  /// Whether it is on its way out.
  bool leaving = false;

  void dispose() {
    slide.dispose();
    settle.dispose();
  }
}
