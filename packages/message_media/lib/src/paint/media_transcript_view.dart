import 'package:chat_scroll_view/chat_scroll_view.dart'
    show ChatPlainTextBody, ChatSelectionController, ChatTextBody;
import 'package:content_model/content_model.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:message_media/src/layout/media_layout_text.dart';
import 'package:message_media/src/layout/media_transcript.dart';
import 'package:message_media/src/paint/media_word_tint.dart';
import 'package:message_media/src/playback/media_playback_state.dart';
import 'package:message_media/src/policy/row/media_transcript_look.dart';

/// An open transcript: a second text body of its message, with the tint that
/// follows the word being said.
@internal
class MediaTranscriptView extends StatefulWidget {
  /// Draws [text].
  const MediaTranscriptView({
    required this.text,
    required this.look,
    required this.type,
    required this.state,
    required this.held,
    required this.tint,
    this.selection,
    this.messageId,
    this.comesIn = false,
    super.key,
  });

  /// What is open.
  final MediaTranscriptText text;

  /// Its look.
  final MediaTranscriptLook look;

  /// The type the layout measured it in.
  final MediaLayoutText type;

  /// The item's playback.
  final ValueListenable<MediaPlaybackState> state;

  /// Whether the user holds the item's position.
  final ValueListenable<bool> held;

  /// The colour of the word's tint, before its opacity.
  final Color tint;

  /// The facade it can be selected through; null for text that cannot be
  /// selected here.
  final ChatSelectionController? selection;

  /// The message.
  final int? messageId;

  /// Whether it opened just now, and comes in.
  final bool comesIn;

  @override
  State<MediaTranscriptView> createState() => _MediaTranscriptViewState();
}

class _MediaTranscriptViewState extends State<MediaTranscriptView>
    with TickerProviderStateMixin {
  MediaWordTint? _word;

  List<TranscribedWord> get _words => switch (widget.text) {
    MediaTranscriptText$Heard(:final words) => words,
    _ => const [],
  };

  @override
  void initState() {
    super.initState();
    widget.state.addListener(_follow);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _sync();
  }

  @override
  void didUpdateWidget(MediaTranscriptView oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!identical(oldWidget.state, widget.state)) {
      oldWidget.state.removeListener(_follow);
      widget.state.addListener(_follow);
    }
    _sync();
  }

  @override
  void dispose() {
    widget.state.removeListener(_follow);
    _word?.dispose();
    super.dispose();
  }

  void _sync() {
    final look = widget.look.highlight;
    if (look == null || _words.isEmpty) {
      final word = _word;
      _word = null;
      // The text still paints with it until this build is over.
      if (word != null) {
        WidgetsBinding.instance.addPostFrameCallback((_) => word.dispose());
      }
      return;
    }
    _word ??= MediaWordTint(vsync: this, look: look, color: widget.tint);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      _word?.restyle(look, widget.tint);
      _follow();
    });
  }

  void _follow() {
    final word = _word;
    if (word == null) return;
    final position = switch (widget.state.value) {
      MediaPlaybackState$Active(:final position) => position,
      _ => null,
    };
    final index = position == null
        ? null
        : TranscribedWord.indexAt(_words, position);
    word.show(
      index == null ? null : _words[index],
      held: widget.held.value,
      still: MediaQuery.maybeDisableAnimationsOf(context) ?? false,
    );
  }

  @override
  Widget build(BuildContext context) {
    final look = widget.look;
    final notice = widget.text.isNotice;
    final ambient =
        DefaultTextStyle.of(context).style.color ?? const Color(0xFF000000);
    final color = notice
        ? ambient.withValues(alpha: ambient.a * look.type.noticeTint)
        : ambient;
    final text = ChatPlainTextBody(
      text: widget.text.shownIn(widget.type.strings) ?? '',
      style: look.type
          .over(widget.type.style, notice: notice)
          .copyWith(color: color),
      scaler: widget.type.scaler,
      controller: notice ? null : widget.selection,
      messageId: widget.messageId,
      body: ChatTextBody.transcript,
      underlay: _word,
    );
    final still = MediaQuery.maybeDisableAnimationsOf(context) ?? false;
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: widget.comesIn && !still ? 0 : 1, end: 1),
      duration: look.motion.text,
      builder: (context, shown, child) => Opacity(opacity: shown, child: child),
      child: text,
    );
  }
}

/// An open transcript, of which the bubble around it has room for [shown] as
/// it grows or closes; all of it when null.
@internal
class MediaTranscriptClip extends StatelessWidget {
  /// Clips [child] to [shown].
  const MediaTranscriptClip({
    required this.shown,
    required this.child,
    super.key,
  });

  /// What is seen, in the text's own box; null for all.
  final Path? shown;

  /// The text.
  final Widget child;

  @override
  Widget build(BuildContext context) => ClipPath(
    clipper: switch (shown) {
      final shown? => _ShownClipper(shown),
      null => null,
    },
    // The same tree at rest: what is selected in the text stays.
    clipBehavior: shown == null ? Clip.none : Clip.hardEdge,
    child: child,
  );
}

class _ShownClipper extends CustomClipper<Path> {
  const _ShownClipper(this.shown);

  final Path shown;

  @override
  Path getClip(Size size) => shown;

  @override
  bool shouldReclip(_ShownClipper oldClipper) =>
      !identical(oldClipper.shown, shown);
}
