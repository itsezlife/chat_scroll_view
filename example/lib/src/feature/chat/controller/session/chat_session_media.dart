import 'dart:async';

import 'package:chat_capabilities/chat_capabilities.dart';
import 'package:chat_scroll_view/chat_scroll_view.dart'
    show AnimateToLoadPolicy, ChatScrollController;
import 'package:chat_scroll_view_example/src/common/l10n/not_built.dart';
import 'package:chat_scroll_view_example/src/common/model/chat_delivery_kind.dart';
import 'package:chat_scroll_view_example/src/common/util/teardown_stack.dart';
import 'package:chat_scroll_view_example/src/feature/chat/controller/chat_surfaces.dart';
import 'package:chat_scroll_view_example/src/feature/chat/controller/session/chat_session_feedback.dart';
import 'package:chat_scroll_view_example/src/feature/chat/controller/session/chat_session_files.dart';
import 'package:chat_scroll_view_example/src/feature/chat/controller/session/chat_session_rights.dart';
import 'package:chat_scroll_view_example/src/feature/chat/model/opened_chat.dart';
import 'package:chat_scroll_view_example/src/feature/composer/data/address_link_preview_resolver.dart';
import 'package:chat_scroll_view_example/src/feature/composer/data/http_open_graph_resolver.dart';
import 'package:chat_scroll_view_example/src/feature/initialization/model/dependencies.dart';
import 'package:chat_scroll_view_example/src/feature/media_save/controller/chat_media_saves.dart';
import 'package:chat_scroll_view_example/src/feature/media_stack/data/media_pipeline_composition.dart'
    show DeviceLibrary;
import 'package:chat_scroll_view_example/src/feature/media_viewer/data/chat_media_entries.dart';
import 'package:chat_scroll_view_example/src/feature/message/model/message_media_binding.dart';
import 'package:chat_scroll_view_example/src/feature/message/widget/message_meta.dart';
import 'package:chat_ui/chat_ui.dart';
import 'package:chrome_foundation/chrome_foundation.dart' show ListenableBridge;
import 'package:content_model/content_model.dart'
    show LinkPreview, LinkPreviewResolver, MediaItem, RichClipboard, RichText;
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/widgets.dart' show BuildContext, Rect;
import 'package:http/http.dart' as http;
import 'package:message_media/message_media.dart';

/// Opens the options of the item a part names in a message, over the item's
/// global rect: the options' semantics action.
typedef ChatItemMenuOpener =
    void Function(
      BuildContext context,
      int messageId,
      MediaHitPart part,
      Rect rect,
    );

/// The open chat's media: what its cells remember, the lookups of its link
/// previews, and the viewer over its lists.
final class ChatSession$Media {
  /// The media of [chat], a chat of [kind], over the app's outbox, players
  /// and clipboard of [dependencies]. [openItemMenu] opens an item's options.
  ChatSession$Media(
    TeardownStack teardowns, {
    required OpenedChat chat,
    required ChatDeliveryKind kind,
    required Dependencies dependencies,
    required ChatSession$Feedback feedback,
    required ChatSession$Rights rights,
    required ChatSession$Files files,
    required ChatScrollController scroll,
    required ChatSurfaces surfaces,
    required ChatItemMenuOpener openItemMenu,
  }) : _chat = chat,
       _kind = kind,
       _clipboard = dependencies.clipboard,
       _library = dependencies.deviceLibrary,
       _feedback = feedback,
       _rights = rights,
       _files = files,
       _scroll = scroll,
       _surfaces = surfaces {
    final client = teardowns.own(http.Client(), (client) => client.close());
    linkPreviews = kIsWeb
        ? const AddressLinkPreviewResolver()
        : HttpOpenGraphResolver(client: client, chatId: chat.chatId);
    state = teardowns.own(
      MessageMediaState(sendOrigin: dependencies.outbox.outbox.takeSendOrigin),
      (state) => state.dispose(),
    );
    teardowns.add(() => _$history?.dispose());
    host = teardowns.own(
      MessageMediaBinding(
        chatId: chat.chatId,
        resolver: linkPreviews,
        downloadContext: kind.downloadContext,
        resolveHistoryLinkPreviews:
            dependencies.config.resolveHistoryLinkPreviews,
        onOpenViewer: _openViewer,
        onItemMenu: openItemMenu,
        onLinkPreview: _onLinkPreview,
      ),
      (host) => host.dispose(),
    );
  }

  final OpenedChat _chat;
  final ChatDeliveryKind _kind;
  final RichClipboard _clipboard;
  final DeviceLibrary _library;
  final ChatSession$Feedback _feedback;
  final ChatSession$Rights _rights;
  final ChatSession$Files _files;
  final ChatScrollController _scroll;
  final ChatSurfaces _surfaces;

  /// Looks up link previews, for the composer's strip and for a received
  /// message that came without a page: the page's Open Graph tags, fetched
  /// from here. A browser's page may not fetch another site's, so the web
  /// shows the address alone.
  late final LinkPreviewResolver linkPreviews;

  /// What the chat's media items remember while it is open (a revealed
  /// spoiler, where each item is on screen): one per chat, above the list,
  /// so leaving the chat and coming back hides the spoilers again.
  /// Its outgoing items fly in from the picker's thumbnails: each origin
  /// is the outbox's, taken once.
  late final MessageMediaState state;

  /// The chat's media seams: the platform's media policy, the link preview
  /// lookups, the viewer, the item menu and the card's taps.
  late final MessageMediaBinding host;

