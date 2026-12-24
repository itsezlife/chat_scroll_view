import 'dart:convert';

import 'package:attach_model/attach_model.dart' as model;
import 'package:flutter/foundation.dart';
import 'package:mpx_core/mpx_core.dart';
import 'package:mpx_editor/mpx_editor.dart';
import 'package:mpx_ui/mpx_ui.dart' show EditedKeys;

/// What an editor's result is on an attach item: the encoded edits it is
/// opened with again, and the output it is sent as and drawn with.
typedef AttachItemResult = ({
  model.ItemEdits edits,
  model.DerivedOutput derived,
});

/// The file of an edited video, as a transcoder reads it, and its size.
typedef AttachVideoSource = ({SourceVideo video, int? byteSize});

/// Turns an editor's [EditResult] into the attach item's fields and back.
///
/// The recipe is kept as the editor encoded it, the export settings and what
/// moves as the UTF-8 of their JSON (`ExportSettingsCodec`, `EditMotionCodec`).
///
/// A photo is rendered by then and kept by its key (`EditedKeys`), which the
/// asset pipeline draws and preparation reads. A video is made only while it
/// is prepared, from its source and [preparationOf]: until then the item has
/// the picture that stands for it, its cover or first frame with the edit, and
/// what will come of it. So has a photo with something moving over it: it goes
/// as a short video without sound, an animation in every rule of the chat.
abstract final class AttachEditResults {
  static const _settings = ExportSettingsCodec();
  static const _recipe = EditRecipeBytesCodec();
  static const _motion = EditMotionCodec();

  // What a photo that moves is made at when nothing was chosen, as its
  // preparation does.
  static const CompressionPreset _photoStep = CompressionPreset.side854;

  /// The fields of [result], of a video when its file is given as [source].
  static AttachItemResult itemResultOf(
    EditResult result, {
    AttachVideoSource? source,
  }) => (
    edits: model.ItemEdits(
      recipe: result.encoded,
      settings: _bytesOf(_settings.encode(result.settings)),
      files: [for (final name in result.files) model.EditFile(name.value)],
      overlay: switch (result.overlay) {
        final overlay? => model.EditFile(overlay.value),
        null => null,
      },
      motion: switch (result.motion) {
        final motion? => _bytesOf(_motion.encode(motion)),
        null => null,
      },
    ),
    derived: switch ((source, result.motion?.picture)) {
      (final source?, _) => _video(result, source),
      (null, final picture?) => _movingPhoto(result, picture),
      (null, null) => _photo(result),
    },
  );

  static Uint8List _bytesOf(Map<String, Object?> map) =>
      utf8.encode(jsonEncode(map));

  static String? _keyOf(EditResult result) => switch (result.stillFile) {
    final file? => EditedKeys.keyOf(file).encoded,
    null => null,
  };

  static model.DerivedOutput _photo(EditResult result) {
    final key = _keyOf(result);
    return model.DerivedOutput(
      localKey: key,
      // The quality alone was chosen: the picture is the source's.
      thumbnailKey: result.recipe.isEmpty ? null : key,
      dimensions: switch (result.still?.size) {
        final size? => model.AttachDimensions(size.width, size.height),
        null => null,
      },
    );
  }

  static model.DerivedOutput _movingPhoto(
    EditResult result,
    MotionPicture picture,
  ) {
    final output = VideoOutput.of(
      picture.video,
      step: result.settings.videoStep ?? _photoStep,
      recipe: result.recipe,
      overlaid: true,
    );
    return model.DerivedOutput(
      thumbnailKey: _keyOf(result),
      kind: model.AttachKind.animation,
      dimensions: _dimensionsOf(output),
      duration: output.duration,
      byteSize: _mostBytesOf(output, result),
      muted: true,
      animated: true,
    );
  }

  static model.AttachDimensions _dimensionsOf(VideoOutput output) {
    final MediaDimensions(:width, :height) = output.compression.size;
    return model.AttachDimensions(width, height);
  }

  static int? _mostBytesOf(VideoOutput output, EditResult result) =>
      switch (output.estimatedBytes) {
        final bytes? when output.compression.passthrough => bytes,
        // As the editor holds it against the limit.
        final bytes? => (bytes * result.uploadMargin).ceil(),
        null => null,
      };

