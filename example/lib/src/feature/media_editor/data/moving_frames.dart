import 'dart:async';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:mpx_lottie/mpx_lottie.dart';
import 'package:mpx_video_decoder/mpx_video_decoder.dart';

/// The frames of one piece of moving content, drawn when they are asked for.
///
/// Every frame is a square with the content fitted into its middle, as the
/// chat draws a sticker. Its side is the one asked for, or less where the
/// content has no more.
abstract interface class MovingFrames {
  /// How long the content is.
  Duration get duration;

  /// How many frames a second it was made for.
  double get frameRate;

  /// The frame shown at [time], at most [maxSide] pixels a side, the caller's
  /// to dispose. Asked for one at a time.
  Future<ui.Image> frameAt(Duration time, int maxSide);

  /// Lets go of what draws it.
  Future<void> close();
}

/// [width] by [height] pixels fitted into a square.
@immutable
final class _Fit {
  /// Fits them into [asked] pixels a side, or into their own longer side when
  /// it is less.
  factory _Fit(int width, int height, int asked) {
    final longest = math.max(width, height);
    final side = math.max(1, math.min(asked, longest));
    return _Fit._(
      side: side,
      width: math.max(1, width * side ~/ longest),
      height: math.max(1, height * side ~/ longest),
    );
  }

  const _Fit._({required this.side, required this.width, required this.height});

  final int side;
  final int width;
  final int height;

  /// [image] in the middle of the square, in its place.
  Future<ui.Image> square(ui.Image image) async {
    if (image.width == image.height) return image;
    final recorder = ui.PictureRecorder();
    ui.Canvas(recorder).drawImage(
      image,
      ui.Offset((side - image.width) / 2, (side - image.height) / 2),
      ui.Paint(),
    );
    final picture = recorder.endRecording();
    try {
      return await picture.toImage(side, side);
    } finally {
      picture.dispose();
      image.dispose();
    }
  }

  static Future<ui.Image> decode(
    Uint8List pixels,
    int width,
    int height,
    ui.PixelFormat format,
  ) {
    final image = Completer<ui.Image>();
    ui.decodeImageFromPixels(pixels, width, height, format, image.complete);
    return image.future;
  }
}

/// A vector animation: any moment is drawn on its own.
final class LottieFrames implements MovingFrames {
  LottieFrames._(this._engine, this._handle, this._info);

  /// The frames of the file [bytes]; null when it is refused or has one frame.
  static Future<LottieFrames?> open(
    LottieEngine engine,
    Uint8List bytes,
  ) async {
    final loaded = await engine.load(bytes);
    switch (loaded) {
      case LottieLoaded(:final handle, :final info)
          when info.frameCount > 1 && info.frameRate > 0:
        return LottieFrames._(engine, handle, info);
      case LottieLoaded(:final handle):
        await engine.dispose(handle);
        return null;
      case _:
        return null;
    }
  }

  final LottieEngine _engine;
  final LottieHandle _handle;
  final LottieInfo _info;

  static const int _second = Duration.microsecondsPerSecond;

  @override
  late final Duration duration = Duration(
    microseconds: (_info.frameCount * _second / _info.frameRate).round(),
  );

  @override
  double get frameRate => _info.frameRate;

  @override
  Future<ui.Image> frameAt(Duration time, int maxSide) async {
    final frame = time.inMicroseconds * _info.frameRate / _second;
    final side = math.min(maxSide, LottiePixelJob.maxEdge);
    // Drawn, not decoded: it has pixels for any side.
    final longest = math.max(_info.width, _info.height);
    final fit = _Fit(
      _info.width * side ~/ longest,
      _info.height * side ~/ longest,
      side,
    );
    final [pixels] = await _engine.renderPixels([
      LottiePixelJob(
        handle: _handle,
        frame: frame.clamp(0, _info.frameCount - 1),
        width: fit.width,
        height: fit.height,
      ),
    ]);
    if (pixels == null) throw StateError('A frame was not drawn');
    return fit.square(
      await _Fit.decode(pixels, fit.width, fit.height, ui.PixelFormat.rgba8888),
    );
  }

  @override
  Future<void> close() => _engine.dispose(_handle);
}

/// A decoded frame and the time it is shown from.
typedef _Timed = ({ui.Image image, Duration start});

/// Content whose frames are read one after another: the next moment is a step
/// ahead, an earlier one starts over.
abstract base class _ReadFrames implements MovingFrames {
  _Timed? _shown;
  _Timed? _next;
  int _side = 0;

  /// Starts over, for frames of [side].
  Future<void> _start(int side);

  /// The next frame; null at the end.
  Future<_Timed?> _read();

  Future<void> _end();

  @override
  Future<ui.Image> frameAt(Duration time, int maxSide) async {
    final shown = _shown;
    if (shown == null || _side != maxSide || time < shown.start) {
      _drop();
      await _start(maxSide);
      _side = maxSide;
      _shown = await _read();
      _next = await _read();
    }
    while (_next != null && _next!.start <= time) {
      _shown?.image.dispose();
      _shown = _next;
      _next = null;
      _next = await _read();
    }
    return switch (_shown) {
      final shown? => shown.image.clone(),
      null => throw StateError('A frame was not read'),
    };
  }

  void _drop() {
    _shown?.image.dispose();
    _next?.image.dispose();
    _shown = _next = null;
  }

  @override
  Future<void> close() async {
    _drop();
    await _end();
  }
}

/// An animated picture file, read by the engine's own codecs.
final class ImageFrames extends _ReadFrames {
  ImageFrames._(this._descriptor, this._starts, this.duration, this.frameRate);

