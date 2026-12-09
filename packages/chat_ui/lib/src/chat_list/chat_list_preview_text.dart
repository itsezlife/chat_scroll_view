import 'dart:ui' show ImageFilter;

import 'package:chat_scroll_view/chat_scroll_view.dart'
    show ChatMarkdownBody, ChatSpoilerDust;
import 'package:chat_ui/src/chat_list/chat_list_preview_line.dart';
import 'package:chat_ui/src/chat_list/chat_list_preview_markdown.dart';
import 'package:chrome_foundation/chrome_foundation.dart';
import 'package:content_assets/content_assets.dart';
import 'package:content_model/content_model.dart' as model;
import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_md/flutter_md.dart';
import 'package:message_media/message_media.dart'
    show MediaSpoilerLook, MediaSpoilerParticles;
import 'package:mpx_core/mpx_core.dart'
    show AssetPreset, PlaybackClock, PlaybackSubscription;

/// A [ChatListPreviewLine] drawn on one line in [style].
///
/// | Part | Drawn |
/// | --- | --- |
/// | prefix | "Draft: " in the draft colour, "Name: " in the sender colour, the colon included |
/// | thumbs | 18 × 18, corners 2, 2 apart, 5 before the words; a hidden one blurred under moving dust (white at 0.325), without the play glyph; a play glyph over what plays |
/// | body | through the markdown engine the message bodies use: inline styles, spoilers under the same moving dust, inline emoji as the same embeds; links, mentions and hashtags as plain words; a media name or a service line in the media colour |
///
/// The line is one line: words that run past the width are cut, with an
/// ellipsis ([ChatListPreviewMarkdown.fit]). Without thumbs the prefix is
/// part of the words and is cut with them; with thumbs it takes at most
/// half the width, then the thumbs, then the words.
///
/// A spoiler is never revealed here: the row's tap opens the chat, so the
/// line takes no pointer.
///
/// ## What moves, and how much it costs
///
/// Every row under one content scope shares one spoiler controller, fed by
/// the scope's clock (`ChatSpoilerDust`): the dust of every hidden spoiler on
/// screen is one tile rendered once a dust frame, which each spoiler only
/// samples, and the clock is asked for frames only while one is mounted.
/// The thumbs' dust follows the same clock through one subscription for all
/// of them. Both stop with the clock's pause layers (the list's fast-scroll
/// pause while it moves) and under reduced motion. A line with something
/// that moves is a repaint boundary, so a dust frame repaints that line, not
/// its row. Without a content scope nothing moves and inline emoji read as
/// their alt text.
class ChatListPreviewText extends StatelessWidget {
  /// [line] in [style] (the row's preview style).
  const ChatListPreviewText({
    required this.line,
    required this.style,
    super.key,
  });

  /// What the line says.
  final ChatListPreviewLine line;

  /// The words' style; a media name or service line takes the media colour
  /// over it.
  final TextStyle style;

  /// The thumbs' side.
  static const double thumbSize = 18;

  /// The thumbs' corner radius.
  static const double thumbRadius = 2;

  /// The gap between two thumbs.
  static const double thumbGap = 2;

  /// The gap after the last thumb.
  static const double thumbEnd = 5;

  /// How a thumb's picture is decoded at [devicePixelRatio]: a media
  /// message's picture ([ContentAssetPresets.messagePicture]) at the thumb's
  /// size. A warm-up of the list's thumbs (`ChatListMediaWarmup`) decodes at
  /// this preset, so the row finds the entry it warmed.
  static AssetPreset thumbPreset(double devicePixelRatio) =>
      ContentAssetPresets.messagePicture(
        size: const Size.square(thumbSize),
        devicePixelRatio: devicePixelRatio,
      );

