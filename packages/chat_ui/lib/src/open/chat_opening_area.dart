import 'dart:async';
import 'dart:ui' show lerpDouble;

import 'package:chat_ui/src/open/chat_opening_controller.dart';
import 'package:chat_ui/src/open/chat_opening_policy.dart';
import 'package:chrome_foundation/chrome_foundation.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';

/// How the forms of [ChatOpeningArea] look and move.
@immutable
class ChatOpeningStyle {
  /// A spinner [arc] wide in a disc of [disc].
  const ChatOpeningStyle({
    required this.disc,
    required this.arc,
    required this.stroke,
    required this.enter,
    required this.leave,
    required this.enterScale,
    required this.leaveScale,
    required this.skeletonLeave,
  });

  /// Android's: 28 in 36, growing from 0.3 in 150 ms and going the same way.
  static const ChatOpeningStyle android = ChatOpeningStyle(
    disc: 36,
    arc: 28,
    stroke: 2,
    enter: MotionSpec(Duration(milliseconds: 150), Curves.easeInOut),
    leave: MotionSpec(Duration(milliseconds: 150), Curves.easeInOut),
    enterScale: 0.3,
    leaveScale: 0.3,
    skeletonLeave: MotionSpec(Duration(milliseconds: 200), Curves.easeOut),
  );

  /// iOS's: 22 in 30, fading in over 0.3 s and shrinking away.
  static const ChatOpeningStyle iOS = ChatOpeningStyle(
    disc: 30,
    arc: 22,
    stroke: 2,
    enter: MotionSpec(Duration(milliseconds: 300), Curves.easeInOut),
    leave: MotionSpec(Duration(milliseconds: 300), Curves.easeInOut),
    enterScale: 1,
    leaveScale: 0.1,
    skeletonLeave: MotionSpec(Duration(milliseconds: 300), Curves.easeOut),
  );

  /// A browser's: there at once, and gone as the messages stand.
  static const ChatOpeningStyle web = ChatOpeningStyle(
    disc: 54,
    arc: 42,
    stroke: 3,
    enter: MotionSpec(Duration.zero, Curves.linear),
    leave: MotionSpec(Duration.zero, Curves.linear),
    enterScale: 1,
    leaveScale: 1,
    skeletonLeave: MotionSpec(Duration.zero, Curves.linear),
  );

  /// The preset of [platform]; [isWeb] wins over it. A desktop app has none
  /// of its own: its policy shows no spinner, and a host's that does takes
  /// Android's.
  static ChatOpeningStyle forPlatform(
    TargetPlatform platform, {
    required bool isWeb,
  }) => switch (platform) {
    _ when isWeb => web,
    TargetPlatform.iOS => iOS,
    _ => android,
  };

  /// The disc's diameter.
  final double disc;

  /// The spinner's, inside it.
  final double arc;

  /// The width of the spinner's line.
  final double stroke;

  /// How the spinner comes.
  final MotionSpec enter;

  /// How it goes.
  final MotionSpec leave;

  /// The size it comes from.
  final double enterScale;

  /// The size it goes to.
  final double leaveScale;

  /// How the skeleton fades over the messages that take its place.
  final MotionSpec skeletonLeave;
}

/// What stands where a chat's messages go until they are there, by
/// [controller]: over the wallpaper, under the header and the composer.
///
/// Kept in the page as the messages land, it leaves over them and then takes
/// no part in the page. Only the failure takes presses.
class ChatOpeningArea extends StatefulWidget {
  /// The area of [controller].
  const ChatOpeningArea({
    required this.controller,
    required this.fill,
    required this.ink,
    required this.skeleton,
    required this.failure,
    this.sent,
    this.insets = EdgeInsets.zero,
    this.style,
    this.semanticLabel,
    super.key,
  });

  /// Says which form stands.
  final ChatOpeningController controller;

  /// The spinner's disc: the colour of the chat's service messages.
  final Color fill;

  /// The spinner on it.
  final Color ink;

  /// The shapes of messages, over the whole area; the messages sent
  /// meanwhile under them where the policy keeps both
  /// ([ChatOpeningSent.underSkeleton]).
  final WidgetBuilder skeleton;

  /// The messages sent meanwhile, over the whole area; nothing without one.
  final WidgetBuilder? sent;

  /// What went wrong, in the middle.
  final WidgetBuilder failure;

  /// What the header and the composer cover.
  final EdgeInsets insets;

  /// The look; the platform's without one.
  final ChatOpeningStyle? style;

  /// What a screen reader says of a chat that opens; nothing without one.
  final String? semanticLabel;

  /// Key of the spinner, for a test to find.
  static const ValueKey<String> spinnerKey = ValueKey<String>(
    'chat-opening-spinner',
  );

  /// Key of the skeleton.
  static const ValueKey<String> skeletonKey = ValueKey<String>(
    'chat-opening-skeleton',
  );

