import 'dart:async';
import 'dart:ui' as ui;

import 'package:chat_scroll_view_example/src/feature/initialization/model/dependencies.dart';
import 'package:chat_scroll_view_example/src/feature/media_editor/data/moving_content.dart';
import 'package:chat_scroll_view_example/src/feature/media_editor/widget/editor_content_popup.dart';
import 'package:chat_scroll_view_example/src/feature/media_editor/widget/editor_content_sheet.dart';
import 'package:chat_scroll_view_example/src/feature/outbox/platform/local_file.dart';
import 'package:chrome_foundation/chrome_foundation.dart' show ChromeAlert;
import 'package:content_assets/content_assets.dart';
import 'package:content_model/content_model.dart';
import 'package:flutter/foundation.dart';
import 'package:mpx_core/mpx_core.dart';
import 'package:mpx_editor/mpx_editor.dart';
import 'package:mpx_library/mpx_library.dart';
import 'package:panel_shell/panel_shell.dart' show ContentPicked;

/// The chat's stickers, emoji and photos in the media editor: what the user
/// lays over a picture ([pick], [paste]), and what is drawn there ([picture]).
///
/// A sticker or an emoji is kept in the edit by its content key, so it is
/// drawn from the app's own content whenever the edit is opened again.
///
/// One for each open of the editor, disposed after it.
final class EditorContent {
  /// The content of [dependencies]; a photo comes from [intake].
  EditorContent({required this.dependencies, required this.intake});

  /// The app's content.
  final Dependencies dependencies;

  /// The file picker.
  final FileIntake intake;

  late final MovingContent _moving = MovingContent(dependencies.movingContent);

  /// How long [picture] waits for content before the editor says that it is
  /// missing.
  static const Duration pictureWait = Duration(seconds: 15);

  // The box a sticker is laid out in: its content's own proportion inside a
  // square, as the chat draws it.
  static const double _square = 512;

  /// Asks for what [request] is for; null when the user chose none.
  Future<EntityPick?> pick(EditContentRequest request) =>
      switch (request.kind) {
        EditContentKind.sticker ||
        EditContentKind.emoji => _pickContent(request),
        EditContentKind.photo => _pickPhoto(request),
      };

  Future<EntityPick?> _pickContent(EditContentRequest request) async {
    final EditContentRequest(:context, :kind, :anchor) = request;
    final picked = await switch (anchor) {
      final anchor? when _isDesktop => EditorContentPopup.show(
        context,
        dependencies: dependencies,
        kind: kind,
        anchor: anchor,
      ),
      _ => EditorContentSheet.show(
        context,
        dependencies: dependencies,
        kind: kind,
      ),
    };
    return switch (picked) {
      ContentPicked(:final key, :final kind) => EntityPick.host(
        content: HostContentKey(key.encoded),
        size: SourceSize(_square, _square),
        hint: switch (kind) {
          SemanticKind.unicodeEmoji ||
          SemanticKind.customEmoji => HostContentHint.emoji,
          _ => HostContentHint.sticker,
        },
        animated: _mediaOf(key) != null,
      ),
      null => null,
    };
  }

  static bool get _isDesktop =>
      switch (EditEnvironment.forPlatform().platform) {
        EditPlatform.macOS || EditPlatform.desktop => true,
        EditPlatform.android || EditPlatform.iOS || EditPlatform.web => false,
      };

  /// The first picture on the clipboard, read as the send box reads it; null
  /// when it holds none.
  Future<EntityPick?> paste(EditPasteRequest request) async {
    final contents = await dependencies.clipboard.readWithMedia();
    for (final media in contents.media) {
      final photo = await _photoFrom(
        () async => switch (media) {
          PastedMedia$Bytes(:final bytes) => bytes,
          PastedMedia$File(:final path) => await $readLocalFile(path),
        },
        request.addPhoto,
      );
      if (photo != null) return photo;
    }
    return null;
  }

  // A photo that cannot be read is told over the editor, which is the
  // topmost surface, and offers another pick.
  Future<EntityPick?> _pickPhoto(EditContentRequest request) async {
    while (true) {
      final files = await intake.pickFiles(
        filter: IntakeFilter.images,
        multiple: false,
      );
      final file = files.firstOrNull;
      if (file == null) return null;
      final photo = switch (file.source) {
        IntakeSource$Path(:final path) => await _photoFrom(
          () => $readLocalFile(path),
          request.addPhoto,
        ),
        IntakeSource$Blob() => null,
      };
      if (photo != null) return photo;
      if (!request.context.mounted) return null;
      final picksAnother = await ChromeAlert.show(
        request.context,
        title: 'Не удалось открыть фото',
        confirm: 'Выбрать другое',
        cancel: 'Отмена',
        destructive: false,
      );
      if (picksAnother != true) return null;
    }
  }

