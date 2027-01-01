import 'dart:async';

import 'package:bulletins/bulletins.dart' show BulletinController;
import 'package:chat_capabilities/chat_capabilities.dart' show ChatCapabilities;
import 'package:chat_composer/chat_composer.dart'
    show ComposerLinkPrompt, DraftOptionsPreview;
import 'package:chat_scroll_view/chat_scroll_view.dart'
    show ChatMessageMenuResult, ChatRowPresence, ChatSelectionPolicy;
import 'package:chat_scroll_view_example/src/common/l10n/generated/app_localizations.dart';
import 'package:chat_scroll_view_example/src/common/model/chat_id.dart';
import 'package:chat_scroll_view_example/src/common/router/app_navigator.dart';
import 'package:chat_scroll_view_example/src/feature/app/model/app_platform_policy.dart';
import 'package:chat_scroll_view_example/src/feature/chat/controller/chat_surfaces.dart';
import 'package:chat_scroll_view_example/src/feature/chat/model/chat_viewer_stage.dart';
import 'package:chat_scroll_view_example/src/feature/chat/widget/chat_viewer_stage_scope.dart';
import 'package:chat_scroll_view_example/src/feature/composer/controller/attach_surfaces.dart';
import 'package:chat_scroll_view_example/src/feature/composer/widget/attach_surfaces_screen.dart';
import 'package:chat_scroll_view_example/src/feature/composer/widget/chat_draft_preview_bubble.dart';
import 'package:chat_scroll_view_example/src/feature/composer/widget/link_url_dialog.dart';
import 'package:chat_scroll_view_example/src/feature/composer/widget/pasted_media_sheet.dart';
import 'package:chat_scroll_view_example/src/feature/diagnostics/data/diagnostics_journal.dart';
import 'package:chat_scroll_view_example/src/feature/diagnostics/model/journal_view.dart'
    show JournalFilter;
import 'package:chat_scroll_view_example/src/feature/diagnostics/widget/diagnostics_page.dart';
import 'package:chat_scroll_view_example/src/feature/media_editor/controller/app_pictures.dart';
import 'package:chat_scroll_view_example/src/feature/media_editor/model/editor_dependencies.dart';
import 'package:chat_scroll_view_example/src/feature/media_save/controller/chat_save_feedback.dart';
import 'package:chat_scroll_view_example/src/feature/media_save/widget/save_progress_dialog.dart';
import 'package:chat_scroll_view_example/src/feature/message/model/message_body_context.dart';
import 'package:chat_scroll_view_example/src/feature/message/model/message_delivery.dart';
import 'package:chat_scroll_view_example/src/feature/message/widget/link_actions_sheet.dart';
import 'package:chat_scroll_view_example/src/feature/message_menu/model/message_menu_offer.dart';
import 'package:chat_scroll_view_example/src/feature/message_menu/model/message_menu_reactions.dart';
import 'package:chat_scroll_view_example/src/feature/message_menu/widget/message_menu_chrome.dart';
import 'package:chat_scroll_view_example/src/feature/message_menu/widget/message_menu_presenter.dart';
import 'package:chat_scroll_view_example/src/feature/outbox/model/lost_source.dart';
import 'package:chat_scroll_view_example/src/feature/outbox/widget/source_lost_prompt.dart';
import 'package:chat_scroll_view_example/src/feature/packs/model/panel_content.dart';
import 'package:chat_scroll_view_example/src/feature/packs/widget/chat_confirm_box.dart';
import 'package:chat_scroll_view_example/src/feature/packs/widget/chat_pack_sheets.dart';
import 'package:chat_scroll_view_example/src/feature/speech/controller/app_speech.dart';
import 'package:chat_scroll_view_example/src/feature/speech/widget/speech_settings_page.dart';
import 'package:chat_ui/chat_ui.dart';
import 'package:chrome_foundation/chrome_foundation.dart';
import 'package:content_model/content_model.dart'
    show
        ContentDescriptor,
        ContentKey,
        MediaItem,
        MediaItemId,
        PackId,
        PackKind,
        PackSource,
        RichClipboard,
        PastedMedia,
        SemanticKind,
        TranscribedLanguage;
import 'package:flutter/semantics.dart' show SemanticsService;
import 'package:flutter/widgets.dart';
import 'package:listen/listen.dart' as listen;
import 'package:message_media/message_media.dart' show MediaViewerRequest;
import 'package:mpx_core/mpx_core.dart' show SpokenLanguage;
import 'package:mpx_library/mpx_library.dart' show PlatformIntake;
import 'package:mpx_transfer/mpx_transfer.dart' show SourceBytes;
import 'package:panel_pages/panel_pages.dart' show PackEditRequest;

