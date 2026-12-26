import 'dart:async';

import 'package:chat_scroll_view_example/src/feature/media_editor/data/moving_frames.dart';
import 'package:chat_scroll_view_example/src/feature/outbox/platform/local_file.dart';
import 'package:flutter/foundation.dart';
import 'package:l/l.dart';
import 'package:mpx_core/mpx_core.dart';
import 'package:mpx_editor/mpx_editor.dart';
import 'package:mpx_lottie/mpx_lottie.dart';
import 'package:mpx_video_decoder/mpx_video_decoder.dart';

/// Where the app's moving content is read from, and what draws it, for
/// whoever needs its frames one by one.
@immutable
final class MovingContentSource {
  /// Creates the source.
  const MovingContentSource({
    required this.fetcher,
    required this.startLottie,
    required this.startVideo,
  });

  /// Where the bytes of any content come from.
  final ContentFetcher fetcher;

  /// Starts a renderer of vector animations of its own; fails where there is
  /// none.
  final Future<LottieEngine> Function() startLottie;

  /// Starts a decoder of videos of its own; fails where there is none.
  final Future<VideoEngine> Function() startVideo;
}

/// Moving stickers and emoji as the media editor takes them: pictures asked
/// for one moment after another.
///
/// The chat plays the same content on renderers that share their frames and
/// drop what comes late. An export takes every frame, so the editor has
/// renderers of its own, one of each kind, started with the first content that
/// needs it. They end once this is disposed and the last picture is given back,
/// which an export still under way may do after the editor.
final class MovingContent {
  /// Pictures from [source].
  MovingContent(this._source);

  /// How long the bytes of content are waited for.
  static const Duration fetchWait = Duration(seconds: 15);

  final MovingContentSource _source;
  Future<LottieEngine?>? _lottie;
  Future<VideoEngine?>? _video;
  int _out = 0;
  bool _isDisposed = false;

  /// Whether content of [kind] can move at all.
  static bool moves(MediaKind kind) => switch (kind) {
    MediaKind.vectorAnimation ||
    MediaKind.animatedImage ||
    MediaKind.video => true,
    MediaKind.still ||
    MediaKind.vectorImage ||
    MediaKind.audio ||
    MediaKind.unknown => false,
  };

  /// The moving picture of [content]; null for content that stands still, that
  /// cannot be read or that nothing here can draw.
  Future<HostPicture?> open(MediaDescriptor content) async {
    if (_isDisposed || !moves(content.kind)) return null;
    _out++;
    MovingFrames? frames;
    try {
      frames = await _framesOf(content);
    } on Object catch (error, stackTrace) {
      l.w('Content does not move in the editor: $error', stackTrace);
    }
    if (frames == null) {
      _givenBack();
      return null;
    }
    final open = frames;
    return HostPicture.animated(
      duration: open.duration,
      frameRate: open.frameRate,
      frameAt: open.frameAt,
      onDispose: () => unawaited(_close(open)),
    );
  }

  Future<void> _close(MovingFrames frames) async {
    try {
      await frames.close();
    } on Object catch (error, stackTrace) {
      l.w('Moving content was not let go of: $error', stackTrace);
    } finally {
      _givenBack();
    }
  }

  /// Ends the renderers, after the last picture.
  void dispose() {
    if (_isDisposed) return;
    _isDisposed = true;
    _closeIfLast();
  }

  void _givenBack() {
    _out--;
    _closeIfLast();
  }

  void _closeIfLast() {
    if (!_isDisposed || _out > 0) return;
    unawaited(_lottie?.then((engine) => engine?.close()));
    unawaited(_video?.then((engine) => engine?.dispose()));
    _lottie = null;
    _video = null;
  }

  Future<MovingFrames?> _framesOf(MediaDescriptor content) async {
    switch (content.kind) {
      case MediaKind.vectorAnimation:
        final engine = await (_lottie ??= _started(_source.startLottie));
        if (engine == null) return null;
        return LottieFrames.open(engine, await _bytesOf(content));
      case MediaKind.video:
        final engine = await (_video ??= _started(_source.startVideo));
        if (engine == null) return null;
        return VideoFrames.open(engine, await _bytesOf(content));
      case MediaKind.animatedImage:
        return ImageFrames.open(await _bytesOf(content));
      case MediaKind.still ||
          MediaKind.vectorImage ||
          MediaKind.audio ||
          MediaKind.unknown:
        return null;
    }
  }

  static Future<T?> _started<T>(Future<T> Function() start) async {
    try {
      return await start();
    } on Object catch (error, stackTrace) {
      l.w('No renderer for the editor: $error', stackTrace);
      return null;
    }
  }

  Future<Uint8List> _bytesOf(MediaDescriptor content) async {
    final cancellation = CancellationToken();
    final timer = Timer(fetchWait, cancellation.cancel);
    final fetched = _source.fetcher.fetch(
      FetchRequest(
        descriptor: content,
        part: FetchPart.content,
        priority: AssetPriority.visible,
        cancellation: cancellation,
        whole: true,
      ),
    );
    try {
      final result = await fetched.timeout(fetchWait);
      try {
        return switch (result) {
          FetchedBytes(:final bytes) => bytes,
          FetchedFile(:final path) => await $readLocalFile(path),
          FetchedRanged() => throw UnsupportedError(
            'No file of ${content.key}',
          ),
        };
      } finally {
        result.release();
      }
    } on TimeoutException {
      // One that comes late is let go of.
      fetched.then((late) => late.release(), onError: (_) {}).ignore();
      rethrow;
    } finally {
      timer.cancel();
    }
  }
}
