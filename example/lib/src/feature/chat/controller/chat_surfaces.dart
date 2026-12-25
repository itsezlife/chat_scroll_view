import 'package:bulletins/bulletins.dart' show BulletinController;
import 'package:chat_capabilities/chat_capabilities.dart' show ChatCapabilities;
import 'package:chat_scroll_view_example/src/common/l10n/generated/app_localizations.dart';
import 'package:chat_scroll_view_example/src/feature/chat/widget/chat_viewer_stage.dart'
    show ChatViewerStage;
import 'package:chat_scroll_view_example/src/feature/diagnostics/model/journal_view.dart'
    show JournalFilter;
import 'package:chat_scroll_view_example/src/feature/media_save/controller/chat_save_feedback.dart'
    show ChatSaveProgress;
import 'package:chat_scroll_view_example/src/feature/message/model/message_delivery.dart'
    show DeliveryGlyph;
import 'package:chat_ui/chat_ui.dart' show ChatMediaViewerContext;
import 'package:chrome_foundation/chrome_foundation.dart' show PackSheetStrings;
import 'package:content_model/content_model.dart'
    show
        ContentDescriptor,
        ContentKey,
        MediaItem,
        MediaItemId,
        PackId,
        PackKind,
        PastedMedia,
        SemanticKind;
import 'package:flutter/foundation.dart' show ValueChanged, VoidCallback;
import 'package:flutter/widgets.dart' show BuildContext;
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
  void openViewer(
    BuildContext cell,
    MediaViewerRequest request,
    List<MediaItem> items, {
    required ChatMediaViewerContext Function(ChatViewerStage? stage) chat,
  });

  /// Shows [progress] of a save; the answer closes it.
  VoidCallback showSaveProgress(ChatSaveProgress progress);

  /// Asks for the file of [item] again, whose upload source was lost.
  Future<SourceBytes?> askForLostSource(MediaItemId item);

  /// Opens the Logs screen on the events [filter] keeps, [capabilities] at
  /// its top.
  void openLogs(
    JournalFilter filter, {
    required listen.ValueListenable<ChatCapabilities> capabilities,
  });

  /// Speaks where a send stands to assistive technology.
  void announce(DeliveryGlyph delivery);
}
