import 'dart:ui' show ImageFilter;

import 'package:chat_composer/chat_composer.dart';
import 'package:chat_scroll_view_example/src/feature/composer/widget/chat_spoiler_dust.dart';
import 'package:chat_scroll_view_example/src/feature/media_editor/model/edit_picture_tokens.dart';
import 'package:content_assets/content_assets.dart';
import 'package:content_model/content_model.dart';
import 'package:flutter/widgets.dart';

/// The picture of an edited message on the composer's bar, drawn from the
/// app's asset cache; a hidden one under a small spoiler.
abstract final class ChatEditPicture {
  /// The picture of [item], [side] large, which [onEdit] edits as [label]
  /// says; null for a file without a picture and for what goes once it is opened.
  static ComposerEditMedia? of(
    MediaItem item, {
    required double side,
    required String label,
    VoidCallback? onEdit,
  }) {
    final hasPicture =
        item.kind != MediaItemKind.file || item.descriptor.thumbnail != null;
    if (!hasPicture || item.lifetime.isLimited) return null;
    Widget picture(BuildContext context) => ContentAssetView(
      content: item.descriptor.key,
      preset: ContentAssetPresets.messagePicture(
        size: Size.square(side),
        devicePixelRatio: MediaQuery.devicePixelRatioOf(context),
      ),
    );
    return ComposerEditMedia(
      label: label,
      onEdit: onEdit,
      builder: picture,
      veil: item.spoiler
          ? (context) => Stack(
              fit: StackFit.expand,
              children: [
                ImageFiltered(
                  imageFilter: ImageFilter.blur(
                    sigmaX: EditPictureTokens.spoiler.blurSigma,
                    sigmaY: EditPictureTokens.spoiler.blurSigma,
                    tileMode: TileMode.mirror,
                  ),
                  child: picture(context),
                ),
                ChatSpoilerDust(
                  look: EditPictureTokens.spoiler,
                  seed: item.id.hashCode,
                ),
              ],
            )
          : null,
    );
  }
}
