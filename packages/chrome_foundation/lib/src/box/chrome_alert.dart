import 'dart:math' as math;

import 'package:chrome_foundation/src/box/chrome_box.dart';
import 'package:chrome_foundation/src/box/chrome_box_layer.dart';
import 'package:chrome_foundation/src/motion/chrome_ink.dart';
import 'package:chrome_foundation/src/motion/chrome_motion.dart';
import 'package:chrome_foundation/src/motion/chrome_motion_scope.dart';
import 'package:chrome_foundation/src/sheet/chrome_sheet_route.dart';
import 'package:chrome_foundation/src/theme/chrome_theme_scope.dart';
import 'package:chrome_foundation/src/theme/chrome_typography.dart';
import 'package:flutter/widgets.dart';

/// How a [ChromeAlert] with a check row was answered
/// ([ChromeAlert.showChecked]).
typedef ChromeAlertAnswer = ({bool confirmed, bool checked});

/// The chrome's **alert**: a bold [title], an optional [message] and two
/// text actions at the end, the confirming one in the palette's
/// destructive colour when [destructive], on the palette's surface.
///
/// Laid out as a messenger's alert: 24 from the sides, the title (20 bold)
/// 19 from the top, the message (16) 20 above the actions, the actions
/// (16 bold, 40 tall, 12 inside, 8 apart) in a row at the end, 8 from the
/// edges; as wide as the screen less 48, at most [maxWidth].
///
/// The actions stack only when their words do not fit the row
/// ([stacksActions]): then each takes the alert's width, its words centred,
/// the confirming one on top, 6 apart.
///
/// Optional slots, for an alert about one thing (a chat, a user):
///
/// | Slot | Where |
/// | --- | --- |
/// | [leading] | a [leadingSize] square 22 from the start, the title then 13 after it |
/// | [messageSpan] | the message as rich text (a name bold), in place of [message] |
/// | [content] | any widget under the message, 24 from the sides, 20 above the actions; taller than the room left, it scrolls between the title and the actions |
/// | [check] | a check row under the message, 48 tall: an 18 square 25 from the start, its label (16) after it; a tap anywhere on the row toggles it |
///
/// Without a [confirm] the alert has the one action, [cancel]: a progress
/// that can be stopped, a notice.
class ChromeAlert extends StatelessWidget {
  /// An alert asking [title].
  const ChromeAlert({
    required this.title,
    required this.cancel,
    required this.onAnswer,
    this.confirm,
    this.message,
    this.messageSpan,
    this.leading,
    this.content,
    this.check,
    this.destructive = true,
    super.key,
  });

  /// The widest an alert grows.
  static const double maxWidth = 356;

  /// The dim behind it.
  static const Color barrier = Color(0x66000000);

  /// The side of [leading]'s square.
  static const double leadingSize = 30;

  /// An action's height.
  static const double actionHeight = 40;

  /// The least an action is wide.
  static const double actionMinWidth = 64;

  /// Inside an action, either side of its words.
  static const double actionPadding = 12;

  /// Between two actions in a row.
  static const double actionGap = 8;

  /// Between two stacked actions.
  static const double stackedGap = 6;

  /// Whether actions with [labels] in [style] stack, one under the other,
  /// in a row [available] wide: when their words, [actionPadding] either
  /// side of each and [actionGap] between them are wider than the row.
  /// The words are measured as drawn ([textScaler]); the minimum width
  /// does not count.
  ///
  /// Only the words decide: two short actions keep one row at any width a
  /// phone has. Letting each action's box decide (an overflow bar) stacked
  /// them whenever a box grew to the row's width, which a box that centres
  /// its words does under loose constraints.
  static bool stacksActions(
    List<String> labels, {
    required TextStyle style,
    required double available,
    TextScaler textScaler = TextScaler.noScaling,
  }) {
    var width = 0.0;
    for (final label in labels) {
      if (width > 0) width += actionGap;
      final painter = TextPainter(
        text: TextSpan(text: label, style: style),
        textDirection: TextDirection.ltr,
        textScaler: textScaler,
        maxLines: 1,
      )..layout();
      width += painter.width + actionPadding * 2;
      painter.dispose();
    }
    return width > available;
  }

  /// Key of the check row.
  static const ValueKey<String> checkKey = ValueKey('chrome-alert-check');

  /// Pushes a box layer over [context]'s navigator whose box is the alert
  /// [builder] builds, on the alert's barrier and fade, under a chrome text
  /// root; completes with what the box is popped with, once it has gone.
  ///
  /// For an alert whose answer is more than yes or no (a field's text), or
  /// that is not dismissed by a tap outside ([barrierDismissible]).
  static Future<T?> open<T>(
    BuildContext context, {
    required WidgetBuilder builder,
    String? barrierLabel,
    bool barrierDismissible = true,
  }) => ChromeBoxLayer.open<T>(
    context,
    barrierColor: barrier,
    barrierLabel: barrierLabel,
    barrierDismissible: barrierDismissible,
    transitionDuration: ChromeMotionScope.of(
      context,
    ).specOf(MotionRole.popupShow).duration,
    builder: (context) => ChromeTextRoot(child: Builder(builder: builder)),
  );