/// The surfaces of a chat on screen: opened over the context the chat stands
/// at, wherever it stands by then (a preview's card, or the chat's route).
final class ChatSurfaces$Screen implements ChatSurfaces {
  /// The surfaces at [context], which answers null once the chat has left
  /// the screen; [l10n] still answers then. A link's
  /// address is offered from [clipboard]. The pack sheets show [packs], the
  /// Logs [journal].
  ChatSurfaces$Screen({
    required BuildContext? Function() context,
    required AppLocalizations Function() l10n,
    required PackContent packs,
    required DiagnosticsJournal journal,
    required RichClipboard clipboard,
    required EditorDependencies editor,
    required AppPictures pictures,
    required AppSpeech speech,
  }) : _context = context,
       _l10n = l10n,
       _packs = packs,
       _journal = journal,
       _pictures = pictures,
       _speech = speech,
       attach = AttachSurfaces$Screen(editor),
       _linkPrompt = LinkUrlDialog.promptOver(clipboard);

  final BuildContext? Function() _context;
  final AppLocalizations Function() _l10n;
  final PackContent _packs;
  final DiagnosticsJournal _journal;
  final ComposerLinkPrompt _linkPrompt;
  final AppPictures _pictures;
  final AppSpeech _speech;

  @override
  final AttachSurfaces attach;

  @override
  Future<T?> overChat<T>(
    Future<T?> Function(BuildContext context) open,
  ) async => switch (_context()) {
    final context? when context.mounted => await open(context),
    _ => null,
  };

  @override
  Future<ContentKey?> createSticker() => overChat(
    (context) => _pictures.createSticker(context, surfaces: attach.editor),
  );

  @override
  Future<void> openSpeechSettings(TranscribedLanguage? language) => overChat(
    (context) => AppNavigator.push(
      context,
      SpeechSettingsPage.routeOf(
        _speech,
        language: language == null ? null : SpokenLanguage(language.tag),
      ),
    ),
  );

  @override
  AppLocalizations get l10n => _l10n();

  @override
  PackSheetStrings? get packStrings => switch (_context()) {
    final context? => ChromeStringsScope.packSheetOf(context),
    null => null,
  };

  @override
  Future<ChatMessageMenuResult?> openMessageMenu(
    BuildContext context,
    MessageMenuOffer offer, {
    required ChatSelectionPolicy selectionPolicy,
    required ChatRowPresence row,
    PackSource? packs,
    MessageMenuReactions? reactions,
  }) => MessageMenuPresenter.show(
    context,
    offer,
    chrome: MessageMenuChrome.current(selectionPolicy),
    selectionPolicy: selectionPolicy,
    row: row,
    packs: packs,
    reactions: reactions,
  );

  @override
  Future<String?> askForLink(BuildContext field, String? currentUrl) =>
      _linkPrompt(field, currentUrl);

  @override
  Widget draftBubble(
    DraftOptionsPreview preview, {
    required MessageBodyContext bodies,
    required String sender,
    required ChatId chatId,
  }) => ChatDraftPreviewBubble(
    preview: preview,
    bodies: bodies,
    sender: sender,
    chatId: chatId,
  );

  // The recent stickers in their own words, the emoji recents in theirs.
  @override
  Future<bool> confirmClearRecents(SemanticKind kind) async {
    final context = _context();
    if (context == null) return false;
    final panel = ChromeStringsScope.panelOf(context);
    final (title, message) = switch (kind) {
      SemanticKind.sticker => (
        panel.clearRecentStickersTitle,
        panel.clearRecentStickersMessage,
      ),
      _ => (panel.clearRecentsTitle, panel.clearRecentsMessage),
    };
    // Under a pointer the question is a box on a layer of its own, as a pack
    // removal's is; on touch the chrome alert.
    if (AppPlatformPolicy.current().asksInBoxes) {
      return _asked(
        context,
        ChatConfirmBox(
          title: title,
          question: message,
          confirm: panel.clearAction,
          cancel: panel.cancelAction,
        ),
      );
    }
    final confirmed = await AppNavigator.open(
      context,
      () => ChromeAlert.show(
        context,
        title: title,
        message: message,
        confirm: panel.clearAction,
        cancel: panel.cancelAction,
      ),
    );
    return confirmed ?? false;
  }

  @override
  Future<bool> confirmPackRemoval(List<PackEditRequest> requests) async =>
      switch (_context()) {
        final context? => await _asked(
          context,
          ChatPackSheets.confirmBoxOf(
            requests,
            strings: ChatConfirmStrings.of(l10n),
          ),
        ),
        null => false,
      };

