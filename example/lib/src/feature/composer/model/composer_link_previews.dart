import 'package:chat_composer/chat_composer.dart';
import 'package:chat_scroll_view_example/src/feature/composer/data/address_link_preview_resolver.dart';
import 'package:content_model/content_model.dart' show LinkPreviewResolver;
import 'package:flutter/foundation.dart' show immutable;
import 'package:message_media/message_media.dart' show MessageMediaPolicy;

/// How a composer previews the link in its text, and the options of the
/// draft its strip opens.
@immutable
final class ComposerLinkPreviews {
  /// Previews looked up through [resolver] (the address alone by default).
  const ComposerLinkPreviews({
    this.resolver = const AddressLinkPreviewResolver(),
    this.dismissal,
    this.onOpen,
    this.optionsPolicy,
    this.optionsBubble,
    this.mediaPolicy,
    this.optionsClock = ComposerClock.system,
  });

  /// Looks a link up.
  final LinkPreviewResolver resolver;

  /// How a dismissed preview stays away; the platform's when null.
  final LinkPreviewDismissalPolicy? dismissal;

  /// Takes a tap on the strip, with the strip's global rect; null opens the
  /// draft options.
  final ComposerLinkPreviewOpen? onOpen;

  /// The draft options' form; the platform's when null.
  final DraftOptionsPolicy? optionsPolicy;

  /// Draws the live preview of the draft in its options.
  final DraftOptionsBubbleBuilder? optionsBubble;

  /// Whose size rule the options' size row follows; the platform's when
  /// null.
  final MessageMediaPolicy? mediaPolicy;

  /// The time the options' guards read.
  final ComposerClock optionsClock;
}
