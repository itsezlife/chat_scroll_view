import 'dart:math' as math;

import 'package:chat_ui/src/record/skin/record_transcript.dart';
import 'package:chat_ui/src/record/skin/record_transcript_style.dart';
import 'package:flutter/foundation.dart';

/// What another text does to the one in the field.
enum RecordTextChange {
  /// It is the same.
  none,

  /// Its start stays, and the words after it come in where they stand.
  continued,

  /// It is another text: the old one goes before the new one comes.
  replaced,
}

/// Words of the field that come in together: one word with the space before it.
@immutable
final class RecordWordFade {
  /// Creates a fade of the characters from [start] up to [end].
  const RecordWordFade({
    required this.start,
    required this.end,
    required this.at,
    required this.from,
  });

  /// Its first character.
  final int start;

  /// The one after its last.
  final int end;

  /// When it begins, in the seconds of [RecordFieldMotion.now].
  final double at;

  /// How much of it shows before: none of a new word, most of one that was
  /// there and is heard anew.
  final double from;
}

/// The field of a recording's words in motion, without a widget: how the words
/// come in, and how tall, how far scrolled, how lit it is, frame by frame.
///
/// The one who draws it gives it the text ([setText]), how tall that is laid
/// out ([measure]) and the time that passed ([advance]), and then reads what to
/// draw. The values of a `RecordTranscriptSpec` are its constants.
///
/// It is made so that a word that changes moves nothing else: words keep their
/// places from the field's top, a new height is taken only once it held for
/// [RecordTranscriptSpec.heightHolds], and a word heard anew never disappears.
final class RecordFieldMotion {
  /// Creates a field that is not there yet.
  RecordFieldMotion(this.spec);

  /// Its measures and times.
  RecordTranscriptSpec spec;

  /// The seconds that passed.
  double get now => _now;
  double _now = 0;

  // --- The words -------------------------------------------------------------

  /// The words in the field.
  String get text => _text;
  String _text = '';

  /// The words that still come in or settle.
  List<RecordWordFade> get fades => List.unmodifiable(_fades);
  final List<RecordWordFade> _fades = [];

  double _replacedAt = double.negativeInfinity;

  /// Puts [next] in the place of [text]. Without [animates] it is there at
  /// once. A text that is [another] has nothing to do with the one before,
  /// whatever they share: a trim took its words away.
  RecordTextChange setText(
    String next, {
    bool animates = true,
    bool another = false,
  }) {
    final old = _text;
    if (next == old) return RecordTextChange.none;
    _text = next;
    if (!animates) {
      _fades.clear();
      _replacedAt = double.negativeInfinity;
      return RecordTextChange.continued;
    }
    final isContinued =
        !another &&
        (next.startsWith(old) ||
            _sharedWords(old, next) > 0 ||
            _sharedWords(old.toLowerCase(), next.toLowerCase()) > 0);
    if (!isContinued) {
      _fades.clear();
      _replacedAt = _now;
      return RecordTextChange.replaced;
    }
    _comeIn(old, next, _shared(old, next));
    return RecordTextChange.continued;
  }

  void _comeIn(String old, String next, int same) {
    // Back to the start of the word the change landed in.
    var at = same;
    while (at > 0 && !_isSpace(next, at - 1)) {
      at--;
    }
    // One that still comes in goes on from where it is.
    var came = 1.0;
    for (final fade in _fades) {
      if (fade.end > at && fade.start < same) came = lookOf(fade).alpha;
    }
    _fades.removeWhere(
      (fade) => fade.end > at || _now - fade.at > _seconds(spec.wordSettles),
    );
    final revised = next.startsWith(old) ? 1.0 : spec.wordRevised;
    for (var k = 0; at < next.length; k++) {
      var end = at;
      while (end < next.length && _isSpace(next, end)) {
        end++;
      }
      while (end < next.length && !_isSpace(next, end)) {
        end++;
      }
      _fades.add(
        RecordWordFade(
          start: at,
          end: end,
          at:
              _now +
              math.min(k, spec.wordStaggerMost) * _seconds(spec.wordStagger),
          from: at >= old.length
              ? 0
              : k == 0
              ? math.min(came, revised)
              : revised,
        ),
      );
      at = end;
    }
  }

  static int _shared(String a, String b) {
    final most = math.min(a.length, b.length);
    var same = 0;
    while (same < most && a.codeUnitAt(same) == b.codeUnitAt(same)) {
      same++;
    }
    return same;
  }

  /// How many characters of whole words [a] and [b] begin with.
  static int _sharedWords(String a, String b) {
    var same = _shared(a, b);
    while (same > 0 && !_isSpace(b, same - 1)) {
      same--;
    }
    return same;
  }