  @override
  State<ChatOpeningArea> createState() => _ChatOpeningAreaState();
}

class _ChatOpeningAreaState extends State<ChatOpeningArea>
    with SingleTickerProviderStateMixin {
  late final AnimationController _$shown;

  // What is drawn: the form that stands, or the one leaving.
  ChatOpeningForm _form = ChatOpeningForm.none;
  bool _leaving = false;

  ChatOpeningStyle get _style =>
      widget.style ??
      ChatOpeningStyle.forPlatform(defaultTargetPlatform, isWeb: kIsWeb);

  @override
  void initState() {
    super.initState();
    _$shown = AnimationController(vsync: this)..addStatusListener(_onStatus);
    widget.controller.addListener(_onChanged);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _follow();
  }

  @override
  void didUpdateWidget(ChatOpeningArea oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (identical(oldWidget.controller, widget.controller)) return;
    oldWidget.controller.removeListener(_onChanged);
    widget.controller.addListener(_onChanged);
    _follow();
  }

  @override
  void dispose() {
    widget.controller.removeListener(_onChanged);
    _$shown.dispose();
    super.dispose();
  }

  void _onChanged() => setState(_follow);

  void _onStatus(AnimationStatus status) {
    if (status != AnimationStatus.dismissed || !_leaving) return;
    setState(() {
      _leaving = false;
      _form = ChatOpeningForm.none;
    });
  }

  // Takes the form the controller says now: a form comes in, gives way to
  // another at once, or leaves.
  void _follow() {
    final next = widget.controller.formIn(
      ChromeWidthClass.fromSize(
        MediaQuery.sizeOf(context),
        landscapePhoneIsCompact: true,
      ),
    );
    if (next == ChatOpeningForm.none) {
      if (_form == ChatOpeningForm.none || _leaving) return;
      final leave = switch (_form) {
        ChatOpeningForm.spinner => _style.leave,
        ChatOpeningForm.skeleton => _style.skeletonLeave,
        // The chat's own rows stand where these stood.
        ChatOpeningForm.sent ||
        ChatOpeningForm.failure ||
        ChatOpeningForm.none => const MotionSpec(Duration.zero, Curves.linear),
      };
      final duration = _scaled(leave);
      if (duration == Duration.zero) {
        _form = ChatOpeningForm.none;
        _$shown.value = 0;
        return;
      }
      _leaving = true;
      _$shown.reverseDuration = duration;
      unawaited(_$shown.reverse());
      return;
    }
    if (next == _form && !_leaving) return;
    _leaving = false;
    _form = next;
    final enter = next == ChatOpeningForm.spinner
        ? _scaled(_style.enter)
        : Duration.zero;
    if (enter == Duration.zero) {
      _$shown.value = 1;
      return;
    }
    _$shown.duration = enter;
    unawaited(_$shown.forward(from: 0));
  }

  Duration _scaled(MotionSpec spec) =>
      ChromeMotionScope.of(context).speed.scale(spec.duration);

  @override
  Widget build(BuildContext context) => switch (_form) {
    ChatOpeningForm.none => const SizedBox.shrink(),
    ChatOpeningForm.failure => Padding(
      padding: widget.insets,
      child: Center(child: widget.failure(context)),
    ),
    ChatOpeningForm.sent => IgnorePointer(
      child: widget.sent?.call(context) ?? const SizedBox.shrink(),
    ),
    ChatOpeningForm.skeleton => _waiting(
      FadeTransition(
        key: ChatOpeningArea.skeletonKey,
        opacity: _$shown.drive(CurveTween(curve: _style.skeletonLeave.curve)),
        child: widget.skeleton(context),
      ),
    ),
    ChatOpeningForm.spinner => _waiting(
      Padding(
        padding: widget.insets,
        child: Center(child: _spinner()),
      ),
    ),
  };

  Widget _waiting(Widget form) => IgnorePointer(
    child: Semantics(
      container: true,
      liveRegion: !_leaving,
      label: _leaving ? null : widget.semanticLabel,
      child: ExcludeSemantics(child: form),
    ),
  );

  Widget _spinner() {
    final style = _style;
    return AnimatedBuilder(
      key: ChatOpeningArea.spinnerKey,
      animation: _$shown,
      builder: (context, child) {
        final t = (_leaving ? style.leave : style.enter).curve.transform(
          _$shown.value,
        );
        final from = _leaving ? style.leaveScale : style.enterScale;
        return Opacity(
          opacity: t,
          child: Transform.scale(scale: lerpDouble(from, 1, t), child: child),
        );
      },
      child: DecoratedBox(
        decoration: BoxDecoration(color: widget.fill, shape: BoxShape.circle),
        child: SizedBox.square(
          dimension: style.disc,
          child: Center(
            child: ChromeSpinner(
              extent: style.arc,
              strokeWidth: style.stroke,
              inset: style.stroke,
              color: widget.ink,
            ),
          ),
        ),
      ),
    );
  }
}
