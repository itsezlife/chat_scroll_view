import 'package:chat_ui/src/record/skin/chat_record_preview_row.dart';
import 'package:chat_ui/src/record/skin/chat_record_round_skin.dart';
import 'package:chat_ui/src/record/skin/chat_record_trim_strip.dart';
import 'package:chrome_foundation/chrome_foundation.dart';
import 'package:flutter/widgets.dart';

/// The composer's panel while a recorded round video waits to be sent: a
/// button that throws it away and the trim line. The picture itself stays over
/// the chat (`ChatRecordRound`), and the composer's own button sends.
///
/// The host shows it while the control's panel is the preview and
/// `skin.take` is not null.
class ChatRecordRoundPreview extends StatefulWidget {
  /// The row of [skin]'s take.
  const ChatRecordRoundPreview({
    required this.skin,
    this.frameBuilder,
    this.deleteBuilder,
    this.trimBuilder,
    super.key,
  });

  /// What is drawn.
  final ChatRecordRoundSkin skin;

  /// The pictures of the video along the line; null for a plain colour.
  final ChatRecordTrimFrameBuilder? frameBuilder;

  /// The button that throws the take away, which calls `skin.discard`; null
  /// for the stock one.
  final WidgetBuilder? deleteBuilder;

  /// The trim line; null for a [ChatRecordTrimStrip].
  final WidgetBuilder? trimBuilder;

  @override
  State<ChatRecordRoundPreview> createState() => _ChatRecordRoundPreviewState();
}

class _ChatRecordRoundPreviewState extends State<ChatRecordRoundPreview>
    with SingleTickerProviderStateMixin {
  late final AnimationController _enter = AnimationController(vsync: this);
  Animation<double> _shown = kAlwaysCompleteAnimation;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_enter.isAnimating || _enter.isCompleted) return;
    final spec = widget.skin.spec.trim;
    // A take kept from before has no control to wait for.
    final delay = widget.skin.wasRecorded ? spec.enterDelay : Duration.zero;
    final whole = delay + spec.enter.duration;
    final speed = ChromeMotionScope.of(context).speed;
    if (speed.isInstant || whole <= Duration.zero) {
      _enter.value = 1;
      return;
    }
    _enter.duration = speed.scale(whole);
    _shown = _enter.drive(
      CurveTween(
        curve: Interval(
          delay.inMicroseconds / whole.inMicroseconds,
          1,
          curve: spec.enter.curve,
        ),
      ),
    );
    _enter.forward();
  }

  @override
  void dispose() {
    _enter.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: widget.skin.record,
    builder: (context, _) {
      final skin = widget.skin;
      final take = skin.take;
      final spec = skin.spec.trim;
      if (take == null) return SizedBox(height: spec.buttonSize);
      return ChatRecordPreviewRow(
        spec: spec,
        delete:
            widget.deleteBuilder?.call(context) ??
            ChatRecordPreviewButton.delete(
              context,
              spec: spec,
              onTap: skin.discard,
            ),
        line: FadeTransition(
          opacity: _shown,
          child:
              widget.trimBuilder?.call(context) ??
              ChatRecordTrimStrip(
                take: take,
                rules: skin.trimRules,
                spec: spec,
                onTrim: skin.record.trim,
                frameBuilder: widget.frameBuilder,
              ),
        ),
      );
    },
  );
}