  static final RegExp _space = RegExp(r'\s');
  static bool _isSpace(String text, int at) => text.startsWith(_space, at);

  /// How much of [fade] shows now, and how far it has gone from the colour of
  /// the button to that of the text.
  ({double alpha, double settled}) lookOf(RecordWordFade fade) {
    final passed = _now - fade.at;
    final enter = spec.wordEnter;
    final came = enter.curve.transform(
      (passed / _seconds(enter.duration)).clamp(0.0, 1.0),
    );
    final settles =
        ((passed / _seconds(spec.wordSettles) - _staysTinted) /
                (1 - _staysTinted))
            .clamp(0.0, 1.0);
    return (
      alpha: fade.from + (1 - fade.from) * came,
      settled: _smooth(settles),
    );
  }

  /// The share of its settling for which a word keeps the button's colour.
  static const double _staysTinted = 0.2;

  /// How much of the text that was replaced still shows, 0 once it is gone.
  double get oldText => (1 - _replaced * 2).clamp(0.0, 1.0);

  /// How much of the text shows. It waits for [oldText] to go.
  double get newText => (_replaced * 2 - 1).clamp(0.0, 1.0);

  double get _replaced => _shareSince(_replacedAt, spec.wordsChange);

  bool _isMarked = false;
  double _unmarkedAt = double.negativeInfinity;

  /// How much of the button's colour is in the words that a trim takes away:
  /// all of it, and once they stay after all less and less.
  double get markedColor =>
      _isMarked ? 1 : 1 - _smooth(_shareSince(_unmarkedAt, spec.wordsChange));

  /// How strong the marks behind them are.
  double get marks => _marks;
  double _marks = 0;

  double _shareSince(double at, Duration whole) =>
      ((_now - at) / _seconds(whole)).clamp(0.0, 1.0);

  // --- The size --------------------------------------------------------------

  double _line = 0;
  double _words = 0;
  bool _isPlaced = false;

  /// Whether it has a size: it was measured since it last went.
  bool get isPlaced => _isPlaced;

  /// The text is [words] tall and one line of it [line]. A field that was not
  /// there takes its height at once.
  void measure({required double line, required double words}) {
    _line = line;
    _words = math.max(line, words);
    if (_isPlaced) return;
    _isPlaced = true;
    _height = _from = _to = _wanted;
    _pending = null;
  }

  /// Above and under the words.
  double get padding => math.max(6, (spec.height - _line) / 2);

  /// How much of the words can show at once.
  double get _room => math.min(_words, _line * spec.maxLines);

  double get _wanted => math.max(spec.height, _room + padding * 2);

  double _from = 0;
  double _to = 0;
  double _resizedAt = double.negativeInfinity;
  ({double height, double at})? _pending;

  /// How tall the field is.
  double get height => _height;
  double _height = 0;

  /// The radius of its corners.
  double get radius => math.min(spec.radius, _height / 2);

  void _resize() {
    final wanted = _wanted;
    if ((wanted - _to).abs() > 0.5) {
      final pending = _pending;
      if (pending == null || (wanted - pending.height).abs() > 0.5) {
        _pending = (height: wanted, at: _now);
      } else if (_now - pending.at >= _seconds(spec.heightHolds)) {
        _from = _height;
        _to = wanted;
        _resizedAt = _now;
        _pending = null;
      }
    } else {
      _pending = null;
    }
    final share = spec.resize.curve.transform(
      _shareSince(_resizedAt, spec.resize.duration),
    );
    _height = _from + (_to - _from) * share;
  }

  // --- The scroll ------------------------------------------------------------

  double? _held;
  bool _isDragging = false;

  /// How far the words are scrolled up.
  double get scroll => _scroll;
  double _scroll = 0;

  /// How far they can be.
  double get scrollEnd => math.max(0, _words - _room);

  /// A finger or a wheel moves the words by [way]: up is less.
  void scrollBy(double way, {bool isDragging = false}) {
    if (scrollEnd <= 0) return;
    _isDragging = isDragging;
    _scroll = _held = (_scroll + way).clamp(0.0, scrollEnd);
    _letGo();
  }

  /// The finger let go.
  void endScroll() {
    _isDragging = false;
    _letGo();
  }

  /// Back at the end it goes on with the words.
  void _letGo() {
    if (_held case final held?
        when !_isDragging && held >= scrollEnd - _followsWithin) {
      _held = null;
    }
  }

  /// Where the words begin, from the field's top.
  double get wordsTop => padding - _scroll;