  /// The cover of a hidden thumb: a strong blur for its size, under fine
  /// white dust at 0.325 of its strength, dense enough to read on 18 points.
  static const MediaSpoilerLook thumbSpoilerLook = MediaSpoilerLook(
    blurSigma: 3,
    areaPerParticle: 4,
    minParticleRadius: 0.6,
    maxParticleRadius: 0.7,
    speed: 7,
    particleColor: Color(0x53FFFFFF),
  );

  @override
  Widget build(BuildContext context) {
    final tokens = ChromeThemeScope.chatListOf(context);
    final host = _PreviewHost.of(context);
    final theme = host.themeOf(
      line.media ? style.copyWith(color: tokens.mediaText) : style,
      direction: Directionality.of(context),
      scaler: MediaQuery.textScalerOf(context),
      prefix: switch (line.prefixKind) {
        ChatListPrefixKind.draft => tokens.draft,
        _ => tokens.senderPrefix,
      },
    );
    if (line.thumbs.isEmpty) {
      return _PreviewParagraph(
        prefix: line.prefix,
        body: line.body,
        theme: theme,
        host: host,
      );
    }
    return LayoutBuilder(
      builder: (context, constraints) => Row(
        children: [
          if (line.prefix case final prefix?)
            ConstrainedBox(
              constraints: BoxConstraints(maxWidth: constraints.maxWidth / 2),
              child: _PreviewParagraph(
                prefix: prefix,
                body: null,
                theme: theme,
                host: host,
              ),
            ),
          for (final (index, thumb) in line.thumbs.indexed)
            Padding(
              padding: EdgeInsetsDirectional.only(
                end: index == line.thumbs.length - 1 ? thumbEnd : thumbGap,
              ),
              child: _Thumb(
                thumb: thumb,
                host: host,
                placeholder: tokens.preview.withAlpha(40),
              ),
            ),
          Expanded(
            child: _PreviewParagraph(
              prefix: null,
              body: line.body,
              theme: theme,
              host: host,
            ),
          ),
        ],
      ),
    );
  }
}

// What every preview under one content scope shares: the spoiler state and
// its dust, the inline embeds' resolver, the thumbs' dust time and the line
// themes. One per scope, kept with it, so a row costs no setup of its own
// and the engine finds the same resolver and theme instance in every row
// (it reuses a laid-out paragraph only for the same instances).
final class _PreviewHost {
  _PreviewHost(ContentAssetScope? assets)
    : _clock = assets?.clock,
      embeds = switch (assets) {
        final assets? => ChatMarkdownBody.adaptedEmbedResolver(
          ContentEmbedResolver(scope: assets),
        ),
        null => null,
      } {
    _dust = switch (_clock) {
      final clock? => ChatSpoilerDust(spoilers: spoilers, clock: clock),
      null => null,
    };
  }

  factory _PreviewHost.of(BuildContext context) =>
      switch (ContentAssetProvider.maybeOf(context)) {
        final assets? => _byScope[assets] ??= _PreviewHost(assets),
        null => _still,
      };

  static final Expando<_PreviewHost> _byScope = Expando('chat list previews');

  // Without a scope: hidden spoilers stand still, emoji read as their alt.
  static final _PreviewHost _still = _PreviewHost(null);

  // The engine moves its dust at this rate; the thumbs' dust follows it.
  static const Duration _dustFrame = Duration(
    microseconds:
        Duration.microsecondsPerSecond ~/
        MarkdownSpoilerController.fillFrameRate,
  );

  final PlaybackClock? _clock;

  // Feeds [spoilers] from the clock while a hidden spoiler is mounted; kept
  // for as long as the scope, as the spoilers are.
  // ignore: unused_field
  late final ChatSpoilerDust? _dust;

  /// The spoilers of every line: never revealed, a tap is the row's.
  final MarkdownSpoilerController spoilers = MarkdownSpoilerController()
    ..tapReveals = false;

  /// The inline embeds' resolver, or null to show their alt text.
  final MarkdownInlineEmbedResolver? embeds;

  /// The time the hidden thumbs' dust has drifted for.
  final ValueNotifier<Duration> thumbTime = ValueNotifier(Duration.zero);

