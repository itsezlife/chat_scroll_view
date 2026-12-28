import 'package:flutter/painting.dart' show FontWeight;
import 'package:mpx_core/mpx_core.dart' show TypefaceKey;
import 'package:mpx_editor/mpx_editor.dart';

/// The typefaces a text on a picture may have in the app: the editor's own,
/// with a handwriting that has Cyrillic letters. The system's has none on
/// Android and on iOS, and a text in Russian came out in the usual font.
abstract final class EditorTypefaces {
  /// The handwriting, shipped with the app (`assets/fonts/caveat`).
  static const String handFamily = 'Caveat';

  /// The set, in the order the choice shows them.
  static final EntityTypefaces all = EntityTypefaces({
    ...EntityTypefaces.system.all,
    const TypefaceKey('hand'): const EntityTypeface(
      families: [handFamily],
      weight: FontWeight.w700,
    ),
  });

  /// [preset] with these typefaces: what every editor of the app starts from
  /// (`EditPolicyScope`).
  static EditPolicy apply(EditPolicy preset) => preset.copyWith(
    entities: () =>
        (preset.entities ?? EntitiesPolicy.forEnvironment(preset.environment))
            .copyWith(typefaces: all),
  );
}
