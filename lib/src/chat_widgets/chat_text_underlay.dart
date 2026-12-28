import 'package:flutter/widgets.dart';
import 'package:flutter_md/flutter_md.dart';
import 'package:meta/meta.dart';

/// The boxes of the rendered text of a body from [start] to [end] in its
/// block [block], one for each line, in the body's coordinates; empty where
/// there is no such text.
typedef ChatTextBoxesOf = List<Rect> Function(int block, int start, int end);

/// Something drawn under the text of a body: a tint over a range of it (the
/// word being said), which is no selection and takes no gesture.
///
/// It repaints alone as it notifies; the text does not.
abstract class ChatTextUnderlay extends ChangeNotifier {
  /// Draws under the text, which is where [boxesOf] says.
  void paint(Canvas canvas, Size size, ChatTextBoxesOf boxesOf);
}

/// Draws [underlay] under the markdown text [builder] builds, which it gives
/// the key it finds the text by.
@internal
class ChatUnderlaidMarkdown extends StatefulWidget {
  /// The text of [builder] over [underlay], or alone without one.
  const ChatUnderlaidMarkdown({
    required this.builder,
    this.underlay,
    super.key,
  });

  /// What is drawn under the text.
  final ChatTextUnderlay? underlay;

  /// Builds the engine's widget with the key, or with none where nothing
  /// is drawn under it.
  final Widget Function(Key? key) builder;

  @override
  State<ChatUnderlaidMarkdown> createState() => _ChatUnderlaidMarkdownState();
}

class _ChatUnderlaidMarkdownState extends State<ChatUnderlaidMarkdown> {
  late final GlobalKey _text = GlobalKey(debugLabel: 'ChatUnderlaidMarkdown');

  @override
  Widget build(BuildContext context) => switch (widget.underlay) {
    final underlay? => CustomPaint(
      painter: _UnderlayPainter(underlay, _text),
      child: widget.builder(_text),
    ),
    null => widget.builder(null),
  };
}

class _UnderlayPainter extends CustomPainter {
  _UnderlayPainter(this.underlay, this.textKey) : super(repaint: underlay);

  final ChatTextUnderlay underlay;
  final GlobalKey textKey;

  @override
  void paint(Canvas canvas, Size size) {
    if (textKey.currentContext?.findRenderObject()
        case final MarkdownSelectionSurface text) {
      underlay.paint(canvas, size, text.localBoxesForRange);
    }
  }

  @override
  bool shouldRepaint(_UnderlayPainter oldDelegate) =>
      !identical(oldDelegate.underlay, underlay);
}
