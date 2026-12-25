import 'package:chat_capabilities/chat_capabilities.dart'
    show MessageEditPolicy;
import 'package:chat_scroll_view/chat_scroll_view.dart';
import 'package:chat_scroll_view_example/src/feature/message_menu/widget/message_menu_chrome.dart'
    show MessageMenuLook;
import 'package:chat_scroll_view_example/src/feature/message_menu/widget/message_menu_media.dart'
    show MediaMenuReach;
import 'package:chat_ui/chat_ui.dart' show StatusLineMotion;
import 'package:chrome_foundation/chrome_foundation.dart';
import 'package:content_model/content_model.dart'
    show ConnectionGrace, NotificationPolicy, PresencePolicy, SyncPolicy;
import 'package:flutter/foundation.dart';
import 'package:message_media/message_media.dart' show MediaItemAction;
import 'package:panel_shell/panel_shell.dart';

/// The platform family the demo host arranges its own chrome for: a phone's
/// ([AppPlatformPolicy$Mobile]) or a desktop's, the web included
/// ([AppPlatformPolicy$Desktop]).
///
/// The one place the host reads the platform for its chrome choices: the
/// bulletin colours, the pack sheet's arrangement and its questions, which
/// library edits a bulletin says, and the message menu's presentation and
/// chrome. The packages' own policies (bulletins, panel presentation, appear
/// motion, selection) pick their families themselves.
///
/// The message menu's chrome on a phone is the Android menu's on both
/// families ([messageMenuLook]); an iPhone gets no look of its own until a
/// native glass menu is built for it.
///
/// A browser is one family whatever its window or device: on a phone it
/// keeps these choices (a pack sheet stays a box, a bulletin the same toast,
/// the message menu a popup at the press). What a
/// phone's browser does change is decided where it is read: the panel takes
/// the keyboard's place in a handheld window (the panel presentation
/// policy), and a touched browser selects and opens the message menu as a
/// phone does (the selection policy).
@immutable
sealed class AppPlatformPolicy {
  const AppPlatformPolicy._();

  /// An Android phone.
  const factory AppPlatformPolicy.android() = AppPlatformPolicy$Mobile.android;

  /// An iPhone.
  const factory AppPlatformPolicy.iOS() = AppPlatformPolicy$Mobile.iOS;

  /// A desktop app.
  const factory AppPlatformPolicy.desktop() = AppPlatformPolicy$Desktop.app;

  /// A browser, on any operating system.
  const factory AppPlatformPolicy.web() = AppPlatformPolicy$Desktop.web;

  /// The family of [platform]; [isWeb] wins over it.
  factory AppPlatformPolicy.forPlatform(
    TargetPlatform platform, {
    required bool isWeb,
  }) {
    if (isWeb) return const AppPlatformPolicy.web();
    return switch (platform) {
      TargetPlatform.android => const AppPlatformPolicy.android(),
      TargetPlatform.iOS => const AppPlatformPolicy.iOS(),
      TargetPlatform.macOS ||
      TargetPlatform.windows ||
      TargetPlatform.linux ||
      TargetPlatform.fuchsia => const AppPlatformPolicy.desktop(),
    };
  }

  /// The family of the running app (read on each call, so a test's platform
  /// override reaches it).
  factory AppPlatformPolicy.current() =>
      AppPlatformPolicy.forPlatform(defaultTargetPlatform, isWeb: kIsWeb);

  /// The bulletin colours the app's theme scope supplies, or null for the
  /// group's default (the dark card).
  BulletinTokens? get bulletinTokens;

  /// How a pack sheet is arranged: a bottom sheet to touch or a centred box
  /// to point at.
  PanelArrangement get packSheetArrangement;

  /// Whether the app asks its questions (a pack's removal) in boxes on a box
  /// layer rather than in the platform's dialog.
  bool get asksInBoxes;

  /// Whether a pack's removal from a pack sheet asks first.
  bool get confirmsPackRemovals;

  /// Whether a library edit (a favourite, a recent, a saved GIF, a pack added
  /// or removed) is said in a bulletin, with Undo for a removal. Where it is
  /// not, the edit shows only in the lists and a removal is done at once.
  bool get saysLibraryEdits;