  void _follow(double seconds) {
    _letGo();
    final target = (_held ?? scrollEnd).clamp(0.0, scrollEnd);
    _scroll = _isDragging
        ? target
        : _approach(_scroll, target, seconds, spec.scrollEase);
  }

  static const double _followsWithin = 4;

  /// How strongly the words fade at the field's top.
  double get fadeAbove => _edge(_scroll);

  /// How strongly they fade at its bottom.
  double get fadeBelow => _edge(scrollEnd - _scroll);

  static double _edge(double hidden) =>
      hidden > 1 ? math.min(1, hidden / 8) : 0;

  // --- Coming, going, listening ----------------------------------------------

  double _shown = 0;
  bool _isShown = false;
  double _shownAt = 0;

  /// Whether nothing of it is left.
  bool get isGone => !_isShown && _shown <= 0;

  /// How far it is in, eased.
  double get shown =>
      (_isShown ? spec.enter.curve : spec.leave.curve).transform(_shown);

  /// How opaque it is.
  double get alpha => _isShown ? shown : shown * shown;

  /// How far below its place it is.
  double get drop => _isShown ? spec.rise * (1 - shown) : 0;

  /// Its width against what it comes to. It comes in whole, and goes by
  /// folding down.
  double get scaleX => _scaleFrom(_isShown ? spec.enterScale : spec.leaveWidth);

  /// Its height against what it comes to.
  double get scaleY =>
      _scaleFrom(_isShown ? spec.enterScale : spec.leaveHeight);

  double _scaleFrom(double from) => from + (1 - from) * shown;

  /// How much it listens, 0 to 1.
  double get listening => _listening;
  double _listening = 0;

  /// How loud it is, eased.
  double get level => _level;
  double _level = 0;

  /// How far it stands still: no more words are heard.
  double get standing => _standing;
  double _standing = 0;

  double _canSend = 0;

  /// How far the button that sends is in.
  double get send => _smooth(math.min(_standing, _canSend));

  /// The scale of that button.
  double get sendScale => spec.sendFrom + (1 - spec.sendFrom) * send;

  /// How much of the caret shows.
  double get caret {
    final turn = (_now - _shownAt) / _seconds(spec.caretPeriod);
    final blink = 0.5 + 0.5 * math.cos(turn * 2 * math.pi);
    return math.min(1, blink * 1.6) * _listening * alpha;
  }

  // --- The actions -----------------------------------------------------------

  final Map<RecordTranscriptAction, double> _actions = {};
  List<RecordTranscriptAction> _wantedActions = const [];

  /// The actions there are, those on their way out too, in their order.
  List<RecordTranscriptAction> get actions => [
    for (final action in RecordTranscriptAction.values)
      if (_actions.containsKey(action)) action,
  ];

  /// How far [action] is in, 0 to 1.
  double shareOf(RecordTranscriptAction action) => _actions[action] ?? 0;

  /// How [action] stands by that: how opaque, how far under its place, in
  /// what scale.
  ({double alpha, double drop, double scale}) actionLook(
    RecordTranscriptAction action,
  ) {
    final share = shareOf(action);
    final eased = _smooth(share);
    final isSend = action == RecordTranscriptAction.sendText;
    final from = isSend ? spec.action.sendEnterScale : spec.action.enterScale;
    return (
      alpha: share * alpha,
      drop: isSend ? 0 : spec.actionRise * (1 - eased),
      scale: from + (1 - from) * eased,
    );
  }

  bool _isKnown = false;

  /// How sure the name of the language is, 0 while it is detected.
  double get known => _known;
  double _known = 0;

  double _labelWanted = 0;

  /// How wide the name of the language is, which follows another name.
  double get labelWidth => _label;
  double _label = 0;

  /// The name of the language is [width] wide.
  void measureLabel(double width) {
    if (_label == 0) _label = width;
    _labelWanted = width;
  }

  void _act(double seconds) {
    for (final action in _wantedActions) {
      _actions[action] ??= 0;
    }
    for (final action in [..._actions.keys]) {
      final isWanted = _wantedActions.contains(action);
      final share = _approach(
        _actions[action]!,
        isWanted && _isShown ? 1 : 0,
        seconds,
        action == RecordTranscriptAction.sendText
            ? spec.sendEase
            : spec.actionEase,
      );
      if (!isWanted && share < _still) {
        _actions.remove(action);
      } else {
        _actions[action] = share;
      }
    }
    _known = _approach(_known, _isKnown ? 1 : 0, seconds, spec.knownEase);
    _label = _approach(_label, _labelWanted, seconds, spec.labelEase);
  }

