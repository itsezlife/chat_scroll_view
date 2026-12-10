import 'dart:math' as math;
import 'dart:ui' show lerpDouble;

import 'package:chrome_foundation/src/motion/chrome_text_roll_timing.dart';
import 'package:chrome_foundation/src/motion/motion_spec.dart';
import 'package:flutter/widgets.dart';

// --- The split: which parts of the old and the new text stay, go, come ---

/// How a **rolling text** cuts the old and the new text into parts, and
/// which parts it keeps: a kept part slides from its old place to its new
/// one; the others roll (the old one leaves, the new one comes).
///
/// The texts are compared unit by unit: characters, or words when
/// [byWords] (a word keeps the space after it, so "3 of 12" is "3 ", "of "
/// and "12"). A run of units that differ becomes one part, so "5 messages"
/// to "4 messages" with words rolls "4 " alone, and "1 message" to
/// "2 messages" rolls the whole text as one part.
///
/// Presets: [plain] (left to right, a unit kept only while the old and
/// the new text agree in order), [characters] (each place matched from the
/// end: a number, "1.5x" to "2.5x" rolls the "2" alone, "9" to "10" brings
/// in the "1" and rolls the "9" into the "0"), [words] (the same by words:
/// a count, "4 messages" to "3 messages" rolls the number alone).
@immutable
final class ChromeRollingSplit {
  /// A split by the given rules.
  const ChromeRollingSplit({
    this.byWords = false,
    this.keepPlace = false,
    this.fromEnd = false,
    this.byLetter = false,
    this.edges = false,
    this.whole = false,
  });

  /// Left to right by characters: units match in order, a differing one
  /// advancing the new text alone; what is left over at the end rolls.
  static const ChromeRollingSplit plain = ChromeRollingSplit();

  /// Characters, each place matched against the same place from the end:
  /// a number or a value with a unit ("1.5x").
  static const ChromeRollingSplit characters = ChromeRollingSplit(
    keepPlace: true,
    fromEnd: true,
  );

  /// Words, each place matched against the same place from the end: a
  /// count with its noun ("3 messages"), "3 of 12".
  static const ChromeRollingSplit words = ChromeRollingSplit(
    byWords: true,
    keepPlace: true,
    fromEnd: true,
  );

  /// Whether the units are words (each with its trailing space) rather
  /// than characters.
  final bool byWords;

  /// Whether units are matched place by place (the same index in both
  /// texts) rather than in order.
  final bool keepPlace;

  /// With [keepPlace], whether places count from the end of the texts.
  final bool fromEnd;

  /// Whether a part that comes or goes is cut into single characters, each
  /// rolling on its own.
  final bool byLetter;

  /// Whether the texts are split into their common start, their common end
  /// (both kept) and the middle between (rolled): an edit inside a text.
  /// Wins over [keepPlace].
  final bool edges;

  /// Whether nothing is kept: the whole old text leaves and the whole new
  /// one comes. Wins over every other rule.
  final bool whole;

  List<String> _unitsOf(String text) {
    if (!byWords) return text.characters.toList();
    // A word keeps the space after it; n spaces make n + 1 words, so an
    // empty text is one empty word and a trailing space ends in one.
    final words = <String>[];
    var start = 0;
    for (var i = 0; i <= text.length; i++) {
      if (i == text.length || text.codeUnitAt(i) == 0x20) {
        words.add(text.substring(start, i < text.length ? i + 1 : i));
        start = i + 1;
      }
    }
    return words;
  }