  /// Whether a full list replacing its oldest entry is said in a bulletin,
  /// even where [saysLibraryEdits] is false.
  bool get saysListReplacements;

  /// How the message menu is presented under the selection [policy]: as the
  /// policy has it in an app, and a popup at the press in a browser, which
  /// draws one even where a touch opens it.
  ChatMessageMenuPresentation messageMenuPresentationFor(
    ChatSelectionPolicy policy,
  ) => ChatMessageMenuPresentation.forPolicy(policy);

  /// Which media a message menu opened beside a message's media reaches.
  MediaMenuReach get mediaMenuReach;

  /// The per-item rows a message menu offers on a file (a document, a
  /// voice or audio file: any item that is not a picture), beside its save
  /// entry; each also needs the chat's protection to allow it and, where it
  /// says so, a file to act on.
  ///
  /// | Platform | Rows |
  /// | --- | --- |
  /// | Android | Share (the file on the device) |
  /// | iOS | none: a tap previews the file, and the preview's share button offers the other apps and Files |
  /// | Desktop | Show in Folder (once a save put the file somewhere), Copy File Name |
  /// | Web | none |
  Set<MediaItemAction> get fileRowActions;

  /// The press feedback of the platform.
  ChromeInkKind get inkKind;

  /// The chrome the message menu takes: the Android rows and glass on both
  /// phones (an iPhone takes the Android menu's look and motion until a
  /// native glass menu is built for it), the pointer menu's rows and card
  /// on a desktop and in a browser.
  MessageMenuLook get messageMenuLook;

  /// How long a connection status waits before the header tells it: 0.3 s
  /// on a phone; 1 s in a desktop app, never in its first 3 s and never
  /// "Updating"; 0.4 s in a browser, never in its first 2 s.
  ConnectionGrace get connectionGrace;

  /// How account sync runs: a phone pauses its live feed 5 s into the
  /// background and asks what it missed on return; a desktop app and a
  /// browser keep the feed while hidden.
  SyncPolicy get syncPolicy;

  /// Presence's timings: the platform's own preset (a browser always the
  /// web's, whatever its width).
  PresencePolicy get presencePolicy;

  /// What may be edited in a sent message: the platform's own preset (a
  /// browser always the web's, whatever its width or input).
  MessageEditPolicy get messageEditPolicy;

  /// Whether the up arrow in an empty message field edits the last message
  /// the user may edit: everywhere but on Android.
  bool get arrowUpEditsLast;

  /// How a chat header's subtitle changes (status, typing, the connection
  /// status): the words at once with the line's width easing on Android,
  /// a desktop and the web; a slide and fade on an iPhone.
  StatusLineMotion get statusLineMotion;

  /// Whether losing focus counts as leaving for presence: a desktop app
  /// and a browser go offline on blur, a phone on leaving the screen.
  bool get presenceBlurHides;

  /// The message notifications' rules: the platform's own preset (a
  /// browser always the web's, whatever its width or input).
  NotificationPolicy get notificationPolicy;
}

/// A phone: a pack sheet is a bottom sheet, removals are done behind Undo
/// and every library edit is said in a bulletin.
final class AppPlatformPolicy$Mobile extends AppPlatformPolicy {
  /// An Android phone.
  const AppPlatformPolicy$Mobile.android()
    : android = true,
      messageMenuLook = MessageMenuLook.android,
      super._();

  /// An iPhone; its message menu takes [messageMenuLook], the Android
  /// menu's unless a host names another.
  const AppPlatformPolicy$Mobile.iOS({
    this.messageMenuLook = MessageMenuLook.android,
  }) : android = false,
       super._();

  /// Whether this is Android (iOS otherwise).
  final bool android;

  @override
  final MessageMenuLook messageMenuLook;

  @override
  BulletinTokens? get bulletinTokens => null;

  @override
  PanelArrangement get packSheetArrangement => PanelArrangement.touch;

  @override
  bool get asksInBoxes => false;

  @override
  bool get confirmsPackRemovals => false;

  @override
  bool get saysLibraryEdits => true;

  @override
  bool get saysListReplacements => true;