  /// Shows an alert over [context]'s navigator and completes with the
  /// answer: true when confirmed, false when cancelled, null when dismissed
  /// (a tap outside, back).
  static Future<bool?> show(
    BuildContext context, {
    required String title,
    required String confirm,
    required String cancel,
    String? message,
    InlineSpan? messageSpan,
    Widget? leading,
    bool destructive = true,
  }) => open<bool>(
    context,
    barrierLabel: cancel,
    builder: (context) => ChromeAlert(
      title: title,
      message: message,
      messageSpan: messageSpan,
      leading: leading,
      confirm: confirm,
      cancel: cancel,
      destructive: destructive,
      onAnswer: (answer) => Navigator.of(context).pop(answer),
    ),
  );

  /// [show] with a check row labelled [checkLabel], ticked at first when
  /// [checked]; completes with the answer and the row's state, or null
  /// when dismissed. A burst of taps on an action answers once.
  static Future<ChromeAlertAnswer?> showChecked(
    BuildContext context, {
    required String title,
    required String confirm,
    required String cancel,
    required String checkLabel,
    bool checked = false,
    String? message,
    InlineSpan? messageSpan,
    Widget? leading,
    bool destructive = true,
  }) {
    var ticked = checked;
    var answered = false;
    return ChromeBoxLayer.open<ChromeAlertAnswer>(
      context,
      barrierColor: barrier,
      barrierLabel: cancel,
      transitionDuration: ChromeMotionScope.of(
        context,
      ).specOf(MotionRole.popupShow).duration,
      builder: (context) => ChromeTextRoot(
        child: StatefulBuilder(
          builder: (context, setState) => ChromeAlert(
            title: title,
            message: message,
            messageSpan: messageSpan,
            leading: leading,
            confirm: confirm,
            cancel: cancel,
            destructive: destructive,
            check: ChromeAlertCheck(
              label: checkLabel,
              value: ticked,
              onChanged: (value) => setState(() => ticked = value),
            ),
            onAnswer: (answer) {
              if (answered) return;
              answered = true;
              Navigator.of(
                context,
              ).pop<ChromeAlertAnswer>((confirmed: answer, checked: ticked));
            },
          ),
        ),
      ),
    );
  }

  /// The question.
  final String title;

  /// The line under it; null for none.
  final String? message;

  /// The line under it as rich text, in place of [message]; its spans
  /// start from the message's style.
  final InlineSpan? messageSpan;

  /// What the alert is about (an avatar), before the title; null for
  /// none.
  final Widget? leading;

  /// A check row under the message; null for none.
  final ChromeAlertCheck? check;

  /// Any widget under the message; null for none. It scrolls when the
  /// room is short.
  final Widget? content;

  /// The confirming action's words; null for an alert with [cancel] alone.
  final String? confirm;

  /// The dismissing action's words.
  final String cancel;

  /// Whether confirming destroys something (its words in the destructive
  /// colour).
  final bool destructive;

  /// Called with the answer: true to confirm.
  final ValueChanged<bool> onAnswer;

