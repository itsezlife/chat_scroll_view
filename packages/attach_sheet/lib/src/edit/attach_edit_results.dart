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

/// Turns an editor's [EditResult] into the attach item's fields and back.
///
/// The recipe is kept as the editor encoded it, the export settings as the
/// UTF-8 of their JSON (`ExportSettingsCodec`), and the rendered photo by its
/// key (`EditedKeys`), which the asset pipeline draws and preparation reads.
abstract final class AttachEditResults {
  static const _settings = ExportSettingsCodec();
  static const _recipe = EditRecipeBytesCodec();

  /// The fields of [result].
  static AttachItemResult itemResultOf(EditResult result) {
    final file = result.stillFile;
    final key = file == null ? null : EditedKeys.keyOf(file).encoded;
    return (
      edits: model.ItemEdits(
        recipe: result.encoded,
        settings: utf8.encode(jsonEncode(_settings.encode(result.settings))),
        files: [for (final name in result.files) model.EditFile(name.value)],
      ),
      derived: model.DerivedOutput(
        localKey: key,
        // The quality alone was chosen: the picture is the source's.
        thumbnailKey: result.recipe.isEmpty ? null : key,
        dimensions: switch (result.still?.size) {
          final size? => model.AttachDimensions(size.width, size.height),
          null => null,
        },
      ),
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
        settings: switch (edits.settings) {
          final settings? => _settings.decode(
            jsonDecode(utf8.decode(settings)) as Map<String, Object?>,
          ),
          null => const ExportSettings(),
        },
        stillFile: fileOf(item.derived?.localKey),
      );
    } on FormatException {
      return null;
    }
  }

  /// The file a derived output's [key] names; null for none, or for a key
  /// that is not an edited picture's.
  static RecipeAssetId? fileOf(String? key) =>
      switch (key == null ? null : MediaKey.tryParse(key)) {
        final parsed? => EditedKeys.read(parsed),
        null => null,
      };
}
