import 'package:chat_composer/chat_composer.dart';
import 'package:chat_scroll_view_example/src/feature/media_editor/model/edit_picture_tokens.dart';
import 'package:chrome_foundation/chrome_foundation.dart' show MediaSpoilerVeil;
import 'package:content_assets/content_assets.dart';
import 'package:content_model/content_model.dart';
import 'package:flutter/widgets.dart';
import 'package:message_media/message_media.dart' show ContentSpoilerClock;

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
          ? (context) => MediaSpoilerVeil(
              clock: ContentSpoilerClock.of(context),
              seed: item.id.hashCode,
              look: EditPictureTokens.spoiler,
              child: picture(context),
            )
          : null,
    );
  }
}