  @override
  Widget build(BuildContext context) {
    final palette = ChromeThemeScope.paletteOf(context);
    final face = ChromeTypography.of(context);
    final width = math.min(maxWidth, MediaQuery.sizeOf(context).width - 48);
    final hasMessage =
        message != null || messageSpan != null || content != null;
    final messageStyle = face.copyWith(color: palette.onSurface, fontSize: 16);
    final labelStyle = face.copyWith(fontSize: 16, fontWeight: FontWeight.w700);
    Widget action(String label, Color color, {required bool answer}) =>
        Semantics(
          button: true,
          child: ChromeInk(
            key: ValueKey('chrome-alert-${answer ? 'confirm' : 'cancel'}'),
            color: color.withAlpha(0x24),
            borderRadius: BorderRadius.circular(6),
            onTap: () => onAnswer(answer),
            child: ConstrainedBox(
              constraints: const BoxConstraints(
                minWidth: actionMinWidth,
                minHeight: actionHeight,
                maxHeight: actionHeight,
              ),
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: actionPadding),
                child: Center(
                  widthFactor: 1,
                  child: Text(
                    label,
                    maxLines: 1,
                    style: labelStyle.copyWith(color: color),
                  ),
                ),
              ),
            ),
          ),
        );
    final titleText = Semantics(
      header: true,
      child: Text(
        title,
        style: face.copyWith(
          color: palette.onSurface,
          fontSize: 20,
          fontWeight: FontWeight.w700,
        ),
      ),
    );
    return ChromeBox(
      key: const ValueKey('chrome-alert'),
      width: width,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: EdgeInsetsDirectional.fromSTEB(
              leading == null ? 24 : 22,
              19,
              24,
              hasMessage ? 10 : 20,
            ),
            child: switch (leading) {
              final leading? => Row(
                children: [
                  SizedBox.square(dimension: leadingSize, child: leading),
                  const SizedBox(width: 13),
                  Expanded(child: titleText),
                ],
              ),
              null => titleText,
            },
          ),
          if (messageSpan case final span?)
            Padding(
              padding: const EdgeInsets.fromLTRB(24, 0, 24, 20),
              child: Text.rich(span, style: messageStyle),
            )
          else if (message case final message?)
            Padding(
              padding: const EdgeInsets.fromLTRB(24, 0, 24, 20),
              child: Text(message, style: messageStyle),
            ),
          if (content case final content?)
            Flexible(
              child: SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(24, 0, 24, 20),
                child: content,
              ),
            ),
          if (check case final check?)
            _CheckRow(check: check, style: messageStyle),
          Padding(
            padding: const EdgeInsets.all(8),
            child: LayoutBuilder(
              builder: (context, constraints) {
                final cancelAction = action(
                  cancel,
                  palette.accent,
                  answer: false,
                );
                final confirmAction = switch (confirm) {
                  final confirm? => action(
                    confirm,
                    destructive ? palette.destructive : palette.accent,
                    answer: true,
                  ),
                  null => null,
                };
                final stacked = stacksActions(
                  [?confirm, cancel],
                  style: labelStyle,
                  textScaler: MediaQuery.textScalerOf(context),
                  available: constraints.maxWidth,
                );
                if (stacked) {
                  return Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      if (confirmAction != null) ...[
                        confirmAction,
                        const SizedBox(height: stackedGap),
                      ],
                      cancelAction,
                    ],
                  );
                }
                return Row(
                  mainAxisAlignment: MainAxisAlignment.end,
                  children: [
                    cancelAction,
                    if (confirmAction != null) ...[
                      const SizedBox(width: actionGap),
                      confirmAction,
                    ],
                  ],
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}

/// A [ChromeAlert]'s check row: its [label], whether it is ticked
/// ([value]) and what a tap does ([onChanged], with the new state).
@immutable
final class ChromeAlertCheck {
  /// A check row.
  const ChromeAlertCheck({
    required this.label,
    required this.value,
    required this.onChanged,
  });

  /// The row's words.
  final String label;

  /// Whether it is ticked.
  final bool value;

  /// Called with the state a tap asks for.
  final ValueChanged<bool> onChanged;
}

class _CheckRow extends StatelessWidget {
  const _CheckRow({required this.check, required this.style});

  /// The square's side.
  static const double square = 18;

  final ChromeAlertCheck check;
  final TextStyle style;

  @override
  Widget build(BuildContext context) {
    final palette = ChromeThemeScope.paletteOf(context);
    final ticked = check.value;
    return Semantics(
      checked: ticked,
      label: check.label,
      excludeSemantics: true,
      child: ChromeInk(
        key: ChromeAlert.checkKey,
        color: palette.onSurface.withAlpha(0x14),
        onTap: () => check.onChanged(!ticked),
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 48),
          child: Padding(
            padding: const EdgeInsetsDirectional.fromSTEB(25, 10, 24, 10),
            child: Row(
              children: [
                AnimatedContainer(
                  duration: ChromeMotionScope.of(
                    context,
                  ).specOf(MotionRole.popupShow).duration,
                  width: square,
                  height: square,
                  decoration: BoxDecoration(
                    color: ticked ? palette.accent : null,
                    borderRadius: BorderRadius.circular(4),
                    border: Border.all(
                      color: ticked ? palette.accent : palette.onSurfaceMuted,
                      width: 2,
                    ),
                  ),
                  child: ticked
                      ? CustomPaint(painter: _Tick(palette.onAccent))
                      : null,
                ),
                const SizedBox(width: 16),
                Expanded(child: Text(check.label, style: style)),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// The tick inside the square: a short stroke down to (5, 11), a long one
/// up to (12, 4), in the square's 18 box less its border.
class _Tick extends CustomPainter {
  _Tick(this.color);

  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = color
      ..strokeWidth = 2
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round;
    canvas.drawPath(
      Path()
        ..moveTo(size.width * 0.18, size.height * 0.5)
        ..lineTo(size.width * 0.42, size.height * 0.74)
        ..lineTo(size.width * 0.84, size.height * 0.26),
      paint,
    );
  }

  @override
  bool shouldRepaint(_Tick oldDelegate) => oldDelegate.color != color;
}