  int _thumbs = 0;
  PlaybackSubscription? _thumbTicks;

  /// A hidden thumb that moves was mounted; pair with [removeThumb].
  void addThumb() {
    if (_thumbs++ > 0) return;
    _thumbTicks = _clock?.follow(
      (now) => thumbTime.value = now,
      frameInterval: _dustFrame,
    );
  }

  /// The counterpart of [addThumb].
  void removeThumb() {
    if (--_thumbs > 0) return;
    _thumbTicks?.cancel();
    _thumbTicks = null;
  }

  final Map<(TextStyle, TextDirection, TextScaler, Color), MarkdownThemeData>
  _themes = {};

  /// The line theme of [style]: the prefix is a mention span, so the
  /// mention colour is [prefix].
  MarkdownThemeData themeOf(
    TextStyle style, {
    required TextDirection direction,
    required TextScaler scaler,
    required Color prefix,
  }) => _themes[(style, direction, scaler, prefix)] ??= MarkdownThemeData(
    textStyle: style,
    textDirection: direction,
    textScaler: scaler,
    mentionColor: prefix,
    emojiRuns: _colourEmojiRuns,
  );

  // The colour emoji set at the font's height, as in the message bodies.
  static Iterable<TextRange> _colourEmojiRuns(String text) => [
    for (final (:start, :end) in model.EmojiRuns.of(text))
      TextRange(start: start, end: end),
  ];
}

// One paragraph of the line: the prefix, the body or both, cut to one line.
class _PreviewParagraph extends StatefulWidget {
  const _PreviewParagraph({
    required this.prefix,
    required this.body,
    required this.theme,
    required this.host,
  });

  final String? prefix;
  final model.RichText? body;
  final MarkdownThemeData theme;
  final _PreviewHost host;

  @override
  State<_PreviewParagraph> createState() => _PreviewParagraphState();
}

class _PreviewParagraphState extends State<_PreviewParagraph> {
  // The spoiler state is keyed by a document; this line's is never
  // revealed, so any key of its own will do.
  final Object _document = Object();

  // A row is rebuilt with every change of the list (a selection, a row
  // sliding); the words rarely change, so the spans, the cut and the
  // document are kept while they stay the same, and the engine keeps its
  // laid-out paragraph for the same document.
  (String?, model.RichText?)? _words;
  List<MD$Span> _spans = const [];
  (List<MD$Span>, MarkdownThemeData, double, bool)? _fitKey;
  ChatListPreviewFit? _fit;
  Markdown _markdown = const Markdown.empty();

  List<MD$Span> _spansOf(String? prefix, model.RichText? body) {
    if (_words != (prefix, body)) {
      _words = (prefix, body);
      _spans = ChatListPreviewMarkdown.spansOf(prefix: prefix, body: body);
    }
    return _spans;
  }

  ChatListPreviewFit _fitOf(double maxWidth) {
    final spans = _spansOf(widget.prefix, widget.body);
    final embeds = widget.host.embeds != null;
    final key = (spans, widget.theme, maxWidth, embeds);
    if ((_fit, _fitKey == key) case (final fit?, true)) return fit;
    _fitKey = key;
    final fit = ChatListPreviewMarkdown.fit(
      spans,
      theme: widget.theme,
      maxWidth: maxWidth,
      embeds: embeds,
    );
    _markdown = ChatListPreviewMarkdown.markdownOf(fit.spans);
    return _fit = fit;
  }

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, constraints) {
      final fit = _fitOf(constraints.maxWidth);
      final moves = fit.spans.any(
        (span) =>
            span.style.contains(MD$Style.spoiler) ||
            span.style.contains(MD$Style.image),
      );
      Widget line = IgnorePointer(
        child: ClipRect(
          child: SizedBox(
            height: fit.height,
            child: MarkdownWidget(
              markdown: _markdown,
              theme: widget.theme,
              documentId: _document,
              spoilerController: widget.host.spoilers,
              embedResolver: widget.host.embeds,
            ),
          ),
        ),
      );
      if (moves) line = RepaintBoundary(child: line);
      return line;
    },
  );
}

