import 'package:flutter/foundation.dart';
import 'package:mpx_core/mpx_core.dart';
import 'package:mpx_player/mpx_player.dart';
import 'package:mpx_ui/mpx_ui.dart' show ExcerptPlayerSources;

/// What an attach editor needs to edit videos as well: the players they are
/// shown on and what reads their files.
@immutable
final class AttachVideoEditing {
  /// Videos on what [players] answers, the viewer's pool, so that a video goes
  /// on where it plays: asked when the first one is shown; [probe] reads a
  /// file as the preparation's transcoder does.
  const AttachVideoEditing({
    required this.players,
    required this.probe,
    this.files,
    this.excerpts,
    this.allowsCover = true,
  });

  /// The players.
  final PlayerPool Function() players;

  /// Reads what a transcoder knows of the video at a path.
  final Future<SourceVideo> Function(String path) probe;

  /// Tells the players where a video picked as a file is; null leaves those
  /// unedited. The pool's sources go through its [AttachVideoFiles.route].
  final AttachVideoFiles? files;

  /// Shows a video in the quality the user chooses, over the original while
  /// it plays (`CaptureVideoExcerpts` on the preparation's transcoder, in a
  /// folder of the cache the host sweeps at start); null shows none. Its files
  /// play on [players], whose sources go through [AttachVideoFiles.route].
  final VideoExcerpts? excerpts;

  /// Whether a cover may be chosen for this chat.
  final bool allowsCover;
}

/// The videos picked as files that are open in an editor, by the key it knows
/// each by, and what the editor makes to show a chosen quality: no library and
/// no cache can say where they are.
///
/// One per player pool, for the app's run.
final class AttachVideoFiles {
  final Map<MediaKey, String> _paths = {};

  /// Where players read each key's video: a file lent here in place, an
  /// excerpt of `AttachVideoEditing.excerpts` from its file, any other key as
  /// [otherwise] says.
  PlayerSourcesOf route(PlayerSourcesOf otherwise) =>
      (key) => switch (_paths[key]) {
        final path? => [PlayerSource.local(Uri.file(path))],
        null when ExcerptPlayerSources.handles(key) => ExcerptPlayerSources.of(
          key,
        ),
        null => otherwise(key),
      };

  /// Plays the file at [path] under [key] until the returned call.
  VoidCallback lend(MediaKey key, String path) {
    _paths[key] = path;
    return () => _paths.remove(key);
  }
}
