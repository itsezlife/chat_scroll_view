import 'dart:math' as math;

import 'package:chat_scroll_view/chat_scroll_view.dart'
    show ChatSmoothContour, ChatTextBoxesOf, ChatTextUnderlay;
import 'package:content_model/content_model.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/widgets.dart';
import 'package:message_media/src/policy/row/media_transcript_look.dart';
import 'package:meta/meta.dart';

/// The tint over the word being said.
///
/// Told of the word by [show]: a new word comes in as the last one goes, or,
/// while the position is held, the tint slides from the one to the other.
@internal
final class MediaWordTint extends ChatTextUnderlay {
  /// A tint of [look] in [color], its time from [vsync].
  MediaWordTint({
    required TickerProvider vsync,
    required MediaWordHighlight look,
    required Color color,
  }) : _look = look,
       _color = color {
    _ticker = vsync.createTicker(_onTick);
  }

  late final Ticker _ticker;
  MediaWordHighlight _look;
  Color _color;

  // The time is the ticker's, going on from where it stopped.
  Duration _before = Duration.zero;
  Duration _now = Duration.zero;

  TranscribedWord? _word;
  Duration? _shownAt;
  TranscribedWord? _gone;
  Duration _goneAt = Duration.zero;
  Rect? _slidFrom;
  Duration _slidAt = Duration.zero;
  Rect? _drawn;

  /// The word tinted, or null.
  TranscribedWord? get word => _word;

  /// Draws as [look] in [color] from now on.
  void restyle(MediaWordHighlight look, Color color) {
    if (look == _look && color == _color) return;
    _look = look;
    _color = color;
    notifyListeners();
  }

  /// Tints [word], or none; [held] while the user holds the position, and
  /// [still] for a change without motion.
  void show(TranscribedWord? word, {bool held = false, bool still = false}) {
    final last = _word;
    if (word == last) return;
    _word = word;
    if (still) {
      _shownAt = null;
      _gone = null;
      _slidFrom = null;
    } else if (held && word != null && last != null && _drawn != null) {
      _slidFrom = _drawn;
      _slidAt = _now;
      _shownAt = null;
      _gone = null;
    } else {
      _slidFrom = null;
      _gone = last;
      _goneAt = _now;
      _shownAt = _now;
    }
    if (_moves && !_ticker.isActive) _ticker.start().ignore();
    notifyListeners();
  }

  double _shareOf(Duration since, Duration over) => over <= Duration.zero
      ? 1
      : ((_now - since).inMicroseconds / over.inMicroseconds).clamp(0.0, 1.0);

  bool get _moves =>
      (_gone != null && _shareOf(_goneAt, _look.appear) < 1) ||
      (_slidFrom != null && _shareOf(_slidAt, _look.slide) < 1) ||
      (_shownAt != null && _shareOf(_shownAt!, _look.appear) < 1);

  void _onTick(Duration elapsed) {
    _now = _before + elapsed;
    if (!_moves) {
      _ticker.stop();
      _before = _now;
      _gone = null;
      _slidFrom = null;
      _shownAt = null;
    }
    notifyListeners();
  }

  @override
  void paint(Canvas canvas, Size size, ChatTextBoxesOf boxesOf) {
    if (_gone case final gone?) {
      final at = _look.curve.transform(_shareOf(_goneAt, _look.appear));
      _paintWord(canvas, boxesOf(0, gone.start, gone.end), 1 - at);
    }
    _drawn = null;
    final word = _word;
    if (word == null) return;
    final boxes = boxesOf(0, word.start, word.end);
    if (boxes.isEmpty) return;
    final bounds = _boundsOf(boxes);
    if (_slidFrom case final from?) {
      final time = _shareOf(_slidAt, _look.slide);
      if (time < 1) {
        final rect = Rect.lerp(from, bounds, _look.curve.transform(time))!;
        _drawn = rect;
        final scale = 1 - _look.slideDip * math.sin(math.pi * time);
        canvas.drawRRect(
          RRect.fromRectAndRadius(
            Rect.fromCenter(
              center: rect.center,
              width: rect.width * scale,
              height: rect.height * scale,
            ),
            Radius.circular(_look.radius * scale),
          ),
          Paint()..color = _tint(1),
        );
        return;
      }
    }
    _drawn = bounds;
    final shown = _shownAt;
    _paintWord(
      canvas,
      boxes,
      shown == null ? 1 : _look.curve.transform(_shareOf(shown, _look.appear)),
    );
  }

  void _paintWord(Canvas canvas, List<Rect> boxes, double shown) {
    if (shown <= 0 || boxes.isEmpty) return;
    final centre = _boundsOf(boxes).center;
    final scale = _look.startScale + (1 - _look.startScale) * shown;
    canvas
      ..save()
      ..translate(centre.dx, centre.dy)
      ..scale(scale)
      ..translate(-centre.dx, -centre.dy)
      ..drawPath(
        ChatSmoothContour.buildPath(boxes, radius: _look.radius),
        Paint()..color = _tint(shown),
      )
      ..restore();
  }

  Color _tint(double shown) =>
      _color.withValues(alpha: _color.a * _look.opacity * shown);

  static Rect _boundsOf(List<Rect> boxes) =>
      boxes.reduce((all, box) => all.expandToInclude(box));

  @override
  void dispose() {
    _ticker.dispose();
    super.dispose();
  }
}
