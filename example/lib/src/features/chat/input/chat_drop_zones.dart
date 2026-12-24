import 'package:attach_sheet/attach_sheet.dart';
import 'package:chat_capabilities/chat_capabilities.dart';

/// Which drop zones the chat offers now: by what the user may send, and by
/// what is open or edited.
abstract final class ChatDropZones {
  // What the confirm box sends; a voice or a round video is never dropped.
  static const Set<MediaKind> _sent = {
    MediaKind.photo,
    MediaKind.video,
    MediaKind.animation,
    MediaKind.file,
    MediaKind.audio,
  };

  /// The zones of [family] for a chat of these [capabilities].
  ///
  /// None where the user may not write or may send no file at all; one kind
  /// denied is told by the box, item by item. While a message is edited
  /// ([isEditing]) the cards are the chat's, but for a folder.
  static DropZonePolicy of(
    AttachSheetPolicy family, {
    required ChatCapabilities capabilities,
    required bool isEditing,
    required bool isBoxOpen,
  }) {
    if (!capabilities.writeAccess.canWrite) return const DropZonePolicy.none();
    // A box is a route over the chat, so on the desktop no drag gets here
    // while one is open; a browser tells its drags to the page.
    if (isBoxOpen) return family.boxDropZones(sendsMedia: true);
    if (isEditing) return DropZonePolicy.edit(family.dropZones);
    final allowed = capabilities.sending.media.allowed;
    return _sent.any(allowed.contains)
        ? family.dropZones
        : const DropZonePolicy.none();
  }
}
