import 'dart:async';
import 'dart:ui' as ui;

import 'package:attach_model/attach_model.dart' show EditFile;
import 'package:chat_scroll_view_example/src/common/environment_specific/local_file.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/painting.dart';
import 'package:mpx_core/mpx_core.dart' show RecipeAssetId;
import 'package:mpx_editor/mpx_editor.dart';

/// The image of a picture the media editor made, read from the edits' folder.
///
/// Equal files are equal images: a name is never given to another picture. One
/// that failed is asked for again the next time.
@immutable
final class KeptPictureImage extends ImageProvider<KeptPictureImage> {
  /// The picture [file] of [directory].
  const KeptPictureImage(this.directory, this.file);

  /// The edits' folder.
  final EditFiles directory;

  /// The picture's file.
  final EditFile file;

  @override
  Future<KeptPictureImage> obtainKey(ImageConfiguration configuration) =>
      SynchronousFuture(this);

  @override
  ImageStreamCompleter loadImage(
    KeptPictureImage key,
    ImageDecoderCallback decode,
  ) => MultiFrameImageStreamCompleter(
    codec: _load(decode),
    scale: 1,
    debugLabel: file.name,
  );

  Future<ui.Codec> _load(ImageDecoderCallback decode) async {
    try {
      final bytes = await bytesOf(directory, file);
      return await decode(await ui.ImmutableBuffer.fromUint8List(bytes));
    } on Object {
      // The cache would answer with this failure for good.
      scheduleMicrotask(() => PaintingBinding.instance.imageCache.evict(this));
      rethrow;
    }
  }

  /// The encoded picture in [file]; fails when it is gone.
  static Future<Uint8List> bytesOf(EditFiles directory, EditFile file) =>
      switch (directory.sourceOf(RecipeAssetId(file.name))) {
        EditSource$File(:final path) => $readLocalFile(path),
        EditSource$Bytes(:final bytes) => Future.value(bytes),
        EditSource$Image() => throw StateError('An edit is kept in a file.'),
      };

  @override
  bool operator ==(Object other) =>
      other is KeptPictureImage && other.file == file;

  @override
  int get hashCode => file.hashCode;
}