  /// The frames of the file [bytes]; null for a picture of one frame.
  static Future<ImageFrames?> open(Uint8List bytes) async {
    final buffer = await ui.ImmutableBuffer.fromUint8List(bytes);
    final ui.ImageDescriptor descriptor;
    try {
      descriptor = await ui.ImageDescriptor.encoded(buffer);
    } finally {
      buffer.dispose();
    }
    var isKept = false;
    try {
      final starts = <Duration>[];
      var end = Duration.zero;
      var shortest = _unset;
      // The file says how long each frame is only as it is read.
      final codec = await descriptor.instantiateCodec();
      try {
        if (codec.frameCount < 2) return null;
        for (var i = 0; i < codec.frameCount; i++) {
          final frame = await codec.getNextFrame();
          frame.image.dispose();
          final length = frame.duration < _shortest ? _unset : frame.duration;
          starts.add(end);
          end += length;
          if (length < shortest) shortest = length;
        }
      } finally {
        codec.dispose();
      }
      isKept = true;
      return ImageFrames._(
        descriptor,
        starts,
        end,
        Duration.microsecondsPerSecond / shortest.inMicroseconds,
      );
    } finally {
      if (!isKept) descriptor.dispose();
    }
  }

  // Files with no time of their own are played as browsers play them.
  static const Duration _shortest = Duration(milliseconds: 11);
  static const Duration _unset = Duration(milliseconds: 100);

  final ui.ImageDescriptor _descriptor;
  final List<Duration> _starts;

  @override
  final Duration duration;

  @override
  final double frameRate;

  ui.Codec? _codec;
  late _Fit _fit;
  int _index = 0;

  @override
  Future<void> _start(int side) async {
    // A codec at its end goes on from the start.
    if (_codec != null && side == _side && _index == _starts.length) {
      _index = 0;
      return;
    }
    _codec?.dispose();
    _codec = null;
    _fit = _Fit(_descriptor.width, _descriptor.height, side);
    _codec = await _descriptor.instantiateCodec(
      targetWidth: _fit.width,
      targetHeight: _fit.height,
    );
    _index = 0;
  }

  @override
  Future<_Timed?> _read() async {
    if (_index == _starts.length) return null;
    final start = _starts[_index++];
    final image = (await _codec!.getNextFrame()).image;
    return (image: await _fit.square(image), start: start);
  }

  @override
  Future<void> _end() async {
    _codec?.dispose();
    _descriptor.dispose();
  }
}

/// A short video, as video stickers and GIFs are.
final class VideoFrames extends _ReadFrames {
  VideoFrames._(
    this._engine,
    this._source,
    this._info,
    this.duration,
    this.frameRate,
  );

  /// The frames of the file [bytes]; null when it is refused or has one frame.
  static Future<VideoFrames?> open(VideoEngine engine, Uint8List bytes) async {
    final source = VideoSource.bytes(bytes);
    final opened = await engine.open(source, width: _probe, height: _probe);
    final VideoClip clip;
    switch (opened) {
      case VideoClipOpened(clip: final read):
        clip = read;
      case _:
        return null;
    }
    try {
      final info = clip.info;
      final rate = info.frameRate > 0 && info.frameRate.isFinite
          ? info.frameRate
          : _defaultRate;
      final length = switch (info.duration) {
        final length? when length > Duration.zero => length,
        _ => await _lengthOf(engine, clip, rate),
      };
      if (length * rate < const Duration(seconds: 2)) return null;
      return VideoFrames._(engine, source, info, length, rate);
    } finally {
      await engine.close(clip);
    }
  }

  static const int _probe = 16;
  static const double _defaultRate = 30;

  // A file that does not say how long it is is read once.
  static Future<Duration> _lengthOf(
    VideoEngine engine,
    VideoClip clip,
    double rate,
  ) async {
    final pixels = Uint8List(clip.frameBytes);
    var last = 0;
    while (true) {
      final frame = await engine.nextFrame(clip, destination: pixels);
      if (frame.status != VideoFrameStatus.frame) break;
      last = frame.ptsMs;
    }
    return Duration(milliseconds: last + (1000 / rate).round());
  }

  final VideoEngine _engine;
  final VideoSource _source;
  final VideoInfo _info;

  @override
  final Duration duration;

  @override
  final double frameRate;

  VideoClip? _clip;
  Uint8List _pixels = Uint8List(0);
  late _Fit _fit;

  @override
  Future<void> _start(int side) async {
    if (_clip case final clip? when side == _side) {
      if (await _engine.rewind(clip)) return;
    }
    await _end();
    _fit = _Fit(_info.width, _info.height, side);
    final opened = await _engine.open(
      _source,
      width: _fit.width,
      height: _fit.height,
    );
    switch (opened) {
      case VideoClipOpened(:final clip):
        _clip = clip;
        _pixels = Uint8List(clip.frameBytes);
      case _:
        throw StateError('A video did not open');
    }
  }

  @override
  Future<_Timed?> _read() async {
    final result = await _engine.nextFrame(_clip!, destination: _pixels);
    if (result.status != VideoFrameStatus.frame) return null;
    final image = await _Fit.decode(
      _pixels,
      _fit.width,
      _fit.height,
      ui.PixelFormat.bgra8888,
    );
    return (
      image: await _fit.square(image),
      start: Duration(milliseconds: result.ptsMs),
    );
  }

  @override
  Future<void> _end() async {
    final clip = _clip;
    _clip = null;
    if (clip != null) await _engine.close(clip);
  }
}
