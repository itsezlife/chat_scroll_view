import 'package:chat_scroll_view_example/src/feature/audio/data/tone_length.dart';
import 'package:content_model/content_model.dart' show ToneCandidate;
import 'package:flutter/foundation.dart' show Uint8List;
import 'package:mpx_library/mpx_library.dart'
    show FileIntake, IntakeFile, IntakeSource$Path;

/// The user's picking of a file that may become a tone.
final class TonePicking {
  /// Picks through what [intake] opens, reading files with [read].
  ///
  /// A file over [maxBytes] is not read: it is refused by its size.
  const TonePicking({
    required this.intake,
    required this.maxBytes,
    required this.read,
  });

  /// The system's file dialog.
  final Future<FileIntake> Function() intake;

  /// The most a tone may have.
  final int maxBytes;

  /// Gives the bytes of a file of this device.
  final Future<Uint8List> Function(String path) read;

  /// Lets the user pick one file; null when they picked none.
  Future<ToneCandidate?> pick() async {
    final files = await (await intake()).pickFiles(multiple: false);
    final file = files.firstOrNull;
    if (file == null) return null;
    final IntakeFile(:source, :name, :size, :mimeType) = file;
    // Only a browser gives anything but a path, and there no tone is added.
    if (source is! IntakeSource$Path) return null;
    return ToneCandidate(
      file: Uri.file(source.path),
      name: name,
      bytes: size,
      length: size > maxBytes ? null : ToneLength.of(await read(source.path)),
      mimeType: mimeType,
    );
  }
}
