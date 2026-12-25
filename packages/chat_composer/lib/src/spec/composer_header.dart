import 'package:chat_composer/src/view/composer_edit_bar_style.dart';
import 'package:chrome_foundation/chrome_foundation.dart';
import 'package:content_model/content_model.dart' show LinkPreview;
import 'package:flutter/widgets.dart';

/// What sits above the field: a reply, an edit, a forward, a link preview or
/// a host-built suggestion.
///
/// The header is one of the composer's three slots. It is data the host puts
/// in a [ComposerSpec]; the composer reveals and hides the strip with the
/// `headerReveal` motion role and draws the stock variants. Titles that are
/// language ("Reply to Ada", "Editing message") come from
/// `ChromeStrings.composer`, not from the host's pre-formatted text.
///
/// A host that can have several headers at once (replying while a link
/// preview is open) passes the candidates to [prioritised].
sealed class ComposerHeader {
  const ComposerHeader({this.onDismiss});

  /// A reply to the person called [name]; [preview] is a short quote of the
  /// message.
  const factory ComposerHeader.reply({
    required String name,
    required String preview,
    VoidCallback? onDismiss,
  }) = ComposerHeader$Reply;

  /// Editing a message whose current text is summarised by [preview].
  ///
  /// What else the message lets the user change stands on the strip: with
  /// [actions] (its picture edited, its media replaced) their buttons take the
  /// place of the two lines, and with [onOpen] a tap on the lines does the one
  /// thing [preview] then says. The buttons, the lines and the dismiss control
  /// take one tap per `ComposerHeaderStrip.tapGuard` between them. [timeLeft],
  /// where given, counts down at the strip's end.
  ///
  /// With a [style] the strip is a bar: [media], the message's picture, stands
  /// before the lines and is pressed apart from them, and [onMenu] opens the
  /// host's menu on a secondary click anywhere on the bar. Without a [style]
  /// both are ignored.
  const factory ComposerHeader.edit({
    required String preview,
    VoidCallback? onDismiss,
    VoidCallback? onOpen,
    List<ComposerHeaderAction> actions,
    Duration? timeLeft,
    ComposerEditBarStyle? style,
    ComposerEditMedia? media,
    ComposerEditMenu? onMenu,
  }) = ComposerHeader$Edit;

  /// Forwarding messages: [title] says what, [preview] summarises them.
  const factory ComposerHeader.forward({
    required String title,
    required String preview,
    ChromeIconId icon,
    VoidCallback? onDismiss,
  }) = ComposerHeader$Forward;

  /// A preview of the link [url] in the field: [page] once the host's
  /// resolver has it, null while it is pending.
  ///
  /// The strip draws the page compactly (site name, title, a small
  /// thumbnail from [thumbnail]); a tap on it calls [onOpen] with the
  /// strip's global rect, the origin of a spring into the host's options.
  /// The open action and the dismiss control take one tap per
  /// `ComposerHeaderStrip.tapGuard`. [onHover] hears a mouse coming onto
  /// the strip and leaving it, for options that open by hover.
  const factory ComposerHeader.linkPreview({
    required Uri url,
    LinkPreview? page,
    ComposerLinkPreviewThumbnail? thumbnail,
    ComposerLinkPreviewOpen? onOpen,
    ComposerLinkPreviewHover? onHover,
    ChromeIconId icon,
    VoidCallback? onDismiss,
  }) = ComposerHeader$LinkPreview;

  /// Host-built content in the strip, such as a suggestion bar. The builder's
  /// widget gets the strip's full width and [ComposerMetrics.headerHeight].
  const factory ComposerHeader.suggestion({
    required WidgetBuilder builder,
    VoidCallback? onDismiss,
  }) = ComposerHeader$Suggestion;

