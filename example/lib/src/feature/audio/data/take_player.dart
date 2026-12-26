import 'package:mpx_core/mpx_core.dart';
import 'package:mpx_player/mpx_player.dart';

/// Hears a take before it is sent, with the engine that will play its message.
final class TakePlayer implements RecordPreviewEngine {
  const TakePlayer._(this._backends);

  /// The player of takes of [kinds] over [backends]; null where one of them
  /// has no engine here.
  static TakePlayer? over(PlayerBackends backends, Set<RecordKind> kinds) =>
      kinds.every((kind) => _backendOf(backends, kind) != null)
      ? TakePlayer._(backends)
      : null;

  final PlayerBackends _backends;

  // What the recorder writes on every platform.
  static PlayerBackend? _backendOf(PlayerBackends backends, RecordKind kind) =>
      switch (kind) {
        RecordKind.voice => backends.backendFor(
          SoundKind.voiceMessage,
          'audio/ogg',
        ),
        RecordKind.round => backends.backendFor(
          SoundKind.roundMessage,
          'video/mp4',
        ),
      };

  static const String _prefix = 'take:';

  static MediaKey _keyOf(RecordedTake take) =>
      MediaKey.remote('$_prefix${take.path}');

  @override
  RecordPreviewTrack open(RecordedTake take) => PlayerRecordPreviewEngine(
    backend: _backendOf(_backends, take.kind)!,
    keyOf: _keyOf,
  ).open(take);

  /// The files of the takes, everything else as [otherwise] says.
  static PlayerSourcesOf route(PlayerSourcesOf otherwise) =>
      (key) => switch (key) {
        MediaKey$Remote(:final id) when id.startsWith(_prefix) => Future.value([
          PlayerSource.local(uriOf(id.substring(_prefix.length))),
        ]),
        _ => otherwise(key),
      };

  /// Where the recording at [path] is: a file, or a page's own object.
  static Uri uriOf(String path) =>
      path.startsWith('blob:') ? Uri.parse(path) : Uri.file(path);
}