  // Null for a file that is gone or no picture this device reads.
  static Future<EntityPick?> _photoFrom(
    Future<Uint8List> Function() read,
    RecipeAssetId Function(Uint8List bytes) addPhoto,
  ) async {
    try {
      final bytes = await read();
      final size = await _sizeOf(bytes);
      return EntityPick.photo(asset: addPhoto(bytes), size: size);
    } on Object {
      return null;
    }
  }

  static Future<SourceSize> _sizeOf(Uint8List bytes) async {
    final codec = await ui.instantiateImageCodec(bytes);
    try {
      final image = (await codec.getNextFrame()).image;
      final size = SourceSize(image.width.toDouble(), image.height.toDouble());
      image.dispose();
      return size;
    } finally {
      codec.dispose();
    }
  }

  // What is known of [key] when it is content that moves.
  MediaDescriptor? _mediaOf(ContentKey key) =>
      switch (dependencies.describe(key)?.mediaDescriptor) {
        final media? when MovingContent.moves(media.kind) => media,
        _ => null,
      };

  /// The picture of the content [key] names: a moving one where the content
  /// moves and this device can draw it, else its still ([EditorPictures]).
  Future<HostPicture?> picture(HostContentKey key, int maxSide) async {
    if (ContentKey.tryParse(key.value) case final content?) {
      if (_mediaOf(content) case final media?) {
        if (await _moving.open(media) case final moving?) return moving;
      }
    }
    return EditorPictures(dependencies).still(key, maxSide);
  }

  /// Ends what draws the moving pictures, once the editor gave them all back.
  void dispose() => _moving.dispose();
}

/// The pictures of the content an edit names: the stickers and emoji on it.
final class EditorPictures {
  /// The pictures of the app's content.
  const EditorPictures(this.dependencies);

  /// The app's content.
  final Dependencies dependencies;

  /// The first frame of the content [key] names, at most [maxSide] on a
  /// side; null when it is not known here or did not come in time.
  Future<HostPicture?> still(HostContentKey key, int maxSide) async {
    final image = switch (ContentKey.tryParse(key.value)) {
      ContentKey$Unicode(:final sequence) => await _glyph(sequence, maxSide),
      final key? => await _still(key, maxSide),
      null => null,
    };
    return image == null ? null : HostPicture.still(image);
  }

  // Drawn at the size asked for: a baked glyph is as small as the panel's.
  static Future<ui.Image> _glyph(String sequence, int side) {
    final extent = side.toDouble();
    // A colour glyph is wider than its font size: this one fills the square.
    final paragraph =
        (ui.ParagraphBuilder(
            ui.ParagraphStyle(
              textAlign: ui.TextAlign.center,
              fontSize: extent * 0.8,
            ),
          )..addText(sequence)).build()
          ..layout(ui.ParagraphConstraints(width: extent));
    return _draw(side, (canvas) {
      canvas.drawParagraph(
        paragraph,
        ui.Offset(0, (extent - paragraph.height) / 2),
      );
      paragraph.dispose();
    });
  }

  Future<ui.Image?> _still(ContentKey key, int side) async {
    final binding = dependencies.assets.attach(
      key,
      AssetSpec(
        pixelWidth: side,
        pixelHeight: side,
        variant: AssetVariant.firstFrame,
      ),
      const AssetProfile(rasterPreview: false),
    );
    try {
      if (!await _arrives(binding)) return null;
      return await _draw(
        side,
        (canvas) => binding.paintable.paint(
          canvas,
          ui.Rect.fromLTWH(0, 0, side.toDouble(), side.toDouble()),
          const AssetPaintContext(animate: false),
        ),
      );
    } finally {
      binding.detach();
    }
  }

  static Future<bool> _arrives(AssetBinding binding) async {
    bool isThere() => binding.readiness.isFinal;
    if (isThere()) return true;
    final arrived = Completer<bool>();
    void look() {
      if (isThere() && !arrived.isCompleted) arrived.complete(true);
    }

    final timer = Timer(EditorContent.pictureWait, () {
      if (!arrived.isCompleted) arrived.complete(false);
    });
    binding.addListener(look);
    try {
      return await arrived.future;
    } finally {
      timer.cancel();
      binding.removeListener(look);
    }
  }

  static Future<ui.Image> _draw(int side, void Function(ui.Canvas) paint) {
    final recorder = ui.PictureRecorder();
    paint(ui.Canvas(recorder));
    final picture = recorder.endRecording();
    return picture.toImage(side, side).whenComplete(picture.dispose);
  }
}
