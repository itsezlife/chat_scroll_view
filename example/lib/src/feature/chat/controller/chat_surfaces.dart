import 'package:bulletins/bulletins.dart' show BulletinController;
import 'package:chat_capabilities/chat_capabilities.dart' show ChatCapabilities;
import 'package:chat_composer/chat_composer.dart' show DraftOptionsPreview;
import 'package:chat_scroll_view/chat_scroll_view.dart'
    show ChatMessageMenuResult, ChatRowPresence, ChatSelectionPolicy;
import 'package:chat_scroll_view_example/src/common/l10n/generated/app_localizations.dart';
import 'package:chat_scroll_view_example/src/common/model/chat_id.dart';
import 'package:chat_scroll_view_example/src/feature/chat/model/chat_viewer_stage.dart';
import 'package:chat_scroll_view_example/src/feature/composer/controller/attach_surfaces.dart';
import 'package:chat_scroll_view_example/src/feature/diagnostics/model/journal_view.dart'
    show JournalFilter;
import 'package:chat_scroll_view_example/src/feature/media_save/controller/chat_save_feedback.dart'
    show ChatSaveProgress;
import 'package:chat_scroll_view_example/src/feature/message/model/message_body_context.dart';
import 'package:chat_scroll_view_example/src/feature/message/model/message_delivery.dart'
    show DeliveryGlyph;
import 'package:chat_scroll_view_example/src/feature/message_menu/model/message_menu_offer.dart';
import 'package:chat_scroll_view_example/src/feature/message_menu/model/message_menu_reactions.dart';
import 'package:chat_scroll_view_example/src/feature/outbox/model/lost_source.dart';
import 'package:chat_ui/chat_ui.dart'
    show
        ChatMediaViewerContext,
        ViewOnceController,
        ViewOncePictureRow,
        ViewOnceRefusal,
        ViewOnceRequest,
        ViewOnceStyle;
import 'package:chrome_foundation/chrome_foundation.dart' show PackSheetStrings;
import 'package:content_model/content_model.dart'
    show
        ContentDescriptor,
        ContentKey,
        MediaItem,
        MediaItemId,
        PackId,
        PackKind,
        PackSource,
        PastedMedia,
        SemanticKind,
        TranscribedLanguage;
import 'package:flutter/foundation.dart'
    show ValueChanged, ValueGetter, VoidCallback;
import 'package:flutter/widgets.dart' show BuildContext, Widget;
import 'package:listen/listen.dart' as listen;
import 'package:message_media/message_media.dart' show MediaViewerRequest;
import 'package:mpx_transfer/mpx_transfer.dart' show SourceBytes;
import 'package:panel_pages/panel_pages.dart' show PackEditRequest;

/// What an open chat asks its screen to put in front of the user: questions,
/// sheets, pages and dialogs, and the words of the language on now.
///
/// The session decides that something is shown and what follows the answer;
/// how it looks and where it is mounted is the screen's. Once the chat has
/// left the screen every question is answered as declined and nothing is
/// shown.
abstract interface class ChatSurfaces {
  /// The app's texts. Read for each use: the language may change while the
  /// chat is open.
  AppLocalizations get l10n;

  /// The words of a pack's edits; null once the chat has left the screen.
  PackSheetStrings? get packStrings;

  /// Shows the menu [offer] offers of a message over [context]; completes
  /// with what the user chose, null when it closed without a choice. [row]
  /// closes it when the message leaves or moves; a lone pack of the offer is
  /// titled from [packs], and [reactions] draws the reaction strip and who
  /// reacted.
  Future<ChatMessageMenuResult?> openMessageMenu(
    BuildContext context,
    MessageMenuOffer offer, {
    required ChatSelectionPolicy selectionPolicy,
    required ChatRowPresence row,
    PackSource? packs,
    MessageMenuReactions? reactions,
  });

  /// Asks for the address of a link in the field at [field], starting with
  /// [currentUrl], the one it has; null when the user gave none.
  Future<String?> askForLink(BuildContext field, String? currentUrl);

