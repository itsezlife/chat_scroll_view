import 'package:chat_scroll_view_example/src/common/l10n/generated/app_localizations.dart';

/// What the app has a place for but does not do yet: tried, it says so.
enum NotBuilt {
  /// Forwarding messages.
  forward,

  /// Replying to a message.
  reply,

  /// Pinning a message.
  pin,

  /// Deleting a message from the media viewer.
  delete,

  /// Reacting to a message.
  react,

  /// Sharing a picture or a video.
  share,

  /// Copying an image.
  copyImage,

  /// Recording a voice message.
  voice,

  /// Opening the Downloads folder.
  downloads,

  /// Opening a linked page over the chat.
  pageInPlace,

  /// Sending pasted media.
  pastedMedia,

  /// Playing an emoji's effect on the other side.
  emojiEffect;

  /// The notice in [l10n]'s language.
  String text(AppLocalizations l10n) => l10n.notBuilt(name);
}