  static model.DerivedOutput _video(
    EditResult result,
    AttachVideoSource source,
  ) {
    final output = VideoOutput.of(
      source.video,
      step: result.settings.videoStep,
      recipe: result.recipe,
      overlaid: result.overlay != null || result.motion != null,
      sourceBytes: source.byteSize,
    );
    final key = _keyOf(result);
    final part = result.recipe.video;
    return model.DerivedOutput(
      thumbnailKey: key,
      coverKey: switch (part) {
        // An animation has no cover.
        VideoPart(muted: false, cover: _?) => key,
        _ => null,
      },
      dimensions: _dimensionsOf(output),
      duration: output.duration,
      byteSize: _mostBytesOf(output, result),
      muted: part?.muted ?? false,
    );
  }

  /// The result [item] was edited to, for an editor that opens it again;
  /// null when it is not edited or its edits cannot be read.
  static EditResult? resultOf(model.AttachItem item) {
    final edits = item.edits;
    if (edits == null) return null;
    try {
      return EditResult(
        recipe: _recipe.decode(edits.recipe),
        encoded: Uint8List.fromList(edits.recipe),
        settings: _settingsOf(edits),
        stillFile: fileOf(item.derived?.localKey ?? item.derived?.thumbnailKey),
        overlay: _overlayOf(edits),
        motion: _motionOf(edits),
      );
    } on FormatException {
      return null;
    }
  }

  /// Whether the edits of [item] are applied while it is prepared, by
  /// [preparationOf]: there is no file of it with them yet.
  static bool isPreparedWithEdits(model.AttachItem item) =>
      item.edits != null && item.derived?.localKey == null;

  /// Whether [item] is made into a video by its preparation: an edited video,
  /// or a photo with something moving over it.
  static bool isMadeAsVideo(model.AttachItem item) =>
      isPreparedWithEdits(item) &&
      (item.kind == model.AttachKind.video ||
          (item.derived?.animated ?? false));

  /// What the preparation of [item]'s source applies to it, its files in
  /// [directory].
  ///
  /// Throws a [FormatException] when the edits cannot be read, or miss a file
  /// with what was drawn or what moves: the item must not go without them.
  ///
  /// The [still] of the edit, its derived output's `thumbnailKey`, becomes the
  /// thumbnail of the message.
  static PreparationEdits preparationOf(
    model.ItemEdits edits, {
    required String directory,
    String? still,
  }) {
    final recipe = _recipe.decode(edits.recipe);
    final overlay = _overlayOf(edits);
    final motion = _motionOf(edits);
    if (PreparationEdits.missing(recipe, overlay: overlay, motion: motion)
        case final name?) {
      throw FormatException('The edits have no "$name".');
    }
    return PreparationEdits(
      // Its strokes are in the overlay, and the input is journaled.
      recipe: recipe.withPaint(null),
      settings: _settingsOf(edits),
      overlay: overlay,
      motion: motion,
      still: fileOf(still),
      directory: directory,
    );
  }

  /// What was chosen for the output of [item] as it was edited; null when it is
  /// not edited or that cannot be read.
  static ExportSettings? settingsOf(model.AttachItem item) {
    final edits = item.edits;
    if (edits == null) return null;
    try {
      return _settingsOf(edits);
    } on FormatException {
      return null;
    }
  }

  static ExportSettings _settingsOf(model.ItemEdits edits) =>
      switch (edits.settings) {
        final settings? => _settings.decode(_mapOf(settings, 'settings')),
        null => const ExportSettings(),
      };

  static EditMotion? _motionOf(model.ItemEdits edits) => switch (edits.motion) {
    final motion? => _motion.decode(_mapOf(motion, 'motion')),
    null => null,
  };

  static Map<String, Object?> _mapOf(Uint8List bytes, String field) =>
      switch (jsonDecode(utf8.decode(bytes))) {
        final Map<String, Object?> map => map,
        _ => throw FormatException('The "$field" is no object.'),
      };

  static RecipeAssetId? _overlayOf(model.ItemEdits edits) =>
      switch (edits.overlay) {
        final file? => RecipeAssetId(file.name),
        null => null,
      };

  /// The file a derived output's [key] names; null for none, or for a key
  /// that is not an edited picture's.
  static RecipeAssetId? fileOf(String? key) =>
      switch (key == null ? null : MediaKey.tryParse(key)) {
        final parsed? => EditedKeys.read(parsed),
        null => null,
      };
}