  @override
  MediaMenuReach get mediaMenuReach =>
      android ? MediaMenuReach.wholeMessage : MediaMenuReach.firstItem;

  @override
  Set<MediaItemAction> get fileRowActions =>
      android ? const {MediaItemAction.share} : const {};

  @override
  ConnectionGrace get connectionGrace => ConnectionGrace.mobile;

  @override
  SyncPolicy get syncPolicy => SyncPolicy.mobile;

  @override
  PresencePolicy get presencePolicy =>
      android ? PresencePolicy.android : PresencePolicy.ios;

  @override
  MessageEditPolicy get messageEditPolicy =>
      android ? MessageEditPolicy.android : MessageEditPolicy.ios;

  @override
  bool get arrowUpEditsLast => !android;

  @override
  bool get presenceBlurHides => false;

  @override
  NotificationPolicy get notificationPolicy =>
      android ? NotificationPolicy.android : NotificationPolicy.ios;

  @override
  StatusLineMotion get statusLineMotion =>
      android ? StatusLineMotion.android : StatusLineMotion.ios;

  @override
  ChromeInkKind get inkKind =>
      android ? ChromeInkKind.ripple : ChromeInkKind.highlight;

  @override
  bool operator ==(Object other) =>
      other is AppPlatformPolicy$Mobile &&
      other.android == android &&
      other.messageMenuLook == messageMenuLook;

  @override
  int get hashCode =>
      Object.hash(AppPlatformPolicy$Mobile, android, messageMenuLook);
}

/// A desktop app or a browser: a pack sheet is a box on a box layer, the
/// bulletin is the desktop toast in its own colours, and library edits show
/// only in the lists. An app asks before it removes a pack; a browser
/// removes it at once and still says a full list's replacement.
final class AppPlatformPolicy$Desktop extends AppPlatformPolicy {
  /// A desktop app.
  const AppPlatformPolicy$Desktop.app() : web = false, super._();

  /// A browser.
  const AppPlatformPolicy$Desktop.web() : web = true, super._();

  /// Whether this is a browser.
  final bool web;

  @override
  BulletinTokens? get bulletinTokens => BulletinTokens.desktop;

  @override
  PanelArrangement get packSheetArrangement => PanelArrangement.pointer;

  @override
  bool get asksInBoxes => true;

  @override
  bool get confirmsPackRemovals => !web;

  @override
  bool get saysLibraryEdits => false;

  @override
  bool get saysListReplacements => web;

  @override
  ChatMessageMenuPresentation messageMenuPresentationFor(
    ChatSelectionPolicy policy,
  ) => web
      ? ChatMessageMenuPresentation.popup
      : super.messageMenuPresentationFor(policy);

  @override
  MediaMenuReach get mediaMenuReach => MediaMenuReach.pressedItemOnly;

  @override
  Set<MediaItemAction> get fileRowActions => web
      ? const {}
      : const {MediaItemAction.showInFolder, MediaItemAction.copyFileName};

  @override
  ChromeInkKind get inkKind => ChromeInkKind.pointer;

  @override
  MessageMenuLook get messageMenuLook => MessageMenuLook.desktop;

  @override
  ConnectionGrace get connectionGrace =>
      web ? ConnectionGrace.web : ConnectionGrace.desktop;

  @override
  SyncPolicy get syncPolicy => web ? SyncPolicy.web : SyncPolicy.desktop;

  @override
  PresencePolicy get presencePolicy =>
      web ? PresencePolicy.web : PresencePolicy.desktop;

  @override
  MessageEditPolicy get messageEditPolicy =>
      web ? MessageEditPolicy.web : MessageEditPolicy.desktop;

  @override
  bool get arrowUpEditsLast => true;

  @override
  bool get presenceBlurHides => true;

  @override
  NotificationPolicy get notificationPolicy =>
      web ? NotificationPolicy.web : NotificationPolicy.desktop;

  @override
  StatusLineMotion get statusLineMotion => StatusLineMotion.android;

  @override
  bool operator ==(Object other) =>
      other is AppPlatformPolicy$Desktop && other.web == web;

  @override
  int get hashCode => Object.hash(AppPlatformPolicy$Desktop, web);
}
