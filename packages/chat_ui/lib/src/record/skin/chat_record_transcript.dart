import 'dart:async';
import 'dart:math' as math;

import 'package:chat_ui/src/record/chat_record_outside.dart';
import 'package:chat_ui/src/record/record_speech_words.dart';
import 'package:chat_ui/src/record/skin/chat_record_language_menu.dart';
import 'package:chat_ui/src/record/skin/chat_record_skin.dart';
import 'package:chat_ui/src/record/skin/chat_record_transcript_actions.dart';
import 'package:chat_ui/src/record/skin/record_field_motion.dart';
import 'package:chat_ui/src/record/skin/record_field_words.dart';
import 'package:chat_ui/src/record/skin/record_transcript.dart';
import 'package:chat_ui/src/record/skin/record_transcript_style.dart';
import 'package:chrome_foundation/chrome_foundation.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/widgets.dart';

/// The words of a recording over its row as they are said: a field that grows
/// with them, six lines at most, what can be done about them over it, and once
/// the take waits a button that sends them in its place.
///
/// `ChatRecordButton` has it, where `ChatRecordSkin.transcript` gives words.
/// What it says and offers on a platform is the policy's
/// `RecordLiveTextPolicy`, its measures are the style's
/// `RecordTranscriptSpec`, and how it moves is a `RecordFieldMotion`.
///
/// A screen reader finds the whole text in it and is not told of each new
/// word; what the user has to act on is told.
class ChatRecordTranscript extends StatefulWidget {
  /// The words of [skin], as wide as the place they are given.
  const ChatRecordTranscript({
    required this.skin,
    this.languageMenuLook,
    this.languageMenuEntries,
    this.actionBuilder,
    super.key,
  });

  /// Whose words they are.
  final ChatRecordSkin skin;

  /// How the menu of the languages looks; null for
  /// [ChatRecordLanguageMenu.stockLook].
  final ChromeMenuLook? languageMenuLook;

  /// Its rows; null for [ChatRecordLanguageMenu.entriesOf].
  final ChatRecordLanguageEntries? languageMenuEntries;

  /// Draws an action over the field in the host's own way.
  final ChatRecordTranscriptActionBuilder? actionBuilder;

  /// Key of the field itself, without what is over it.
  static const ValueKey<String> fieldKey = ValueKey<String>(
    'record-words-field',
  );

  /// Key of the button that sends the words.
  static const ValueKey<String> sendKey = ValueKey<String>(
    'record-send-as-text',
  );

  @override
  State<ChatRecordTranscript> createState() => _ChatRecordTranscriptState();
}

/// A frame of the field passed.
final class _Frame extends ChangeNotifier {
  void tell() => notifyListeners();
}

