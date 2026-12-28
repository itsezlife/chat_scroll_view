import 'dart:ui' as ui;

import 'package:attach_model/attach_model.dart';
import 'package:mpx_core/mpx_core.dart';

/// Reads out of a picked file what the file intake does not tell: how large a
/// picture is, how large and how long a video.
///
/// Only the head of a picture is read, no pixels. For
/// `ConfirmBoxController.readFacts`.
final class AttachFactsReader {
  /// Reads videos with [probe], as the preparation's transcoder does; without
  /// one they stay as they were picked.
  const AttachFactsReader({this.probe});

  /// Reads what a transcoder knows of the video at a path.
  final Future<SourceVideo> Function(String path)? probe;

  /// The facts of [item] with what its file says. As they are for an item that
  /// is no file on this device, no picture and no video. Fails for a file that
  /// cannot be read.
  Future<AttachFacts> read(AttachItem item) async {
    final facts = item.facts;
    return switch ((item.source, item.kind, probe)) {
      (
        AttachSource$File(:final path),
        AttachKind.photo || AttachKind.animation,
        _,
      ) =>
        facts.measured(dimensions: await _sizeOf(path)),
      (AttachSource$File(:final path), AttachKind.video, final probe?) =>
        switch (await probe(path)) {
          SourceVideo(:final dimensions, :final duration) => facts.measured(
            dimensions: AttachDimensions(dimensions.width, dimensions.height),
            duration: duration,
          ),
        },
      _ => facts,
    };
  }

  // As it is shown: turned as its file says.
  static Future<AttachDimensions> _sizeOf(String path) async {
    final buffer = await ui.ImmutableBuffer.fromFilePath(path);
    try {
      final head = await ui.ImageDescriptor.encoded(buffer);
      try {
        return AttachDimensions(head.width, head.height);
      } finally {
        head.dispose();
      }
    } finally {
      buffer.dispose();
    }
  }
}