  // --- Time ------------------------------------------------------------------

  /// Lets [seconds] pass towards what is shown now: [transcript], null while
  /// the field goes, as loud as [level].
  void advance(
    double seconds,
    RecordTranscript? transcript, {
    double level = 0,
  }) {
    _now += seconds;
    // After a long gap it goes on by a step, not by a jump.
    final step = math.min(seconds, 0.05);
    _take(transcript);
    _shown =
        (_shown +
                (_isShown
                    ? step / _seconds(spec.enter.duration)
                    : -step / _seconds(spec.leave.duration)))
            .clamp(0.0, 1.0);
    final listens = transcript?.isListening ?? false;
    if (transcript != null) {
      _standing =
          (_standing +
                  (listens
                      ? -step / _seconds(spec.resumes)
                      : step / _seconds(spec.stands)))
              .clamp(0.0, 1.0);
    }
    _listening = _approach(_listening, listens ? 1 : 0, step, spec.listenEase);
    _level = _approach(
      _level,
      level,
      step,
      level > _level ? spec.levelRise : spec.levelFall,
    );
    _canSend = _approach(
      _canSend,
      transcript?.canSend ?? _canSend > 0.5 ? 1 : 0,
      step,
      spec.sendEase,
    );
    _marks = _approach(_marks, _isMarked ? 1 : 0, step, spec.markEase);
    _act(step);
    if (_isPlaced) {
      _resize();
      _follow(step);
    }
    if (isGone) _forget();
  }

  /// Puts everything where it goes, for a motion that is off.
  void settle(RecordTranscript? transcript) {
    _take(transcript);
    _fades.clear();
    _replacedAt = _unmarkedAt = double.negativeInfinity;
    _shown = transcript == null ? 0 : 1;
    final listens = transcript?.isListening ?? false;
    _standing = listens ? 0 : 1;
    _listening = listens ? 1 : 0;
    _level = 0;
    _canSend = transcript?.canSend ?? false ? 1 : 0;
    _shownAt = _now;
    _actions
      ..clear()
      ..addAll({for (final action in _wantedActions) action: 1});
    _known = _isKnown ? 1 : 0;
    _marks = _isMarked ? 1 : 0;
    _label = _labelWanted;
    _pending = null;
    _height = _from = _to = _wanted;
    _scroll = math.min(_held ?? scrollEnd, scrollEnd);
    if (isGone) _forget();
  }

  void _take(RecordTranscript? transcript) {
    final isShown = transcript != null;
    if (isShown && !_isShown) _shownAt = _now;
    _isShown = isShown;
    if (transcript == null) return;
    _wantedActions = transcript.actions;
    _isKnown = transcript.language != null;
    final isMarked = transcript.kept != null;
    if (_isMarked && !isMarked) _unmarkedAt = _now;
    _isMarked = isMarked;
  }

  void _forget() {
    _isPlaced = false;
    _text = '';
    _fades.clear();
    _actions.clear();
    _replacedAt = _unmarkedAt = double.negativeInfinity;
    _isMarked = false;
    _held = null;
    _isDragging = false;
    _marks = _scroll = _standing = _canSend = _listening = _level = _known = 0;
    _label = 0;
  }

  /// Whether the next frame is another one than this.
  bool get moves =>
      !isGone &&
      (!_isShown ||
          _shown < 1 ||
          _listening > _still ||
          (_standing > 0 && _standing < 1) ||
          (_canSend > _still && _canSend < 1 - _still) ||
          _fades.any((fade) => _now - fade.at < _seconds(spec.wordSettles)) ||
          _replaced < 1 ||
          (markedColor > 0 && markedColor < 1) ||
          (_marks - (_isMarked ? 1 : 0)).abs() > _still ||
          _pending != null ||
          (_height - _wanted).abs() > 0.5 ||
          (_scroll - (_held ?? scrollEnd)).abs() > 0.5 ||
          _actions.entries.any(
            (it) =>
                (it.value - (_wantedActions.contains(it.key) ? 1 : 0)).abs() >
                _still,
          ) ||
          (_label - _labelWanted).abs() > 0.5 ||
          (_known - (_isKnown ? 1 : 0)).abs() > _still);

  static const double _still = 0.01;

  static double _seconds(Duration time) => time.inMicroseconds / 1e6;

  static double _smooth(double t) => t * t * (3 - 2 * t);

  /// Nears [target] so that two thirds of the way are gone in [ease].
  static double _approach(
    double at,
    double target,
    double seconds,
    Duration ease,
  ) => at + (target - at) * (1 - math.exp(-seconds / _seconds(ease)));
}
