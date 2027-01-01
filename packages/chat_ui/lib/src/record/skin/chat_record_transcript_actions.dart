import 'package:chat_ui/src/record/record_speech_words.dart';
import 'package:chat_ui/src/record/skin/chat_record_skin.dart';
import 'package:chat_ui/src/record/skin/record_field_motion.dart';
import 'package:chat_ui/src/record/skin/record_transcript.dart';
import 'package:chat_ui/src/record/skin/record_transcript_style.dart';
import 'package:chrome_foundation/chrome_foundation.dart';
import 'package:flutter/widgets.dart';

/// Draws one action over the field of a recording's words; [onTap] does it.
/// Null for the stock one.
typedef ChatRecordTranscriptActionBuilder =
    Widget? Function(
      BuildContext context,
      ChatRecordSkin skin,
      RecordTranscriptAction action,
      VoidCallback onTap,
    );

/// The actions over the field of a recording's words, each on an island of its
/// own: the settings, the language, what fetches its model, what sends the
/// words at once, and what ends the wait for the last of them.
///
/// `ChatRecordTranscript` puts it over its field and moves it.
class ChatRecordTranscriptActions extends StatelessWidget {
  /// The actions of [transcript] as far in as [motion] has them.
  const ChatRecordTranscriptActions({
    required this.skin,
    required this.motion,
    required this.transcript,
    required this.onLanguages,
    this.builder,
    super.key,
  });

  /// Whose actions they are.
  final ChatRecordSkin skin;

  /// How they come and go.
  final RecordFieldMotion motion;

  /// What they belong to.
  final RecordTranscript transcript;

  /// Opens the languages over the chip at the given place.
  final ValueChanged<Rect> onLanguages;

  /// Draws an action in the host's own way.
  final ChatRecordTranscriptActionBuilder? builder;

  /// The key of [action].
  static ValueKey<String> keyOf(RecordTranscriptAction action) =>
      ValueKey<String>('record-words-${action.name}');