  /// Walks [from] and [to] part by part, in the order the parts are laid
  /// out: [kept] for a part both texts share, [added] for one only [to]
  /// has, [removed] for one only [from] has.
  void _diff(
    String from,
    String to, {
    required void Function(String) kept,
    required void Function(String) added,
    required void Function(String) removed,
  }) {
    final o = _unitsOf(from);
    final n = _unitsOf(to);
    String join(List<String> units, int start, int end) =>
        units.sublist(start, end).join();
    void part(void Function(String) on, String text) {
      final letters = text.characters;
      if (byLetter && letters.length > 1) {
        letters.forEach(on);
        return;
      }
      on(text);
    }

    if (whole) {
      part(removed, join(o, 0, o.length));
      part(added, join(n, 0, n.length));
      return;
    }
    final minLength = math.min(n.length, o.length);
    if (edges) {
      var prefixEnd = 0;
      while (prefixEnd < minLength && n[prefixEnd] == o[prefixEnd]) {
        prefixEnd++;
      }
      var newSuffix = n.length;
      var oldSuffix = o.length;
      while (newSuffix > prefixEnd &&
          oldSuffix > prefixEnd &&
          n[newSuffix - 1] == o[oldSuffix - 1]) {
        newSuffix--;
        oldSuffix--;
      }
      if (prefixEnd > 0) kept(join(n, 0, prefixEnd));
      if (newSuffix > prefixEnd) part(added, join(n, prefixEnd, newSuffix));
      if (oldSuffix > prefixEnd) part(removed, join(o, prefixEnd, oldSuffix));
      if (newSuffix < n.length) kept(join(n, newSuffix, n.length));
      return;
    }
    if (keepPlace && fromEnd) {
      // Runs of equal and differing places, counted from the end; [eq] is
      // whether the run nearest the end is equal, the runs alternating.
      final runs = <int>[];
      var equal = true;
      var eq = true;
      var start = 0;
      for (var i = 0; i <= minLength; i++) {
        final a = n.length - i - 1;
        final b = o.length - i - 1;
        final same = a >= 0 && b >= 0 && n[a] == o[b];
        if (equal != same || i == minLength) {
          if (i - start > 0) {
            if (runs.isEmpty) eq = equal;
            runs.add(i - start);
          }
          equal = same;
          start = i;
        }
      }
      var a = n.length - minLength;
      var b = o.length - minLength;
      if (a > 0) part(added, join(n, 0, a));
      if (b > 0) part(removed, join(o, 0, b));
      for (var i = runs.length - 1; i >= 0; i--) {
        final count = runs[i];
        if ((i.isEven) == eq) {
          kept(
            n.length > o.length ? join(n, a, a + count) : join(o, b, b + count),
          );
        } else {
          part(added, join(n, a, a + count));
          part(removed, join(o, b, b + count));
        }
        a += count;
        b += count;
      }
      return;
    }
    if (keepPlace) {
      var equal = true;
      var start = 0;
      for (var i = 0; i <= minLength; i++) {
        final same = i < minLength && n[i] == o[i];
        if (equal != same || i == minLength) {
          if (i - start > 0) {
            if (equal) {
              part(kept, join(n, start, i));
            } else {
              part(added, join(n, start, i));
              part(removed, join(o, start, i));
            }
          }
          equal = same;
          start = i;
        }
      }
      if (n.length > minLength) part(added, join(n, minLength, n.length));
      if (o.length > minLength) part(removed, join(o, minLength, o.length));
      return;
    }
    // In order: a unit of the new text equal to the next unit of the old
    // one advances both; a differing one advances the new text alone.
    var aStart = 0;
    var bStart = 0;
    var equal = true;
    var b = 0;
    for (var a = 0; a <= minLength; a++) {
      final same = a < minLength && n[a] == o[b];
      if (equal != same || a == minLength) {
        if (a == minLength) {
          a = n.length;
          b = o.length;
        }
        final aLength = a - aStart;
        final bLength = b - bStart;
        if (aLength > 0 || bLength > 0) {
          if (aLength == bLength && equal) {
            kept(join(n, aStart, a));
          } else {
            if (aLength > 0) part(added, join(n, aStart, a));
            if (bLength > 0) part(removed, join(o, bStart, b));
          }
        }
        equal = same;
        aStart = a;
        bStart = b;
      }
      if (same) b++;
    }
  }

  @override
  bool operator ==(Object other) =>
      other is ChromeRollingSplit &&
      other.byWords == byWords &&
      other.keepPlace == keepPlace &&
      other.fromEnd == fromEnd &&
      other.byLetter == byLetter &&
      other.edges == edges &&
      other.whole == whole;

  @override
  int get hashCode =>
      Object.hash(byWords, keepPlace, fromEnd, byLetter, edges, whole);
}

// --- The motion ---

/// How a **rolling text** moves: the roll's duration and curve, how far a
/// part that comes or goes travels, whether the parts start one after
/// another, and whether they grow as they come.
@immutable
final class ChromeRollingMotion {
  /// A roll over [spec] moving parts [distance] font sizes.
  const ChromeRollingMotion(
    this.spec, {
    this.distance = 0.3,
    this.wave = 0,
    this.scale = 0,
  });

  /// The roll a changing label plays: 320 ms ease out quint, parts moving
  /// 0.3 of the font size, all at once.
  static const ChromeRollingMotion standard = ChromeRollingMotion(
    ChromeTextRollTiming.standard,
  );

  /// The quicker roll of a value that changes as a control moves (a speed):
  /// 165 ms ease out quint, 0.3 of the font size, in a wave one font size
  /// wide.
  static const ChromeRollingMotion quick = ChromeRollingMotion(
    ChromeTextRollTiming.quick,
    wave: 1,
  );