  // One question at a time: a second of a burst is answered as declined.
  static Future<bool> _asked(BuildContext context, ChatConfirmBox box) async =>
      await AppNavigator.open(
        context,
        () => ChatConfirmBox.open(context, box),
      ) ??
      false;

  @override
  Future<bool> confirmPastedMedia(List<PastedMedia> media) async =>
      switch (_context()) {
        final context? => await PastedMediaSheet.show(context, media),
        null => false,
      };

  @override
  Future<void> openPack(
    PackId pack, {
    required BulletinController bulletins,
    required PackKind kind,
    required ValueChanged<ContentDescriptor>? onPick,
    required ValueChanged<ContentDescriptor> onCopy,
    ContentKey? previewEmoji,
  }) async {
    if (_context() case final context?) {
      await AppNavigator.open<void>(
        context,
        () => ChatPackSheets.open(
          context,
          content: _packs,
          bulletins: bulletins,
          pack: pack,
          kind: kind,
          onPick: onPick,
          onCopy: onCopy,
          previewEmoji: previewEmoji,
        ),
      );
    }
  }

  @override
  Future<void> openEmojiPacks(
    List<PackId> packs, {
    required BulletinController bulletins,
    required ValueChanged<ContentDescriptor> onPick,
    required ValueChanged<ContentDescriptor> onCopy,
  }) async {
    if (_context() case final context?) {
      await AppNavigator.open<void>(
        context,
        () => ChatPackSheets.openEmojiPacks(
          context,
          content: _packs,
          bulletins: bulletins,
          packs: packs,
          onPick: onPick,
          onCopy: onCopy,
        ),
      );
    }
  }

  @override
  void openLinkActions({
    required String title,
    required String url,
    required VoidCallback onOpen,
    required ValueChanged<String> onCopied,
  }) {
    if (_context() case final context?) {
      unawaited(
        LinkActionsSheet.show(
          context,
          title: title,
          url: url,
          onOpen: onOpen,
          onCopied: onCopied,
        ),
      );
    }
  }

  @override
  Future<void> openViewer(
    BuildContext cell,
    MediaViewerRequest request,
    List<MediaItem> items, {
    required ChatMediaViewerContext Function(ChatViewerStage? stage) chat,
  }) => AppNavigator.open<void>(
    cell,
    () => ChatMediaViewer.open(
      cell,
      request,
      items,
      chat: chat(ChatViewerStageScope.maybeOf(cell)),
    ),
  );

  @override
  Future<void> openOnce(
    BuildContext cell,
    MediaViewerRequest request,
    ViewOnceRequest item, {
    required ViewOnceController once,
    required ViewOnceStyle style,
    required ValueGetter<ViewOncePictureRow?>? row,
    required ValueChanged<ViewOnceRefusal> onRefused,
    required ChatMediaViewerContext Function(ChatViewerStage? stage) chat,
  }) => AppNavigator.open<void>(
    cell,
    () => ViewOncePictureSurface.open(
      cell,
      once: once,
      request: item,
      tap: request,
      chat: chat(ChatViewerStageScope.maybeOf(cell)),
      style: style,
      row: row,
      onRefused: onRefused,
    ),
  );

  @override
  VoidCallback showSaveProgress(ChatSaveProgress progress) =>
      switch (_context()) {
        final context? => SaveProgressDialog.show(context, progress),
        null => () {},
      };

  @override
  Future<SourceBytes?> askForLostSource(
    MediaItemId item,
    LostSource lost,
  ) async {
    final intake = await PlatformIntake.fileIntake();
    return switch (_context()) {
      final context? when context.mounted => await AppNavigator.open(
        context,
        () => SourceLostPrompt.ask(context, intake: intake, lost: lost),
      ),
      _ => null,
    };
  }

  @override
  void openLogs(
    JournalFilter filter, {
    required listen.ValueListenable<ChatCapabilities> capabilities,
  }) {
    if (_context() case final context?) {
      unawaited(
        AppNavigator.push(
          context,
          DiagnosticsPage.route(
            journal: _journal,
            filter: filter,
            capabilities: capabilities,
          ),
        ),
      );
    }
  }

  @override
  void announce(DeliveryGlyph delivery) {
    if (_context() case final context?) {
      unawaited(
        SemanticsService.sendAnnouncement(
          View.of(context),
          delivery.label(l10n),
          Directionality.of(context),
        ),
      );
    }
  }
}