  /// The draft of [chatId] as [preview] has it now, drawn as the chat draws a
  /// message of [sender], over its [bodies].
  Widget draftBubble(
    DraftOptionsPreview preview, {
    required MessageBodyContext bodies,
    required String sender,
    required ChatId chatId,
  });

  /// Asks before the recent content of [kind] is cleared.
  Future<bool> confirmClearRecents(SemanticKind kind);

  /// Asks before [requests] take packs away.
  Future<bool> confirmPackRemoval(List<PackEditRequest> requests);

  /// Asks before [media], pasted into the composer, is sent.
  Future<bool> confirmPastedMedia(List<PastedMedia> media);

  /// Shows the sheet of [pack], which holds [kind]; completes once it closed.
  /// [onPick] null keeps its items from being picked. An edit the sheet
  /// closes with is told by [bulletins], the chat's.
  Future<void> openPack(
    PackId pack, {
    required BulletinController bulletins,
    required PackKind kind,
    required ValueChanged<ContentDescriptor>? onPick,
    required ValueChanged<ContentDescriptor> onCopy,
    ContentKey? previewEmoji,
  });

  /// Shows one emoji sheet of all [packs]; completes once it closed. An edit
  /// it closes with is told by [bulletins], the chat's.
  Future<void> openEmojiPacks(
    List<PackId> packs, {
    required BulletinController bulletins,
    required ValueChanged<ContentDescriptor> onPick,
    required ValueChanged<ContentDescriptor> onCopy,
  });

  /// Shows what a long press on a link offers.
  void openLinkActions({
    required String title,
    required String url,
    required VoidCallback onOpen,
    required ValueChanged<String> onCopied,
  });

  /// Opens the media viewer from the tapped cell at [cell] on [request], an
  /// item of [items]; [chat] describes the chat to it, over the stage of the
  /// list the cell is in (null outside one).
  /// Completes once it closed.
  Future<void> openViewer(
    BuildContext cell,
    MediaViewerRequest request,
    List<MediaItem> items, {
    required ChatMediaViewerContext Function(ChatViewerStage? stage) chat,
  });

  /// Opens the viewer of a photo or a video opened once from the tapped cell at
  /// [cell]: [request] is the tap, [item] what [once] opens, [row] what
  /// the cell draws over the picture. [onRefused] hears
  /// why it did not. Completes once it closed.
  Future<void> openOnce(
    BuildContext cell,
    MediaViewerRequest request,
    ViewOnceRequest item, {
    required ViewOnceController once,
    required ViewOnceStyle style,
    required ValueGetter<ViewOncePictureRow?>? row,
    required ValueChanged<ViewOnceRefusal> onRefused,
    required ChatMediaViewerContext Function(ChatViewerStage? stage) chat,
  });

  /// Shows [progress] of a save; the answer closes it.
  VoidCallback showSaveProgress(ChatSaveProgress progress);

  /// Asks for the file of [item] again, whose upload source was [lost].
  Future<SourceBytes?> askForLostSource(MediaItemId item, LostSource lost);

  /// What attaching shows of the app's own.
  AttachSurfaces get attach;

  /// Runs [open], which opens something over the chat, with the context the
  /// chat stands at; null once the chat has left the screen.
  Future<T?> overChat<T>(Future<T?> Function(BuildContext context) open);

  /// Lets the user make a sticker; null when they made none.
  Future<ContentKey?> createSticker();

  /// Opens the Logs screen on the events [filter] keeps, [capabilities] at
  /// its top.
  void openLogs(
    JournalFilter filter, {
    required listen.ValueListenable<ChatCapabilities> capabilities,
  });

  /// Opens the settings of speech turned into text, at [language] where its
  /// model is the one that is missing; completes once they closed.
  Future<void> openSpeechSettings(TranscribedLanguage? language);

  /// Speaks where a send stands to assistive technology.
  void announce(DeliveryGlyph delivery);
}