  /// The roll's duration and curve. The curve eases the whole roll; under
  /// a [wave] it eases each part's own share of it.
  final MotionSpec spec;

  /// How far a part that comes or goes moves, in font sizes.
  final double distance;

  /// The width, in font sizes, of the wave the parts roll in from the
  /// line's leading edge: a part this far behind another starts as that
  /// one ends. 0 rolls every part together.
  final double wave;

  /// How much smaller than full size a part that comes starts (and a part
  /// that goes ends): 0 keeps them full size.
  final double scale;

  @override
  bool operator ==(Object other) =>
      other is ChromeRollingMotion &&
      other.spec == spec &&
      other.distance == distance &&
      other.wave == wave &&
      other.scale == scale;

  @override
  int get hashCode => Object.hash(spec, distance, wave, scale);
}

/// Where a **rolling text** sits in its bounds.
enum ChromeRollingAlign {
  /// On the side its text reads from: the left, or the right for a
  /// right-to-left text.
  natural,

  /// On the left.
  left,

  /// On the right.
  right,

  /// In the middle.
  center,
}

// --- The line ---

/// One part of a rolling line: a run of the old or the new text laid out on
/// its own.
final class ChromeRollingPart {
  ChromeRollingPart._(this.text, this._painter, this.offset, this.opposite) {
    final metrics = _painter.computeLineMetrics();
    width = _painter.didExceedMaxLines && metrics.isNotEmpty
        ? metrics.first.width
        : _painter.width;
    baseline = _painter.computeDistanceToActualBaseline(
      TextBaseline.alphabetic,
    );
    height = _painter.height;
  }

  /// The part's text.
  final String text;

  final TextPainter _painter;

  /// Its distance from the start of its text, in reading order.
  final double offset;

  /// For a kept part, the index of the same part in the other text's
  /// parts; -1 for a part that comes or goes.
  final int opposite;

  /// Its width, its trailing space included.
  late final double width;

  /// From its top to its baseline.
  late final double baseline;

  /// Its height.
  late final double height;

  /// Whether both texts share it.
  bool get isKept => opposite >= 0;
}

/// The two texts of one roll cut into parts and laid out: what a
/// [ChromeRollingText] paints, and what a painter that draws a rolling value
/// among other things paints itself.
///
/// [split] decides the parts. A kept part slides from its place in the old
/// text to its place in the new one over the eased roll; a part that goes
/// moves down (or up, against [paint]'s `moveDown`) by the motion's
/// distance as it fades out, and a part that comes arrives from as far the
/// other way as it fades in. The line's width moves from the old text's to
/// the new one's.
///
/// Each part is measured and painted by one text painter, so the line never
/// shifts between the two. [dispose] releases them.
final class ChromeRollingLine {
  /// The roll from [from] to [to] in [style], cut by [split]. With a finite
  /// [maxWidth] a part is cut short with an ellipsis at the room left after
  /// the parts before it.
  ChromeRollingLine({
    required String from,
    required String to,
    required TextStyle style,
    this.split = ChromeRollingSplit.plain,
    TextScaler scaler = TextScaler.noScaling,
    double maxWidth = double.infinity,
  }) : fontSize = scaler.scale(style.fontSize ?? 14),
       isRtl = _isRtl(to) {
    final direction = isRtl ? TextDirection.rtl : TextDirection.ltr;
    TextPainter layout(String text, double room) {
      final painter = TextPainter(
        text: TextSpan(text: text, style: style),
        textDirection: direction,
        textScaler: scaler,
        maxLines: 1,
        ellipsis: '…',
      );
      return painter..layout(maxWidth: room > 0 ? room : double.infinity);
    }

    final now = <ChromeRollingPart>[];
    final old = <ChromeRollingPart>[];
    split._diff(
      from,
      to,
      kept: (text) {
        final painter = layout(
          text,
          maxWidth - math.min(_toWidth, _fromWidth).ceilToDouble(),
        );
        final current = ChromeRollingPart._(
          text,
          painter,
          _toWidth,
          old.length,
        );
        final previous = ChromeRollingPart._(
          text,
          painter,
          _fromWidth,
          now.length,
        );
        now.add(current);
        old.add(previous);
        _toWidth += current.width;
        _fromWidth += current.width;
      },
      added: (text) {
        final part = ChromeRollingPart._(
          text,
          layout(text, maxWidth - _toWidth.ceilToDouble()),
          _toWidth,
          -1,
        );
        now.add(part);
        _toWidth += part.width;
      },
      removed: (text) {
        final part = ChromeRollingPart._(
          text,
          layout(text, maxWidth - _fromWidth.ceilToDouble()),
          _fromWidth,
          -1,
        );
        old.add(part);
        _fromWidth += part.width;
      },
    );
    parts = List.unmodifiable(now);
    oldParts = List.unmodifiable(old);
    final (toBaseline, toHeight) = _extent(parts);
    final (fromBaseline, fromHeight) = _extent(oldParts);
    _toBaseline = toBaseline;
    _toHeight = toHeight;
    _fromBaseline = fromBaseline;
    _fromHeight = fromHeight;
  }