  @override
  Widget build(BuildContext context) {
    final spec = motion.spec;
    return MediaQuery.withClampedTextScaling(
      // The islands keep their height.
      maxScaleFactor: spec.action.textScaleMost,
      child: Padding(
        padding: EdgeInsetsDirectional.only(start: spec.actionInset),
        child: Wrap(
          runSpacing: spec.actionGap,
          // What does not fit beside the others goes over them.
          verticalDirection: VerticalDirection.up,
          children: [
            for (final action in motion.actions)
              // One that goes gives its room up as it does: those after it
              // move up with it, not once it is gone.
              Align(
                alignment: AlignmentDirectional.centerStart,
                widthFactor: transcript.actions.contains(action)
                    ? 1
                    : motion.shareOf(action),
                heightFactor: 1,
                child: Padding(
                  padding: EdgeInsetsDirectional.only(end: spec.actionGap),
                  child: SizedBox(
                    key: keyOf(action),
                    height: spec.actionHeight,
                    child: _action(context, action),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }

  Widget _action(BuildContext context, RecordTranscriptAction action) {
    final look = motion.actionLook(action);
    final isThere =
        transcript.actions.contains(action) &&
        motion.shareOf(action) > 0.7 &&
        motion.shown >= 0.6;
    void onTap() => _do(context, action);
    final isSend = action == RecordTranscriptAction.sendText;
    return IgnorePointer(
      ignoring: !isThere,
      child: ExcludeSemantics(
        excluding: !isThere,
        child: Transform.translate(
          offset: Offset(0, look.drop),
          child: Transform.scale(
            scale: look.scale,
            alignment: isSend
                ? AlignmentDirectional.centerStart
                : AlignmentDirectional.center,
            child:
                builder?.call(context, skin, action, onTap) ??
                _Island(
                  skin: skin,
                  motion: motion,
                  transcript: transcript,
                  action: action,
                  alpha: look.alpha,
                  onTap: switch (action) {
                    // The only language there is opens nothing.
                    RecordTranscriptAction.language
                        when transcript.languages.isEmpty =>
                      null,
                    _ => onTap,
                  },
                ),
          ),
        ),
      ),
    );
  }

  void _do(BuildContext context, RecordTranscriptAction action) {
    final record = skin.record;
    switch (action) {
      case RecordTranscriptAction.settings:
        record.openSpeechSettings();
      case RecordTranscriptAction.language:
        final box = _boxOf(context, keyOf(action));
        if (box != null) onLanguages(box);
      case RecordTranscriptAction.fetchModel:
        if (transcript.missingModel case final language?) {
          record.pickLanguage(language);
        }
      case RecordTranscriptAction.sendText:
        record.sendText();
      case RecordTranscriptAction.takeBack:
        record.takeTextBack();
      case RecordTranscriptAction.skip:
        record.skipLastWords();
    }
  }

  static Rect? _boxOf(BuildContext context, Key key) {
    Rect? found;
    void visit(Element element) {
      if (found != null) return;
      if (element.widget.key == key) {
        if (element.renderObject case final RenderBox box when box.hasSize) {
          found = box.localToGlobal(Offset.zero) & box.size;
        }
        return;
      }
      element.visitChildren(visit);
    }

    context.visitChildElements(visit);
    return found;
  }
}

/// One action on glass.
class _Island extends StatelessWidget {
  const _Island({
    required this.skin,
    required this.motion,
    required this.transcript,
    required this.action,
    required this.alpha,
    required this.onTap,
  });

  final ChatRecordSkin skin;
  final RecordFieldMotion motion;
  final RecordTranscript transcript;
  final RecordTranscriptAction action;
  final double alpha;
  final VoidCallback? onTap;

  RecordTranscriptActionLook get _look => motion.spec.action;

  @override
  Widget build(BuildContext context) {
    final words = RecordSpeechWords.of(context);
    final speech = words.record.speech;
    final tokens = ChromeThemeScope.recordOf(context);
    final height = motion.spec.actionHeight;
    final download = speech?.downloadModel(
      words.nameOrNull(transcript.missingModel),
    );
    final (label, child) = switch (action) {
      RecordTranscriptAction.settings => (
        speech?.settings,
        _glyph(ChromeIconId.settings, _look.settingsIconSize, tokens.time),
      ),
      RecordTranscriptAction.takeBack => (
        words.record.cancel,
        _glyph(ChromeIconId.close, _look.takeBackIconSize, tokens.time),
      ),
      RecordTranscriptAction.language => (
        speech?.language(words.nameOrNull(transcript.language)),
        _language(context, words, tokens),
      ),
      RecordTranscriptAction.fetchModel => (
        download,
        _named(context, tokens, ChromeIconId.save, download ?? ''),
      ),
      RecordTranscriptAction.sendText => (
        words.record.sendAsText,
        _named(context, tokens, motion.spec.sendTextIcon, speech?.send ?? ''),
      ),
      RecordTranscriptAction.skip => (
        speech?.skip,
        _named(context, tokens, null, speech?.skip ?? ''),
      ),
    };
    return Semantics(
      container: true,
      button: onTap != null,
      label: label,
      child: GlassSurface(
        material: GlassMaterial.island,
        cornerRadius: height / 2,
        opacity: alpha.clamp(0.0, 1.0),
        child: ChromeInk(
          color: tokens.time.withValues(alpha: _look.pressAlpha),
          borderRadius: BorderRadius.circular(height / 2),
          onTap: onTap,
          child: Opacity(
            opacity: alpha.clamp(0.0, 1.0),
            child: ExcludeSemantics(
              // The glass gives its child no height of its own.
              child: ConstrainedBox(
                constraints: BoxConstraints(
                  minWidth: height,
                  minHeight: height,
                  maxHeight: height,
                ),
                child: child,
              ),
            ),
          ),
        ),
      ),
    );
  }

  TextStyle _style(BuildContext context, RecordTokens tokens) =>
      ChromeTypography.of(context).copyWith(
        fontSize: motion.spec.actionTextSize,
        fontWeight: _look.textWeight,
        color: tokens.time,
      );

  static Widget _glyph(ChromeIconId id, double size, Color color) => Center(
    widthFactor: 1,
    child: ChromeIcon(id, size: size, color: color),
  );

  Widget _named(
    BuildContext context,
    RecordTokens tokens,
    ChromeIconId? icon,
    String name,
  ) => Padding(
    padding: EdgeInsetsDirectional.only(start: _look.inset, end: _look.nameEnd),
    child: Row(
      mainAxisSize: MainAxisSize.min,
      spacing: _look.nameGap,
      children: [
        if (icon case final icon?)
          ChromeIcon(icon, size: _look.nameIconSize, color: tokens.time),
        Flexible(
          child: Text(
            name,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: _style(context, tokens),
          ),
        ),
      ],
    ),
  );

  Widget _language(
    BuildContext context,
    RecordSpeechWords words,
    RecordTokens tokens,
  ) {
    final style = _style(context, tokens);
    final language = transcript.language;
    final name = switch (language) {
      final language? => words.titleOf(language),
      null => words.record.speech?.detecting ?? '',
    };
    final measure = TextPainter(
      text: TextSpan(text: name, style: style),
      textDirection: Directionality.of(context),
      textScaler: MediaQuery.textScalerOf(context),
      maxLines: 1,
    )..layout();
    motion.measureLabel(measure.width.ceilToDouble());
    measure.dispose();
    Widget label = Text(
      name,
      maxLines: 1,
      softWrap: false,
      overflow: TextOverflow.fade,
      style: style,
    );
    final spec = motion.spec;
    final known = motion.known;
    if (language == null && known < 1) {
      label = ShaderMask(
        blendMode: BlendMode.srcIn,
        shaderCallback: (bounds) => _glint(bounds, tokens.time),
        child: label,
      );
    } else if (known < 1) {
      label = Opacity(
        opacity: spec.detectingAlpha + (1 - spec.detectingAlpha) * known,
        child: label,
      );
    }
    return Padding(
      padding: EdgeInsetsDirectional.only(
        start: _look.inset,
        end: _look.languageEnd,
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          ChromeIcon(
            ChromeIconId.language,
            size: _look.languageIconSize,
            color: tokens.time,
          ),
          SizedBox(width: _look.languageGap),
          Flexible(
            child: SizedBox(width: motion.labelWidth, child: label),
          ),
          SizedBox(width: _look.languageGap),
          if (transcript.languages.isNotEmpty)
            RotatedBox(
              // The menu opens upwards.
              quarterTurns: 2,
              child: ChromeIcon(
                ChromeIconId.expand,
                size: _look.expandIconSize,
                color: tokens.time,
              ),
            ),
        ],
      ),
    );
  }

  /// The colour of the words that stand for a language not heard yet: pale,
  /// with a band of light that runs through and then rests.
  Shader _glint(Rect bounds, Color color) {
    final spec = motion.spec;
    final pass = spec.glint.inMicroseconds / 1e6;
    final turn = (motion.now % (pass * 2)) / pass;
    final band = spec.glintWidth;
    final pale = color.withValues(alpha: color.a * spec.detectingAlpha);
    final lit = color.withValues(
      alpha:
          color.a *
          (spec.detectingAlpha + (1 - spec.detectingAlpha) * spec.glintAlpha),
    );
    final middle =
        bounds.left - band + (bounds.width + band * 2) * turn.clamp(0.0, 1.0);
    return LinearGradient(colors: [pale, lit, pale]).createShader(
      Rect.fromLTWH(middle - band / 2, bounds.top, band, bounds.height),
    );
  }
}