  /// A chip for something attached to the message, such as the screen the
  /// user is looking at: [title] says what, [removeLabel] names the trailing
  /// action (both in the host's language) and [onRemove] is the host's answer
  /// to a tap on it, which clears the header from the next spec.
  ///
  /// There is no [onDismiss] control and no Escape dismissal: the labelled
  /// remove action is the only way out. It has the lowest priority, so a
  /// reply, edit or any other header takes the single strip over it.
  const factory ComposerHeader.attachment({
    required String title,
    required String removeLabel,
    required VoidCallback onRemove,
    ChromeIconId icon,
  }) = ComposerHeader$Attachment;

  /// Called by the strip's dismiss control. Null shows no control.
  final VoidCallback? onDismiss;

  /// How strongly this header claims the strip when several compete; higher
  /// wins. Edit, then reply, forward, link preview, suggestion and attachment.
  int get priority;

  /// The candidate with the highest [priority], the first of equals, or null
  /// when there is none. Null candidates are skipped, so a host can pass
  /// `[edit, reply, preview]` with absent ones as null.
  static ComposerHeader? prioritised(Iterable<ComposerHeader?> candidates) {
    ComposerHeader? best;
    for (final candidate in candidates) {
      if (candidate == null) continue;
      if (best == null || candidate.priority > best.priority) best = candidate;
    }
    return best;
  }
}

/// A reply; see [ComposerHeader.reply].
final class ComposerHeader$Reply extends ComposerHeader {
  /// Creates a reply header.
  const ComposerHeader$Reply({
    required this.name,
    required this.preview,
    super.onDismiss,
  });

  /// Display name of the person replied to.
  final String name;

  /// Short quote of the replied-to message.
  final String preview;

  @override
  int get priority => 4;
}

/// A button on the strip of an edit; see [ComposerHeader.edit].
@immutable
final class ComposerHeaderAction {
  /// A button that says [label] beside [icon].
  const ComposerHeaderAction({
    required this.icon,
    required this.label,
    required this.onTap,
  });

  /// Its glyph.
  final ChromeIconId icon;

  /// What it says, in the host's language.
  final String label;

  /// What it does.
  final VoidCallback onTap;
}

/// Opens the menu of an edit's bar at [position], in global coordinates.
typedef ComposerEditMenu = void Function(Offset position);

/// The picture of the edited message on the bar; see [ComposerHeader.edit].
@immutable
final class ComposerEditMedia {
  /// A picture [builder] draws, under [veil].
  const ComposerEditMedia({
    required this.builder,
    required this.label,
    this.veil,
    this.onEdit,
  });

  /// Draws it, at the side the bar's style says.
  final WidgetBuilder builder;

  /// What hides it (a spoiler) until the pointer is over it.
  final WidgetBuilder? veil;

  /// What a press on it does, for assistive technology.
  final String label;

  /// Edits it. Null leaves a picture that is no button: a press on it is one on
  /// the bar.
  final VoidCallback? onEdit;
}

/// An edit; see [ComposerHeader.edit].
final class ComposerHeader$Edit extends ComposerHeader {
  /// Creates an edit header.
  const ComposerHeader$Edit({
    required this.preview,
    this.onOpen,
    this.actions = const [],
    this.timeLeft,
    this.style,
    this.media,
    this.onMenu,
    super.onDismiss,
  });

  /// Summary of the message being edited, or what [onOpen] does.
  final String preview;

  /// Called by a tap on the strip's lines; null makes them inert.
  final VoidCallback? onOpen;

  /// The buttons in place of the lines; none shows the lines.
  final List<ComposerHeaderAction> actions;

  /// How long the edit can still be saved; null shows nothing.
  final Duration? timeLeft;

  /// How the strip lies as a bar; null for the strip of buttons and lines.
  final ComposerEditBarStyle? style;

  /// The message's media on the bar.
  final ComposerEditMedia? media;

  /// Called by a secondary click on the bar.
  final ComposerEditMenu? onMenu;

  @override
  int get priority => 5;
}

/// A forward; see [ComposerHeader.forward].
final class ComposerHeader$Forward extends ComposerHeader {
  /// Creates a forward header.
  const ComposerHeader$Forward({
    required this.title,
    required this.preview,
    this.icon = const ChromeIconId('forward'),
    super.onDismiss,
  });