class _ChatRecordTranscriptState extends State<ChatRecordTranscript>
    with SingleTickerProviderStateMixin {
  late final Ticker _ticker;
  late final RecordFieldMotion _motion = RecordFieldMotion(_spec);
  late ChatRecordLanguageMenu _menu;
  final _Frame _frame = _Frame();

  /// What was shown last; it stays while the field goes.
  RecordTranscript? _last;
  RecordFieldWords? _words;
  RecordFieldWords? _old;
  Duration _ticked = Duration.zero;

  ChatRecordSkin get _skin => widget.skin;
  RecordTranscriptSpec get _spec => _skin.style.transcript;
  ChromeMotionSpeed get _speed => _skin.speed;

  @override
  void initState() {
    super.initState();
    _ticker = createTicker(_onTick);
    _attach();
  }

  void _attach() {
    _menu = ChatRecordLanguageMenu(_skin);
    _skin.transcript.addListener(_onTranscript);
    _onTranscript();
  }

  void _detach(ChatRecordSkin skin) {
    skin.transcript.removeListener(_onTranscript);
    _menu.dispose();
  }

  @override
  void didUpdateWidget(ChatRecordTranscript oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (identical(oldWidget.skin, widget.skin)) return;
    _detach(oldWidget.skin);
    oldWidget.skin.releaseWords(this);
    _attach();
  }

  @override
  void dispose() {
    _detach(_skin);
    _skin.releaseWords(this);
    _ticker.dispose();
    _frame.dispose();
    _forgetWords();
    super.dispose();
  }

  void _forgetWords() {
    _words?.dispose();
    _old?.dispose();
    _words = _old = null;
  }

  void _onTranscript() {
    final next = _skin.transcript.value;
    final before = _last;
    if (next == null) {
      if (before == null) return;
      if (_speed.isInstant) return _goAtOnce();
      return _run();
    }
    _skin.holdWords(this);
    _motion.spec = _spec;
    final change = _motion.setText(
      RecordFieldWords.textOf(next),
      animates: !_speed.isInstant,
      another: before != null && before.trim != next.trim,
    );
    if (change == RecordTextChange.replaced) {
      _old?.dispose();
      _old = _words;
      _words = null;
    }
    if (next != before) setState(() => _last = next);
    _run();
  }

  void _goAtOnce() {
    _motion.settle(null);
    _ticker.stop();
    setState(() => _last = null);
    _forgetWords();
    _skin.releaseWords(this);
  }

  void _run() {
    if (_speed.isInstant || _ticker.isActive) return;
    _ticked = Duration.zero;
    unawaited(_ticker.start());
  }

  void _onTick(Duration elapsed) {
    final transcript = _skin.transcript.value;
    if (_speed.isInstant) {
      if (transcript == null) return _goAtOnce();
      _motion.settle(transcript);
      _ticker.stop();
      return _frame.tell();
    }
    // How much of the field's time passes in a real second.
    const second = Duration(seconds: 1);
    final pace = second.inMicroseconds / _speed.scale(second).inMicroseconds;
    final passed = (elapsed - _ticked).inMicroseconds / 1e6 * pace;
    _ticked = elapsed;
    _motion.advance(
      passed,
      transcript,
      level: _skin.moment.level.clamp(0.0, 1.0),
    );
    if (_motion.isGone) {
      _ticker.stop();
      setState(() => _last = null);
      _forgetWords();
      return _skin.releaseWords(this);
    }
    if (_old != null && _motion.oldText <= 0) {
      setState(() {
        _old?.dispose();
        _old = null;
      });
    }
    _frame.tell();
    if (!_motion.moves) _ticker.stop();
  }

  void _scrollBy(double way, {bool isDragging = false}) {
    _motion.scrollBy(way, isDragging: isDragging);
    if (_speed.isInstant) _motion.settle(_last);
    _frame.tell();
    _run();
  }

  void _openLanguages(Rect anchor, {bool byHold = false}) => _menu
    ..look = widget.languageMenuLook
    ..entries = widget.languageMenuEntries
    ..open(context, anchor, byHold: byHold);

  @override
  Widget build(BuildContext context) {
    final transcript = _last;
    if (transcript == null) return const SizedBox.shrink();
    return ChatRecordInside(
      controller: _skin.record,
      child: LayoutBuilder(
        builder: (context, constraints) {
          _layOut(context, transcript, constraints.maxWidth);
          return ListenableBuilder(
            listenable: _frame,
            builder: (context, _) => _column(context, transcript),
          );
        },
      ),
    );
  }

  // --- The layout ------------------------------------------------------------

  double _endRoom(RecordTranscript transcript) => transcript.canSend
      ? _spec.sendInset + _spec.sendSize + _spec.sendGap
      : _spec.padding;

  TextStyle _style(BuildContext context) =>
      ChromeTypography.of(context).copyWith(
        fontSize: _spec.textSize,
        color: ChromeThemeScope.recordOf(context).time,
      );

  /// Lays the words out where the text, its style or its room is another, and
  /// tells the motion how tall they are.
  void _layOut(
    BuildContext context,
    RecordTranscript transcript,
    double width,
  ) {
    final style = _style(context);
    final scaler = MediaQuery.textScalerOf(context);
    final room = math
        .max(1, width - _spec.padding - _endRoom(transcript))
        .toDouble();
    final text = RecordFieldWords.textOf(transcript);
    var words = _words;
    if (text.isEmpty) {
      words?.dispose();
      words = _words = null;
    } else if (words == null ||
        words.text != text ||
        words.style != style ||
        words.scaler != scaler ||
        words.width != room) {
      final before = words;
      words = _words = RecordFieldWords(
        text: text,
        style: style,
        scaler: scaler,
        width: room,
        ambient: Directionality.of(context),
      )..marked = before?.text == text ? before!.marked : const [];
      before?.dispose();
    }
    if (words != null && transcript.kept != null) {
      words.marked = RecordFieldWords.markedIn(transcript);
    }
    if (words != null) {
      _motion.measure(
        line: words.painter.preferredLineHeight,
        words: words.painter.height,
      );
    } else {
      final note = TextPainter(
        text: TextSpan(text: _noteOf(context, transcript), style: style),
        textDirection: Directionality.of(context),
        textScaler: scaler,
        maxLines: _noteLines(transcript),
      )..layout(maxWidth: math.max(1, room - _spec.noteInset));
      _motion.measure(line: note.preferredLineHeight, words: note.height);
      note.dispose();
    }
    if (_speed.isInstant) _motion.settle(transcript);
  }

  // --- The parts -------------------------------------------------------------

  Widget _column(BuildContext context, RecordTranscript transcript) => Column(
    mainAxisSize: MainAxisSize.min,
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      if (_motion.actions.isNotEmpty &&
          ChromeStringsScope.recordOf(context).speech != null) ...[
        ChatRecordTranscriptActions(
          skin: _skin,
          motion: _motion,
          transcript: transcript,
          onLanguages: _openLanguages,
          builder: widget.actionBuilder,
        ),
        SizedBox(height: _spec.actionGap),
      ],
      _field(context, transcript),
    ],
  );

  Widget _field(BuildContext context, RecordTranscript transcript) {
    final isGoing = _skin.transcript.value == null;
    final shown = _motion.alpha.clamp(0.0, 1.0);
    return IgnorePointer(
      key: _fieldBox,
      ignoring: isGoing,
      child: Transform(
        transform: Matrix4.diagonal3Values(_motion.scaleX, _motion.scaleY, 1)
          ..setTranslationRaw(0, _motion.drop, 0),
        alignment: isGoing
            ? Alignment.bottomCenter
            : AlignmentDirectional(_spec.enterTip, 1),
        child: CustomPaint(
          painter: _GlowPainter(
            motion: _motion,
            color: ChromeThemeScope.recordOf(context).button,
            frame: _frame,
          ),
          child: GlassSurface(
            material: GlassMaterial.island,
            cornerRadius: _motion.radius,
            opacity: shown,
            child: Opacity(
              opacity: shown,
              child: SizedBox(
                key: ChatRecordTranscript.fieldKey,
                width: double.infinity,
                height: _motion.height,
                child: _content(context, transcript),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _content(BuildContext context, RecordTranscript transcript) {
    final tokens = ChromeThemeScope.recordOf(context);
    final isMirrored = Directionality.of(context) == TextDirection.rtl;
    return Stack(
      clipBehavior: Clip.none,
      children: [
        Positioned.fill(
          child: _gestures(
            context,
            transcript,
            child: Semantics(
              container: true,
              label: _words?.text,
              textDirection: _words?.painter.textDirection,
              onLongPress: transcript.opensLanguagesOnHold
                  ? () => _openFromField(byHold: false)
                  : null,
              onLongPressHint: transcript.opensLanguagesOnHold
                  ? ChromeStringsScope.recordOf(
                      context,
                    ).speech?.language(_languageOf(context, transcript))
                  : null,
              child: CustomPaint(
                painter: RecordFieldWordsPainter(
                  motion: _motion,
                  words: _words,
                  old: _old,
                  start: isMirrored ? _endRoom(transcript) : _spec.padding,
                  accent: tokens.button,
                  isGlowing:
                      ChromeThemeScope.paletteOf(context).brightness ==
                      Brightness.dark,
                  frame: _frame,
                ),
              ),
            ),
          ),
        ),
        if (transcript.note != null)
          PositionedDirectional(
            start: _spec.padding + _spec.noteInset,
            end: _endRoom(transcript),
            top: _motion.padding,
            child: IgnorePointer(
              child: Opacity(
                opacity: _spec.noteAlpha * _motion.newText,
                child: _note(context, transcript),
              ),
            ),
          ),
        PositionedDirectional(
          end: _spec.sendInset,
          top: _spec.sendInset,
          child: _send(context, tokens),
        ),
      ],
    );
  }

  String? _languageOf(BuildContext context, RecordTranscript transcript) =>
      RecordSpeechWords.of(context).nameOrNull(transcript.language);

  String _noteOf(BuildContext context, RecordTranscript transcript) =>
      switch (transcript.note) {
        final note? => RecordSpeechWords.of(
          context,
        ).note(note, download: _skin.record.policy.liveText.download),
        null => '',
      };

  /// What the user has to read may take a second line; what only passes stays
  /// in one.
  int _noteLines(RecordTranscript transcript) =>
      _isForUser(transcript) ? _spec.noteLines : 1;

  static bool _isForUser(RecordTranscript transcript) =>
      switch (transcript.note) {
        RecordTranscriptNote$Failed() ||
        RecordTranscriptNote$NeedsModel() => true,
        _ => false,
      };

  Widget _note(BuildContext context, RecordTranscript transcript) {
    final text = _noteOf(context, transcript);
    final style = _style(context);
    if (_isForUser(transcript)) {
      return Semantics(
        liveRegion: true,
        child: Text(
          text,
          maxLines: _noteLines(transcript),
          overflow: TextOverflow.ellipsis,
          style: style,
        ),
      );
    }
    // The numbers of a download are at its end: it gets smaller rather than
    // lose them.
    return FittedBox(
      fit: BoxFit.scaleDown,
      alignment: AlignmentDirectional.centerStart,
      child: ChromeRollingText(
        text: text,
        style: style,
        motion: ChromeRollingMotion(_spec.note),
        // Of a download only the numbers change.
        split: ChromeRollingSplit.words,
        restart: true,
        animate: !_speed.isInstant,
      ),
    );
  }

  Widget _gestures(
    BuildContext context,
    RecordTranscript transcript, {
    required Widget child,
  }) {
    final holds = transcript.opensLanguagesOnHold;
    return Listener(
      onPointerSignal: (event) {
        if (event is! PointerScrollEvent || _motion.scrollEnd <= 0) return;
        GestureBinding.instance.pointerSignalResolver.register(
          event,
          (event) => _scrollBy((event as PointerScrollEvent).scrollDelta.dy),
        );
      },
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        excludeFromSemantics: true,
        onVerticalDragUpdate: (drag) =>
            _scrollBy(-drag.delta.dy, isDragging: true),
        onVerticalDragEnd: (_) => _endScroll(),
        onVerticalDragCancel: _endScroll,
        onLongPressStart: holds ? (_) => _openFromField(byHold: true) : null,
        onLongPressMoveUpdate: holds
            ? (press) => _menu.track(press.globalPosition)
            : null,
        onLongPressEnd: holds ? (_) => _menu.release() : null,
        onLongPressCancel: holds ? _menu.cancel : null,
        onSecondaryTap: holds ? () => _openFromField(byHold: false) : null,
        child: child,
      ),
    );
  }

  void _endScroll() {
    _motion.endScroll();
    _run();
  }

  void _openFromField({required bool byHold}) {
    final box = _fieldBox.currentContext?.findRenderObject();
    if (box is! RenderBox || !box.hasSize) return;
    _openLanguages(box.localToGlobal(Offset.zero) & box.size, byHold: byHold);
  }

  final GlobalKey _fieldBox = GlobalKey();

  Widget _send(BuildContext context, RecordTokens tokens) {
    final share = _motion.send;
    if (share <= 0) return const SizedBox.shrink();
    final isThere = share > 0.6 && (_skin.transcript.value?.canSend ?? false);
    return IgnorePointer(
      ignoring: !isThere,
      child: ExcludeSemantics(
        excluding: !isThere,
        child: Opacity(
          opacity: share.clamp(0.0, 1.0),
          child: Transform.scale(
            scale: _motion.sendScale,
            child: Semantics(
              container: true,
              button: true,
              label: ChromeStringsScope.recordOf(context).sendAsText,
              child: SizedBox.square(
                dimension: _spec.sendSize,
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    color: tokens.button,
                    shape: BoxShape.circle,
                  ),
                  child: ChromeInk(
                    key: ChatRecordTranscript.sendKey,
                    color: tokens.onButton.withValues(
                      alpha: _spec.sendPressAlpha,
                    ),
                    circleRadius: _spec.sendSize / 2,
                    onTap: _skin.record.sendText,
                    child: Center(
                      child: ChromeIcon(
                        _spec.sendIcon,
                        size: _spec.sendIconSize,
                        color: tokens.onButton,
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Puts [child] over the row of [skin]: from where the row starts to the pill
/// over the button, or to the end of the button where there is no pill.
class ChatRecordTranscriptPlace extends StatelessWidget {
  /// Follows the button at [link].
  const ChatRecordTranscriptPlace({
    required this.skin,
    required this.link,
    required this.child,
    super.key,
  });

  /// Whose row it is.
  final ChatRecordSkin skin;

  /// The button.
  final LayerLink link;

  /// The words.
  final Widget child;

  @override
  Widget build(BuildContext context) => Positioned(
    left: 0,
    top: 0,
    child: ListenableBuilder(
      listenable: skin,
      builder: (context, child) {
        final place = skin.controlPlace;
        if (place == null) return const SizedBox.shrink();
        final style = skin.style;
        final spec = style.transcript;
        final end = switch (style.lock) {
          final lock? => -lock.width / 2 - spec.lockGap,
          null => place.right,
        };
        final isMirrored = Directionality.of(context) == TextDirection.rtl;
        return CompositedTransformFollower(
          link: link,
          targetAnchor: Alignment.center,
          followerAnchor: isMirrored
              ? Alignment.bottomLeft
              : Alignment.bottomRight,
          offset: Offset(isMirrored ? -end : end, place.top - spec.gap),
          showWhenUnlinked: false,
          child: SizedBox(width: math.max(0, end - place.left), child: child),
        );
      },
      child: ChromeTextRoot(child: child),
    ),
  );
}

/// The light around the field while it listens, stronger the louder it is.
final class _GlowPainter extends CustomPainter {
  _GlowPainter({
    required this.motion,
    required this.color,
    required Listenable frame,
  }) : super(repaint: frame);

  final RecordFieldMotion motion;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final strength = motion.listening * motion.alpha;
    if (strength <= 0) return;
    final spec = motion.spec;
    final alpha = spec.glowAlpha * (1 + 2 * motion.level) / 3 * strength;
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Offset.zero & size,
        Radius.circular(motion.radius),
      ),
      Paint()
        ..color = color.withValues(alpha: alpha)
        ..maskFilter = MaskFilter.blur(BlurStyle.outer, spec.glowBlur),
    );
  }

  @override
  bool shouldRepaint(_GlowPainter oldDelegate) =>
      oldDelegate.motion != motion || oldDelegate.color != color;
}