  /// How the texts are cut.
  final ChromeRollingSplit split;

  /// The font size the motion's distances are measured in.
  final double fontSize;

  /// Whether the new text reads right to left (it holds a Hebrew or Arabic
  /// letter): its parts are then placed from the right.
  final bool isRtl;

  /// The new text's parts, in reading order.
  late final List<ChromeRollingPart> parts;

  /// The old text's parts, in reading order.
  late final List<ChromeRollingPart> oldParts;

  double _fromWidth = 0;
  double _toWidth = 0;

  /// The old text's width.
  double get fromWidth => _fromWidth;

  /// The new text's width.
  double get toWidth => _toWidth;

  late final double _fromBaseline;
  late final double _fromHeight;
  late final double _toBaseline;
  late final double _toHeight;

  /// The line's height: the taller of the two texts.
  double get height => math.max(_fromHeight, _toHeight);

  /// The line's width at [t], the eased roll (0 the old text, 1 the new).
  double widthAt(double t) =>
      t >= 1 ? toWidth : lerpDouble(fromWidth, toWidth, t)!;

  /// The line's size at [t], the eased roll.
  Size sizeAt(double t) => Size(widthAt(t), height);

  static bool _isRtl(String text) {
    for (final unit in text.codeUnits) {
      if (unit >= 0x590 && unit <= 0x6ff) return true;
    }
    return false;
  }

  static (double, double) _extent(List<ChromeRollingPart> parts) {
    var above = 0.0;
    var below = 0.0;
    for (final part in parts) {
      above = math.max(above, part.baseline);
      below = math.max(below, part.height - part.baseline);
    }
    return (above, above + below);
  }

  /// The width of the fade that ends a line cut short at its fade edge.
  static const double fadeWidth = 16;

  /// Paints the line in [bounds] at [progress], the roll's linear progress
  /// (0 to 1), eased by [motion]'s curve: placed by [align] across the
  /// bounds' width and centred in their height.
  ///
  /// [moveDown] is the way the parts travel: a part that goes moves down
  /// and the one that comes arrives from above, or the other way round.
  /// With [fadeRight], what is drawn is cut at that x, its last
  /// [fadeWidth] fading out.
  void paint(
    Canvas canvas,
    Rect bounds,
    double progress, {
    ChromeRollingMotion motion = ChromeRollingMotion.standard,
    ChromeRollingAlign align = ChromeRollingAlign.natural,
    bool moveDown = true,
    double? fadeRight,
  }) {
    if (fadeRight != null) {
      // Cut horizontally only: the moving parts may leave the bounds'
      // height and still show.
      canvas.saveLayer(
        Rect.fromLTRB(
          bounds.left,
          bounds.top - bounds.height,
          fadeRight,
          bounds.bottom + bounds.height,
        ),
        Paint(),
      );
    }
    for (final frame in _framesAt(bounds, progress, motion, align, moveDown)) {
      _paintFrame(canvas, frame);
    }
    if (fadeRight != null) {
      canvas
        ..drawRect(
          Rect.fromLTRB(
            fadeRight - fadeWidth,
            bounds.top - bounds.height,
            fadeRight + 1,
            bounds.bottom + bounds.height,
          ),
          Paint()
            ..blendMode = BlendMode.dstOut
            ..shader =
                const LinearGradient(
                  colors: [Color(0x00000000), Color(0xFF000000)],
                ).createShader(
                  Rect.fromLTWH(fadeRight - fadeWidth, 0, fadeWidth, 1),
                ),
        )
        ..restore();
    }
  }

