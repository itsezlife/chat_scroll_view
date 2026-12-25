import 'dart:async';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:attach_model/attach_model.dart' show EditFile;
import 'package:chat_scroll_view_example/src/common/l10n/l10n_context.dart';
import 'package:chat_scroll_view_example/src/feature/media_editor/controller/editor_content.dart';
import 'package:chat_scroll_view_example/src/feature/media_editor/controller/editor_surfaces.dart';
import 'package:chat_scroll_view_example/src/feature/media_editor/data/created_stickers.dart';
import 'package:chat_scroll_view_example/src/feature/media_editor/data/kept_edits.dart';
import 'package:chat_scroll_view_example/src/feature/media_editor/data/kept_picture_image.dart';
import 'package:chat_scroll_view_example/src/feature/media_editor/model/app_editor_skin.dart';
import 'package:chat_scroll_view_example/src/feature/media_editor/model/editor_dependencies.dart';
import 'package:chrome_foundation/chrome_foundation.dart' show ChromeAlert;
import 'package:content_assets/content_assets.dart';
import 'package:content_model/content_model.dart';
import 'package:flutter/widgets.dart';
import 'package:mpx_capture/mpx_capture.dart' show PlatformPixelEncoder;
import 'package:mpx_core/mpx_core.dart';
import 'package:mpx_editor/mpx_editor.dart';
import 'package:mpx_library/mpx_library.dart';
import 'package:mpx_segmentation/mpx_segmentation.dart';
import 'package:mpx_video_decoder/mpx_video_decoder.dart'
    show SoftwareAnimationEncoder;

/// The pictures the user makes for the app itself in the media editor: the
/// profile picture, the wallpaper and stickers. Each starts with a photo
/// picked from the device and ends as a file the app keeps ([KeptEdits]).
///
/// One edit at a time: what is asked for while another is under way does
/// nothing. A failure is told in an alert over whatever is on top.
final class AppPictures {
  /// The pictures of the app's dependencies, picked through [intake], written by
  /// [encoder]. [segmenter] finds what a tap cuts out of a photo; without
  /// one the system's own models do. [animationEncoder] writes a sticker that
  /// moves, made with the first sticker; without one here it is a still.
  AppPictures(
    this._dependencies, {
    Future<FileIntake> Function() intake = PlatformIntake.fileIntake,
    PixelEncoder encoder = const PlatformPixelEncoder(),
    AnimationEncoder Function() animationEncoder = SoftwareAnimationEncoder.new,
    SubjectSegmenter? segmenter,
  }) : _openIntake = intake,
       _encoder = encoder,
       _openAnimationEncoder = animationEncoder,
       _segmenter = segmenter;

  /// The longest side of a wallpaper, however large the display.
  static const int wallpaperMaxSide = 3200;

  final EditorDependencies _dependencies;
  final Future<FileIntake> Function() _openIntake;
  final PixelEncoder _encoder;
  final AnimationEncoder Function() _openAnimationEncoder;
  final SubjectSegmenter? _segmenter;

  late final AnimationEncoder _$animationEncoder = _openAnimationEncoder();
  late final Future<FileIntake> _$intake = _openIntake();
  PlatformSubjectSegmenter? _$system;
  bool _isBusy = false;

  /// What the editor takes from the app.
  EditorDependencies get editor => _dependencies;

  /// What is kept, as it is now.
  KeptEdits get kept => _dependencies.kept;

  /// The image of [picture].
  ImageProvider imageOf(KeptPicture picture) =>
      KeptPictureImage(_dependencies.edits.files.directory, picture.file);

  /// Makes a photo the user picks their profile picture, with the whole
  /// editor or, when [cropOnly], with the crop alone. The editor's own
  /// surfaces are [surfaces].
  Future<void> changeAvatar(
    BuildContext context, {
    required EditorSurfaces surfaces,
    bool cropOnly = false,
  }) => _edit(
    context,
    cropOnly ? EditScenario.avatarCropOnly : EditScenario.avatar,
    (picture) => kept.update((record) => record.withAvatar(picture)),
    surfaces: surfaces,
  );

  /// Takes the profile picture away.
  Future<void> removeAvatar(BuildContext context) =>
      _take(context, (record) => record.withAvatar(null));

  /// Puts a photo the user picks behind the chats.
  Future<void> changeWallpaper(
    BuildContext context, {
    required EditorSurfaces surfaces,
  }) {
    final display = View.of(context).display.size;
    return _edit(
      context,
      EditScenario.wallpaper.copyWith(
        output: OutputSpec(
          maxSide: display.isEmpty
              ? wallpaperMaxSide
              : math.min(display.longestSide.round(), wallpaperMaxSide),
        ),
      ),
      (picture) async {
        final color = await _averageOf(picture.file);
        await kept.update(
          (record) => record.withWallpaper(
            KeptPicture(
              file: picture.file,
              width: picture.width,
              height: picture.height,
              color: color,
            ),
          ),
        );
      },
      surfaces: surfaces,
    );
  }

  /// Gives the chats the app's own wallpaper again.
  Future<void> resetWallpaper(BuildContext context) =>
      _take(context, (record) => record.withWallpaper(null));