  // The chat's media lists the viewer pages through; made on the first open.
  ScanningChatMediaHistory? _$history;

  // Opens the viewer on a tapped picture, over the chat's whole list of its
  // kind; a file alone has no page in it and opens with the system
  // ([ChatFileActions.open]; on the web a tap downloads it).
  void _openViewer(
    BuildContext context,
    MediaViewerRequest request,
    List<MediaItem> items,
  ) {
    if (_feedback.isClosed) return;
    if (!ChatMediaViewer.shows(request, items)) {
      // A file the viewer does not page through opens with the system; a
      // browser opens no local file, so there a tap downloads it.
      if (items.where((item) => item.id == request.item).firstOrNull
          case final item?) {
        if (kIsWeb) {
          _files.saves.save(
            request.messageId,
            [item],
            _files.saves.entries.entryOf(item.kind),
            source: ChatSaveSource.tap,
          );
        } else {
          unawaited(_files.actions.open(request.messageId, item));
        }
      }
      return;
    }
    // One set of viewer saves per message for the whole open, so the save
    // entry each reports changes only when it changes.
    final saves = <int, ChatViewerSaves>{};
    final source = _chat.source;
    _surfaces.openViewer(
      context,
      request,
      items,
      chat: (stage) => ChatMediaViewerContext.forSource(
        source,
        chatId: _chat.chatId,
        entriesOf: ChatMediaEntries.of,
        history: _$history ??= ScanningChatMediaHistory(
          source: source,
          entriesOf: ChatMediaEntries.of,
        ),
        state: state,
        players: _library.players,
        downloadContext: _kind.downloadContext,
        dateOf: MessageMeta.formatTime,
        // Save, Share and Forward leave the open viewer when protection
        // turns on.
        changes: ListenableBridge(
          _rights.host.capabilities.select((c) => c.protection),
        ),
        visibleBand: stage?.visibleBand,
        flightLink: stage?.flightLink,
        actionsOf: (entry) {
          final viewerSaves = saves[entry.messageId] ??= _files.saves.forViewer(
            entry.messageId,
          );
          return ChatViewerChrome.actionsFor(
            entry.item,
            allowed: _rights.itemActionsOf(entry.messageId, entry.item),
            saveLabel: viewerSaves
                .entryOf(entry.item)
                ?.label
                .text(_feedback.l10n),
            canForward: !_rights.forwardDeniedOf(entry.messageId),
            canDelete: true,
            canShowInChat: true,
            canReply: true,
            onAction: (item, action) =>
                _onViewerAction(viewerSaves, item, action),
          );
        },
      ),
    );
  }

  // A viewer action on [item] of the viewer's message ([saves]'): save goes
  // through the viewer's saves, share where the menu's does, show in chat
  // scrolls the chat to the message (the viewer has closed), and so does
  // reply; forward, delete and the reply itself are stubs that say what
  // they would do, as the message menu's are.
  void _onViewerAction(
    ChatViewerSaves saves,
    MediaItem item,
    ChatViewerAction action,
  ) {
    switch (action) {
      case ChatViewerAction.save:
        saves.save(item);
      case ChatViewerAction.share:
        actOn(saves.messageId, item, MediaItemAction.share);
      case ChatViewerAction.forward:
        _feedback.showNotBuilt(NotBuilt.forward);
      case ChatViewerAction.delete:
        _feedback.showNotBuilt(NotBuilt.delete);
      case ChatViewerAction.showInChat:
        _showMessage(saves.messageId);
      case ChatViewerAction.reply:
        // The chat at the message, as Show in chat; the reply itself is a
        // stub, as the message menu's is.
        _showMessage(saves.messageId);
        _feedback.showNotBuilt(NotBuilt.reply);
    }
  }

  // Scrolls the chat to [messageId] and highlights it: where a viewer action
  // that leaves the viewer lands.
  void _showMessage(int messageId) {
    if (_feedback.isClosed) return;
    unawaited(
      _scroll.animateTo(
        messageId,
        highlight: true,
        alignment: 0.5,
        loadPolicy: AnimateToLoadPolicy.immediate,
      ),
    );
  }

  /// Runs the per-item [action], other than the save entry, on [item] of the
  /// message [messageId]: Copy File Name copies; a file's Share and Show in
  /// Folder are the file actions'; the rest (a picture's share, copy image)
  /// show what they would do.
  void actOn(int messageId, MediaItem item, MediaItemAction action) {
    switch ((action, item.descriptor.fileName)) {
      case (MediaItemAction.copyFileName, final name?):
        unawaited(_clipboard.write(RichText.plain(name)));
        _feedback.showNotice(_feedback.l10n.noticeFileNameCopied);
      case (MediaItemAction.share, _) when !item.kind.isPicture:
        unawaited(_files.actions.share(messageId, item));
      case (MediaItemAction.showInFolder, _):
        unawaited(_files.actions.reveal(messageId, item));
      case (MediaItemAction.copyImage, _):
        _feedback.showNotBuilt(NotBuilt.copyImage);
      case _:
        _feedback.showNotBuilt(NotBuilt.share);
    }
  }

  // A tap on a link preview card: its body opens the page, its button runs
  // the button's action.
  void _onLinkPreview(
    int messageId,
    LinkPreviewHitPart part,
    LinkPreview page,
  ) => switch (part.zone) {
    LinkPreviewZone.body => _feedback.showLink(page.url.toString()),
    LinkPreviewZone.button => _feedback.showNotBuilt(NotBuilt.pageInPlace),
  };
}