// One thumb: the picture, rounded; a hidden one blurred under moving dust;
// a play glyph over what plays and is not hidden.
class _Thumb extends StatefulWidget {
  const _Thumb({
    required this.thumb,
    required this.host,
    required this.placeholder,
  });

  final model.MessagePreviewThumb thumb;
  final _PreviewHost host;
  final Color placeholder;

  @override
  State<_Thumb> createState() => _ThumbState();
}

class _ThumbState extends State<_Thumb> {
  // The host this thumb's dust is counted with, or null while it stands
  // still (not hidden, or reduced motion).
  _PreviewHost? _moving;

  static final ValueListenable<Duration> _still = ValueNotifier(Duration.zero);

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _sync();
  }

  @override
  void didUpdateWidget(_Thumb oldWidget) {
    super.didUpdateWidget(oldWidget);
    _sync();
  }

  void _sync() {
    _know();
    final reduced = MediaQuery.maybeDisableAnimationsOf(context) ?? false;
    final host = widget.thumb.spoiler && !reduced ? widget.host : null;
    if (identical(host, _moving)) return;
    _moving?.removeThumb();
    _moving = host?..addThumb();
  }

  // The descriptor this thumb told its scope last.
  model.ContentDescriptor? _known;

  // Tells the scope what the item is, as the summary describes it, before
  // the picture attaches: without it, content only its chat's messages
  // describe draws nothing, not even its small preview, until that chat is
  // opened.
  void _know() {
    final descriptor = widget.thumb.descriptor;
    if (descriptor == null || descriptor == _known) return;
    if (ContentAssetProvider.maybeOf(context) case final scope?) {
      if (descriptor.mediaDescriptor case final media?) scope.media.know(media);
      _known = descriptor;
    }
  }

  @override
  void dispose() {
    _moving?.removeThumb();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    const side = ChatListPreviewText.thumbSize;
    const look = ChatListPreviewText.thumbSpoilerLook;
    final thumb = widget.thumb;
    final scope = ContentAssetProvider.maybeOf(context);
    var picture = switch (scope) {
      final scope? => ContentAssetView(
        content: thumb.content,
        scope: scope,
        preset: ChatListPreviewText.thumbPreset(
          MediaQuery.devicePixelRatioOf(context),
        ),
      ),
      null => ColoredBox(color: widget.placeholder),
    };
    if (thumb.spoiler) {
      picture = ImageFiltered(
        imageFilter: ImageFilter.blur(
          sigmaX: look.blurSigma,
          sigmaY: look.blurSigma,
          tileMode: TileMode.mirror,
        ),
        child: picture,
      );
    }
    return SizedBox.square(
      dimension: side,
      child: ClipRRect(
        borderRadius: BorderRadius.circular(ChatListPreviewText.thumbRadius),
        child: Stack(
          fit: StackFit.expand,
          children: [
            picture,
            if (thumb.spoiler)
              RepaintBoundary(
                child: MediaSpoilerParticles(
                  look: look,
                  seed: thumb.content.hashCode,
                  elapsed: _moving?.thumbTime ?? _still,
                ),
              )
            else if (thumb.plays)
              const Center(
                child: CustomPaint(size: Size(7, 8), painter: _PlayGlyph()),
              ),
          ],
        ),
      ),
    );
  }
}

class _PlayGlyph extends CustomPainter {
  const _PlayGlyph();

  @override
  void paint(Canvas canvas, Size size) {
    final path = Path()
      ..moveTo(0, 0)
      ..lineTo(size.width, size.height / 2)
      ..lineTo(0, size.height)
      ..close();
    canvas.drawPath(path, Paint()..color = const Color(0xFFFFFFFF));
  }

  @override
  bool shouldRepaint(_PlayGlyph oldDelegate) => false;
}