  /// What is being forwarded, already in the host's language.
  final String title;

  /// Summary of the forwarded messages.
  final String preview;

  /// Glyph of the strip. The stock registry has none for `forward`; a host
  /// registers a painter (unknown ids fall back to a neutral glyph).
  final ChromeIconId icon;

  @override
  int get priority => 3;
}

/// Builds the small thumbnail of a link preview strip for [page] at [size],
/// or returns null to show the strip's glyph instead.
typedef ComposerLinkPreviewThumbnail =
    Widget? Function(BuildContext context, LinkPreview page, Size size);

/// The host's answer to a tap on a link preview strip; [stripRect] is the
/// strip's rect in global coordinates.
typedef ComposerLinkPreviewOpen = void Function(Rect stripRect);

/// A mouse came onto a link preview strip ([stripRect] its rect in global
/// coordinates) or left it (null).
typedef ComposerLinkPreviewHover = void Function(Rect? stripRect);

/// A link preview; see [ComposerHeader.linkPreview].
final class ComposerHeader$LinkPreview extends ComposerHeader {
  /// Creates a link preview header.
  const ComposerHeader$LinkPreview({
    required this.url,
    this.page,
    this.thumbnail,
    this.onOpen,
    this.onHover,
    this.icon = const ChromeIconId('link'),
    super.onDismiss,
  });

  /// The URL the preview is for.
  final Uri url;

  /// The page, or null while the host's resolver is still looking.
  final LinkPreview? page;

  /// The host's thumbnail of the page's photo; null shows the glyph.
  final ComposerLinkPreviewThumbnail? thumbnail;

  /// Called by a tap on the strip; null makes the strip inert.
  final ComposerLinkPreviewOpen? onOpen;

  /// Called when a mouse or trackpad pointer comes onto the strip, with its
  /// rect, and with null when it leaves; a finger or a pen is not reported.
  /// Null reports nothing.
  final ComposerLinkPreviewHover? onHover;

  /// Glyph of the strip when there is no thumbnail. The stock registry has
  /// none for `link`; a host registers a painter.
  final ChromeIconId icon;

  /// The strip's first line: the page's site name, else its title, else the
  /// URL's host.
  String get title => switch (page) {
    LinkPreview(siteName: final name?) when name.isNotEmpty => name,
    LinkPreview(title: final title?) when title.isNotEmpty => title,
    _ => url.host.isEmpty ? url.toString() : url.host,
  };

  /// The strip's second line: the title under a site name, else the
  /// description, else the address. The address while pending.
  String get preview {
    if (page case final page?) {
      if (page case LinkPreview(
        siteName: final name?,
        title: final title?,
      ) when name.isNotEmpty && title.isNotEmpty) {
        return title;
      }
      final description = page.description.plain.trim();
      if (description.isNotEmpty) return description;
      if (page.displayUrl case final shown? when shown.isNotEmpty) return shown;
    }
    return url.toString();
  }

  @override
  int get priority => 2;
}

/// An attachment chip; see [ComposerHeader.attachment].
final class ComposerHeader$Attachment extends ComposerHeader {
  /// Creates an attachment header.
  const ComposerHeader$Attachment({
    required this.title,
    required this.removeLabel,
    required this.onRemove,
    this.icon = const ChromeIconId('attachment'),
  });

  /// What is attached, in the host's language.
  final String title;

  /// Label of the remove action, in the host's language.
  final String removeLabel;

  /// Called when the remove action is tapped.
  final VoidCallback onRemove;

  /// Glyph of the chip. The stock registry may have none for `attachment`; a
  /// host registers a painter.
  final ChromeIconId icon;

  @override
  int get priority => 0;
}

/// A host-built strip; see [ComposerHeader.suggestion].
final class ComposerHeader$Suggestion extends ComposerHeader {
  /// Creates a suggestion header.
  const ComposerHeader$Suggestion({required this.builder, super.onDismiss});

  /// Builds the strip's content.
  final WidgetBuilder builder;

  @override
  int get priority => 1;
}
