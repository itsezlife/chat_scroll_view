import 'package:chat_scroll_view/src/chat_scroll/chat_selection_controller.dart';
import 'package:chat_scroll_view/src/chat_scroll/chat_text_body.dart';
import 'package:chat_scroll_view/src/chat_widgets/chat_markdown_body.dart';
import 'package:chat_scroll_view/src/chat_widgets/chat_text_underlay.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_md/flutter_md.dart';

/// Plain text of a message, laid out by the text engine as it stands: no
/// markup is read, nothing is detected in it.
///
/// With a [controller] and a [messageId] it registers itself as [body] of
/// the message while it is mounted ([ChatSelectionController.putBody]), so a
/// range of it can be selected; without, it is only drawn. A transcript is
/// drawn with it.
class ChatPlainTextBody extends StatefulWidget {
  /// Draws [text] in [style].
  const ChatPlainTextBody({
    required this.text,
    required this.style,
    this.scaler = TextScaler.noScaling,
    this.controller,
    this.messageId,
    this.body = ChatTextBody.message,
    this.underlay,
    super.key,
  }) : assert(
         controller == null || messageId != null,
         'A body that can be selected names its message.',
       );

  /// The text.
  final String text;

  /// How it is drawn.
  final TextStyle style;

  /// The text scaler.
  final TextScaler scaler;

  /// The selection facade it registers with; null for text that cannot be
  /// selected where it stands.
  final ChatSelectionController? controller;

  /// The message.
  final int? messageId;

  /// Which text of the message it is.
  final ChatTextBody body;

  /// What is drawn under the text.
  final ChatTextUnderlay? underlay;

  @override
  State<ChatPlainTextBody> createState() => _ChatPlainTextBodyState();
}

class _ChatPlainTextBodyState extends State<ChatPlainTextBody> {
  // One instance of each while nothing in it changes: the engine keeps what
  // it laid out by them.
  late Markdown _model = _modelOf(widget.text);
  MarkdownThemeData? _theme;
  Object? _token;

  static Markdown _modelOf(String text) => Markdown(
    markdown: text,
    blocks: [
      if (text.isNotEmpty)
        MD$Paragraph(
          text: text,
          spans: [MD$Span(start: 0, end: text.length, text: text)],
        ),
    ],
  );

  MarkdownThemeData _themeOf(TextDirection direction) {
    if (_theme case final theme?
        when theme.textStyle == widget.style &&
            theme.textScaler == widget.scaler &&
            theme.textDirection == direction) {
      return theme;
    }
    return _theme = MarkdownThemeData(
      textStyle: widget.style,
      textScaler: widget.scaler,
      textDirection: direction,
    );
  }

  @override
  void initState() {
    super.initState();
    _register();
  }

  @override
  void didUpdateWidget(ChatPlainTextBody oldWidget) {
    super.didUpdateWidget(oldWidget);
    final moved =
        !identical(oldWidget.controller, widget.controller) ||
        oldWidget.messageId != widget.messageId ||
        oldWidget.body != widget.body;
    if (moved) _unregister(oldWidget);
    final changed = oldWidget.text != widget.text;
    if (changed) _model = _modelOf(widget.text);
    if (moved || changed) _register();
  }

  @override
  void dispose() {
    _unregister(widget);
    super.dispose();
  }

  void _register() {
    if ((widget.controller, widget.messageId) case (
      final controller?,
      final id?,
    )) {
      _token = controller.putBody(id, _model, token: _token, body: widget.body);
    }
  }

  void _unregister(ChatPlainTextBody from) {
    if ((from.controller, from.messageId) case (final controller?, final id?)) {
      controller.removeBody(id, token: _token, body: from.body);
    }
    _token = null;
  }

  @override
  Widget build(BuildContext context) {
    final theme = _themeOf(Directionality.of(context));
    return switch ((widget.controller, widget.messageId)) {
      (final controller?, final id?) => ChatMarkdownBody(
        controller: controller,
        messageId: id,
        body: widget.body,
        markdown: _model,
        theme: theme,
        underlay: widget.underlay,
      ),
      _ => ChatUnderlaidMarkdown(
        underlay: widget.underlay,
        builder: (key) =>
            MarkdownWidget(key: key, markdown: _model, theme: theme),
      ),
    };
  }
}