  /// The parts to paint at [progress], in painting order: the new text's
  /// parts, then the old text's parts that go.
  List<_Frame> _framesAt(
    Rect bounds,
    double progress,
    ChromeRollingMotion motion,
    ChromeRollingAlign align,
    bool moveDown,
  ) {
    final curve = motion.spec.curve;
    final t = progress >= 1 ? 1.0 : curve.transform(progress);
    final fullWidth = bounds.width;
    final fullHeight = bounds.height;
    // The shift that places a text [width] wide in the bounds.
    double shift(double width) => switch (align) {
      ChromeRollingAlign.left => 0,
      ChromeRollingAlign.right => fullWidth - width,
      ChromeRollingAlign.center => (fullWidth - width) / 2,
      ChromeRollingAlign.natural => isRtl ? fullWidth - width : 0,
    };
    double placed(ChromeRollingPart part, double textWidth) =>
        isRtl ? textWidth - (part.offset + part.width) : part.offset;
    final frames = <_Frame>[];
    if (t >= 1) {
      final top = bounds.top + (fullHeight - _toHeight) / 2;
      for (final part in parts) {
        frames.add(
          _Frame(
            part,
            Offset(
              bounds.left + placed(part, toWidth) + shift(toWidth),
              top + _toBaseline - part.baseline,
            ),
            1,
            1,
          ),
        );
      }
      return frames;
    }
    final width = lerpDouble(fromWidth, toWidth, t)!;
    final height = lerpDouble(_fromHeight, _toHeight, t)!;
    final baseline = lerpDouble(_fromBaseline, _toBaseline, t)!;
    final top = bounds.top + (fullHeight - height) / 2;
    final move = fontSize * motion.distance * (moveDown ? 1 : -1);
    final total = math.max(fromWidth, toWidth);
    final waveWidth = motion.wave * fontSize;
    // How far [part] of a text [textWidth] wide is through its own roll:
    // the whole roll, or under a wave its share of it, starting later the
    // further the part is from the line's leading edge.
    double localT(ChromeRollingPart part, double textWidth) {
      if (motion.wave <= 0 || total <= 0 || waveWidth <= 0) return t;
      final difference = total - textWidth;
      final alignment = switch (align) {
        ChromeRollingAlign.left => 0.0,
        ChromeRollingAlign.right => difference,
        ChromeRollingAlign.center => difference / 2,
        ChromeRollingAlign.natural => isRtl ? difference : 0.0,
      };
      final distance =
          part.offset + (isRtl ? difference - alignment : alignment);
      final duration = 1 / total * math.min(waveWidth, total);
      final offset = distance / total * (1 - duration);
      return curve.transform(((progress - offset) / duration).clamp(0.0, 1.0));
    }

    for (final part in parts) {
      var x = placed(part, toWidth);
      var y = baseline - part.baseline;
      final local = localT(part, toWidth);
      if (part.isKept) {
        final old = oldParts[part.opposite];
        x = lerpDouble(placed(old, fromWidth), x, t)!;
      } else {
        y -= move * (1 - local);
      }
      x += shift(part.isKept ? width : toWidth);
      frames.add(
        _Frame(
          part,
          Offset(bounds.left + x, top + y),
          part.isKept ? 1 : local,
          part.isKept || motion.scale <= 0
              ? 1
              : lerpDouble(1 - motion.scale, 1, local)!,
        ),
      );
    }
    for (final part in oldParts) {
      if (part.isKept) continue;
      final local = localT(part, fromWidth);
      final x = placed(part, fromWidth) + shift(fromWidth);
      final y = baseline - part.baseline + move * local;
      frames.add(
        _Frame(
          part,
          Offset(bounds.left + x, top + y),
          1 - local,
          motion.scale <= 0 ? 1 : lerpDouble(1, 1 - motion.scale, local)!,
        ),
      );
    }
    return frames;
  }

  static void _paintFrame(Canvas canvas, _Frame frame) {
    // The alpha a layer takes, as whole steps of 255, cut down.
    final alpha = (255 * frame.alpha).toInt().clamp(0, 255);
    if (alpha == 0) return;
    final part = frame.part;
    final scaled = (1 - frame.scale).abs() >= 0.001;
    if (scaled) {
      final pivot = frame.at + Offset(part.width / 2, part.height / 2);
      canvas
        ..save()
        ..translate(pivot.dx, pivot.dy)
        ..scale(frame.scale)
        ..translate(-pivot.dx, -pivot.dy);
    }
    if (alpha < 255) {
      canvas.saveLayer(null, Paint()..color = Color.fromARGB(alpha, 0, 0, 0));
    }
    part._painter.paint(canvas, frame.at);
    if (alpha < 255) canvas.restore();
    if (scaled) canvas.restore();
  }

  /// Releases the text painters.
  void dispose() {
    for (final part in parts) {
      part._painter.dispose();
    }
    for (final part in oldParts) {
      if (!part.isKept) part._painter.dispose();
    }
  }
}

final class _Frame {
  const _Frame(this.part, this.at, this.alpha, this.scale);

  final ChromeRollingPart part;

  /// The part's top left corner.
  final Offset at;

  final double alpha;

  final double scale;
}
