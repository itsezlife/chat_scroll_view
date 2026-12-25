import 'package:chat_scroll_view_example/src/feature/lab/controller/scroll_lab.dart';
import 'package:chat_scroll_view_example/src/feature/media_stack/model/playback_tuning.dart';
import 'package:flutter/foundation.dart';

/// The scroll lab's switches as the app's tuning.
final class PlaybackTuning$Lab implements PlaybackTuning {
  /// The switches of [ScrollLab].
  const PlaybackTuning$Lab();

  @override
  ValueListenable<int> get videoCap => ScrollLab.videoCap;

  @override
  ValueListenable<bool> get textures => ScrollLab.textures;

  @override
  ValueListenable<bool> get glass => ScrollLab.glass;

  @override
  ValueListenable<bool> get refraction => ScrollLab.liquid;

  @override
  ValueListenable<bool> get sheetSamplesGlass => ScrollLab.sheetSource;

  @override
  ValueListenable<bool> get previewBlur => ScrollLab.previewBlur;

  @override
  ValueListenable<bool> get plainText => ScrollLab.plainText;
}
