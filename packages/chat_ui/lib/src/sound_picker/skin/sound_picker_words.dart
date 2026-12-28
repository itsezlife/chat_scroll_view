import 'package:chat_ui/src/sound_picker/sound_picker_events.dart';
import 'package:chrome_foundation/chrome_foundation.dart';
import 'package:content_model/content_model.dart';

/// What a [SoundPickerNotice] says, in the words of a [SoundPickerStrings].
abstract final class SoundPickerWords {
  /// The words of [notice].
  static String of(SoundPickerStrings strings, SoundPickerNotice notice) =>
      switch (notice) {
        SoundPickerNotice$Refused(:final reason, :final rules) => ofRefusal(
          strings,
          reason,
          rules,
        ),
        SoundPickerNotice$AddFailed() => strings.addFailed,
        SoundPickerNotice$RemoveFailed() => strings.removeFailed,
      };

  /// Why a file cannot be a tone by [rules].
  static String ofRefusal(
    SoundPickerStrings strings,
    ToneRefusal reason,
    ToneRules rules,
  ) => switch (reason) {
    ToneRefusal.wrongType => strings.wrongType,
    ToneRefusal.tooLarge => strings.tooLarge(rules.maxBytes),
    ToneRefusal.tooLong => strings.tooLong(rules.maxLength),
    ToneRefusal.tooMany => strings.tooMany(rules.maxCount ?? 0),
  };
}