  /// Makes a sticker from a photo the user picks and answers its key; null
  /// when none was made.
  ///
  /// The user cuts an object out with a tap where the system finds one, and
  /// by hand everywhere.
  Future<ContentKey?> createSticker(
    BuildContext context, {
    required EditorSurfaces surfaces,
  }) async {
    ContentKey? made;
    await _edit(
      context,
      EditScenario.sticker,
      (picture) async {
        await kept.update((record) => record.withSticker(picture));
        final descriptor = CreatedStickers.descriptorOf(picture);
        _dependencies.panel.emoji.assets.media.know(
          descriptor.mediaDescriptor!,
        );
        made = descriptor.key;
      },
      surfaces: surfaces,
      animationEncoder: () => _$animationEncoder,
      segmenter: () => _segmenter ?? (_$system ??= PlatformSubjectSegmenter()),
      policy: (preset) =>
          preset.copyWith(turnedOn: {...preset.turnedOn, EditTool.cutout}),
    );
    return made;
  }

  /// Frees what finds the objects.
  void dispose() => _$system?.dispose();

  Future<void> _edit(
    BuildContext context,
    EditScenario scenario,
    Future<void> Function(KeptPicture picture) keep, {
    required EditorSurfaces surfaces,
    AnimationEncoder Function()? animationEncoder,
    SubjectSegmenter Function()? segmenter,
    EditPolicy Function(EditPolicy preset)? policy,
  }) => _once(() async {
    final edits = _dependencies.edits;
    if (!edits.isAvailable) {
      return _tell(
        context,
        context.l10n.editorUnavailableTitle,
        context.l10n.editorUnavailableMessage,
      );
    }
    final intake = await _$intake;
    final picked = await intake.pickFiles(
      filter: IntakeFilter.images,
      multiple: false,
    );
    if (picked.isEmpty || !context.mounted) return;
    final source = switch (picked.first.source) {
      IntakeSource$Path(:final path) => EditSource.file(path),
      IntakeSource$Blob() => null,
    };
    if (source == null)
      return _tell(context, context.l10n.editorOpenFailedPhoto);

    final content = EditorContent(
      dependencies: _dependencies,
      surfaces: surfaces,
      intake: intake,
    );
    final panel = surfaces.textEmoji();
    final files = edits.files.hold();
    MotionLoss? loss;
    try {
      final result = await MediaEditor.open(
        context,
        item: EditItem.photo(source),
        scenario: scenario,
        files: files,
        encoder: _encoder,
        animationEncoder: animationEncoder?.call(),
        slots: EditSlots(
          pickEntity: content.pick,
          textPanel: panel,
          confirmDiscard: AppEditorSkin.confirmDiscard,
          segmenter: segmenter?.call(),
        ),
        entityPicture: content.picture,
        memory: edits.memory,
        policy: policy,
        skin: AppEditorSkin.of(context),
      );
      if (result case EditResult(
        stillFile: final file?,
        still: RenderedStill(:final size),
      )) {
        await keep(
          KeptPicture(
            file: EditFile(file.value),
            width: size.width,
            height: size.height,
            animation: switch ((result.kind, result.animationFile)) {
              (EditResultKind.animation, final moving?) => EditFile(
                moving.value,
              ),
              _ => null,
            },
          ),
        );
        loss = result.motionLoss;
      }
    } finally {
      panel.dispose();
      content.dispose();
      // The files beside the picture go: it is not opened again.
      await files.dispose();
    }
    // Over the page that asked: the editor is closed.
    if (loss != null && context.mounted) {
      await _tell(context, AppEditorSkin.motionLost(loss, context.l10n));
    }
  }, context);

  Future<void> _take(
    BuildContext context,
    KeptEditsRecord Function(KeptEditsRecord record) change,
  ) => _once(() => kept.update(change), context);

  Future<void> _once(Future<void> Function() work, BuildContext context) async {
    if (_isBusy) return;
    _isBusy = true;
    try {
      await work();
    } on Object catch (error, stackTrace) {
      FlutterError.reportError(
        FlutterErrorDetails(
          exception: error,
          stack: stackTrace,
          library: 'chat_scroll_view_example',
          context: ErrorDescription('while making a picture for the app'),
        ),
      );
      if (context.mounted) {
        await _tell(context, context.l10n.editorNotKept);
      }
    } finally {
      _isBusy = false;
    }
  }

  static Future<void> _tell(
    BuildContext context,
    String title, [
    String? message,
  ]) => ChromeAlert.open<void>(
    context,
    barrierLabel: context.l10n.editorColourClose,
    builder: (context) => ChromeAlert(
      title: title,
      message: message,
      cancel: context.l10n.editorColourClose,
      onAnswer: (_) => Navigator.of(context).pop(),
    ),
  );

  // The mean of the picture read very small.
  Future<Color> _averageOf(EditFile file) async {
    final codec = await ui.instantiateImageCodec(
      await KeptPictureImage.bytesOf(_dependencies.edits.files.directory, file),
      targetWidth: 16,
      targetHeight: 16,
    );
    try {
      final image = (await codec.getNextFrame()).image;
      final rgba = (await image.toByteData())!;
      image.dispose();
      int mean(int channel) {
        var sum = 0;
        for (var at = channel; at < rgba.lengthInBytes; at += 4) {
          sum += rgba.getUint8(at);
        }
        return (sum / (rgba.lengthInBytes / 4)).round();
      }

      return Color.fromARGB(0xFF, mean(0), mean(1), mean(2));
    } finally {
      codec.dispose();
    }
  }
}
