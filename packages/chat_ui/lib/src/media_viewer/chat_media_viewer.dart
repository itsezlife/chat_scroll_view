import 'dart:async';

import 'package:chat_scroll_view/chat_scroll_view.dart' show ChatDataSource;
import 'package:chat_ui/src/media_viewer/chat_media_gallery.dart';
import 'package:chat_ui/src/media_viewer/chat_media_history.dart';
import 'package:chat_ui/src/media_viewer/chat_media_origins.dart';
import 'package:chat_ui/src/media_viewer/chat_viewer_chrome.dart';
import 'package:chrome_foundation/chrome_foundation.dart'
    show ChromeSurfaceBar, ChromeTextRoot;
import 'package:content_model/content_model.dart';
import 'package:flutter/foundation.dart' show ValueListenable;
import 'package:flutter/widgets.dart';
import 'package:message_media/message_media.dart';
import 'package:mpx_core/mpx_core.dart';
import 'package:mpx_player/mpx_player.dart' show PlayerPool;
import 'package:mpx_ui/mpx_ui.dart';

/// What the chat's viewer takes from the chat it opens over: the chat's
/// media lists and its messages' entries, its media state, its players,
/// its chrome's words and actions.
///
/// Narrow on purpose: the viewer needs these and nothing else of the
/// screen, so a host passes them from its per-chat set.
@immutable
final class ChatMediaViewerContext {
  /// The context of the chat [chatId].
  ///
  /// [entriesOf] gives a message's entries by its id (the viewer pages a
  /// message alone over them); [isSending] says a message is on its way
  /// (it pages alone, its server id not known yet); [history] holds the
  /// chat's lists (without it every message pages alone).
  const ChatMediaViewerContext({
    required this.chatId,
    required this.entriesOf,
    this.isSending,
    this.history,
    this.state,
    this.players,
    this.downloadContext,
    this.dateOf,
    this.actionsOf,
    this.changes,
    this.visibleBand,
    this.flightLink,
  });

  /// The context of the chat over [source], whose messages [entriesOf]
  /// reads: a message is on its way while it is a provisional row
  /// (`ChatDataSource.identityOf`).
  factory ChatMediaViewerContext.forSource(
    ChatDataSource source, {
    required String chatId,
    required ChatMediaEntriesOf entriesOf,
    ChatMediaHistory? history,
    MessageMediaState? state,
    PlayerPool? players,
    AutoDownloadContext? downloadContext,
    String Function(DateTime date)? dateOf,
    List<ViewerAction> Function(ChatMediaEntry entry)? actionsOf,
    Listenable? changes,
    Rect? Function()? visibleBand,
    ViewerFlightLink? flightLink,
  }) => ChatMediaViewerContext(
    chatId: chatId,
    entriesOf: (id) => switch (source.getMessage(id)) {
      final message? => entriesOf(message),
      null => const [],
    },
    isSending: (id) => switch (source.getMessage(id)) {
      final message? => source.identityOf?.call(message) != null,
      null => false,
    },
    history: history,
    state: state,
    players: players,
    downloadContext: downloadContext,
    dateOf: dateOf,
    actionsOf: actionsOf,
    changes: changes,
    visibleBand: visibleBand,
    flightLink: flightLink,
  );

  /// The chat.
  final String chatId;

  /// The entries of the message with an id, in its order.
  final List<ChatMediaEntry> Function(int messageId) entriesOf;

  /// Whether the message with an id is on its way; none is when null.
  final bool Function(int messageId)? isSending;

  /// The chat's media lists.
  final ChatMediaHistory? history;

  /// The chat's media state: the viewer hides the cell of the item it shows
  /// there, and keeps where it left each video.
  final MessageMediaState? state;

  /// The players videos play on; a still without them.
  final PlayerPool? players;

  /// The class of the conversation, for the cache's auto-download policy.
  final AutoDownloadContext? downloadContext;

  /// Writes an entry's date under its sender; no date line when null.
  final String Function(DateTime date)? dateOf;

  /// The actions of an entry, as the chat and its message allow them; none
  /// when null.
  final List<ViewerAction> Function(ChatMediaEntry entry)? actionsOf;

  /// Notifies when what [actionsOf] answers may have changed (the chat's
  /// protection): the open viewer asks again.
  final Listenable? changes;

  /// Where the chat shows its messages now: the part of its list under its
  /// header and above its composer, in global coordinates as drawn (zoomed
  /// with the chat behind the viewer). The viewer's own flight is cut to
  /// it, as the chat's bars would cut its cells, and it is read on every
  /// frame of the flight; nothing cuts the flight when null.
  final Rect? Function()? visibleBand;

  /// The flight layer the chat mounts over its list and under its bars
  /// (`ViewerFlightLayer`, inside the glass source): the flying picture is
  /// drawn there too, so the header and the composer cover it, their glass
  /// blurring it, as they cover the cell. Without it the flight shows only
  /// inside [visibleBand].
  final ViewerFlightLink? flightLink;
}

/// The chat's media viewer, opened from a cell: it pages through the whole
/// chat's list of the tapped item's kind (photos and videos, GIFs, or
/// pictures sent as files: `ChatMediaFilter`), at the item's place in it,
/// with each message's chrome.
///
/// It opens at once, on the tapped item alone: the list's neighbours and
/// its count arrive as the chat's history finds them, and the "N of M"
/// counter shows once the count is known. A message on its way, a link
/// preview's media, or a list with no place for the item pages the
/// message's own pictures alone. The
/// viewer closes the keyboard as it opens, and nothing gives it back when
/// it closes. It closes on its own when the message it shows is deleted.
abstract final class ChatMediaViewer {
  /// Whether [request] names a picture the viewer shows: a photo, a video,
  /// a GIF, or one of them sent as a file (`ChatMediaFilter.shownAs`). Any
  /// other file is not one: it opens elsewhere. Nor is a photo or a video
  /// opened once: that one is `ViewOncePictureSurface`'s.
  static bool shows(MediaViewerRequest request, List<MediaItem> items) =>
      _pictureIn(request, items) != null;

  /// Opens the viewer over [context]'s navigator on [request], the tap on
  /// one of [items] (the message's), in the chat [chat] describes;
  /// completes when it has closed.
  static Future<void> open(
    BuildContext context,
    MediaViewerRequest request,
    List<MediaItem> items, {
    required ChatMediaViewerContext chat,
  }) async {
    final tapped = _pictureIn(request, items);
    if (tapped == null) return;
    // The keyboard is the user's: the viewer closes it, and no focus is
    // left in a scope below to rise again when it closes.
    FocusManager.instance.primaryFocus?.unfocus();

    final message = _messageEntriesOf(request, items, chat);
    final anchor = message.firstWhere((entry) => entry.id == tapped.id);
    final alone =
        request.item is MediaItemId$LinkPreview ||
        (chat.isSending?.call(request.messageId) ?? false);
    final gallery = ChatMediaGallery(
      chatId: chat.chatId,
      anchor: anchor,
      message: message,
      history: alone ? null : chat.history,
      downloadContext: chat.downloadContext,
    );
    final controller = ViewerController();
    final bridge = ChatMediaOrigins(
      gallery: gallery,
      state: chat.state,
      request: request,
      visibleBand: chat.visibleBand,
    );
    // The message shown was deleted: the viewer closes, as it has nothing
    // to stand on.
    void closeOnRemoval() {
      if (gallery.state.data.shownRemoved) unawaited(controller.close());
    }

    gallery.addListener(closeOnRemoval);
    try {
      // The route goes up on this frame, on the entry alone: the list's
      // answer arrives while the viewer opens, and the viewer follows the
      // entry it shows by id, so the picture and its morph stay put.
      unawaited(gallery.open());
      final scope = AssetCacheProvider.maybeOf(context);
      final policy = ViewerPolicyScope.resolve(context);
      final chrome = ChatViewerChrome.of(
        gallery,
        dateOf: chat.dateOf,
        actionsOf: chat.actionsOf,
      );
      final state = chat.state;
      await Navigator.of(context).push<void>(
        PageRouteBuilder<void>(
          opaque: false,
          transitionDuration: Duration.zero,
          reverseTransitionDuration: Duration.zero,
          pageBuilder: (routeContext, _, _) => ChromeTextRoot(
            child: Stack(
              fit: StackFit.expand,
              children: [
                _LiveViewer(
                  changes: chat.changes,
                  // The source and the bridge are made once: a viewer handed
                  // new ones reloads its pages and moves the chat's hidden cell.
                  builder: () => MediaViewer(
                    source: gallery,
                    initialIndex: gallery.state.data.anchorIndex,
                    bridge: bridge,
                    policy: policy,
                    scope: scope,
                    players: chat.players,
                    chrome: chrome,
                    controller: controller,
                    flightLink: chat.flightLink,
                    videoStartOf: switch (state) {
                      final state? => (index, _) => switch (gallery.entryAt(
                        index,
                      )) {
                        final entry? => startOf(state, entry.item),
                        null => null,
                      },
                      null => null,
                    },
                    onVideoLeft: switch (state) {
                      final state? => (index, _, position) {
                        if (gallery.entryAt(index) case final entry?) {
                          noteLeft(state, entry.item, position);
                        }
                      },
                      null => null,
                    },
                    onClosed: () => Navigator.of(routeContext).pop(),
                  ),
                ),
                _BottomBar(extent: controller.bottomBar),
              ],
            ),
          ),
        ),
      );
    } finally {
      gallery.removeListener(closeOnRemoval);
      bridge.release();
      controller.dispose();
      gallery.dispose();
    }
  }

  /// Records in the chat's [state] that the viewer left the video [item]
  /// at [position], for its cell's watch progress (`MediaChromeSlots
  /// .watchBar`) and the next open ([startOf]). A video whose running time
  /// is not known records nothing.
  static void noteLeft(
    MessageMediaState state,
    MediaItem item,
    Duration position,
  ) {
    if (item.kind != MediaItemKind.video) return;
    final duration = item.descriptor.duration;
    if (duration == null || duration <= Duration.zero) return;
    state.setWatched(
      item.id,
      MediaWatchPosition(position: position, duration: duration),
    );
  }

  /// Where the viewer starts the video [item]: where it last left it, or
  /// null (the policy's start) when it never did, or left it at its start
  /// or its end.
  static Duration? startOf(MessageMediaState state, MediaItem item) =>
      switch (state.watchedOf(item.id)) {
        final watched? when watched.fraction > 0 && watched.fraction < 0.999 =>
          watched.position,
        _ => null,
      };

  static bool _isPicture(MediaItem item) =>
      !item.isVeiled && ChatMediaFilter.shownAs(item) != null;

  // The item [request] names, when it is a picture.
  static MediaItem? _pictureIn(
    MediaViewerRequest request,
    List<MediaItem> items,
  ) {
    for (final item in items) {
      if (item.id == request.item) return _isPicture(item) ? item : null;
    }
    return null;
  }

  // The message's pictures, in the request's order, each with what the
  // chat knows of its message; an item the chat has no entry for (its
  // message not held) gets a bare one.
  static List<ChatMediaEntry> _messageEntriesOf(
    MediaViewerRequest request,
    List<MediaItem> items,
    ChatMediaViewerContext chat,
  ) {
    final known = {
      for (final entry in chat.entriesOf(request.messageId)) entry.id: entry,
    };
    final byId = {for (final item in items) item.id: item};
    final first = known.values.firstOrNull;
    return [
      for (final id in request.items)
        if (byId[id] case final item? when _isPicture(item))
          known[id] ??
              ChatMediaEntry(
                messageId: request.messageId,
                item: item,
                sender: first?.sender ?? '',
                date: first?.date ?? DateTime.fromMillisecondsSinceEpoch(0),
                caption: first?.caption,
                messageProtected: first?.messageProtected ?? false,
              ),
    ];
  }
}

// The viewer's bottom controls as the surface's bottom bar: a box as tall
// as they reach, at the bottom, so a notice the host lays over the viewer
// stands above them. None while they hide.
final class _BottomBar extends StatelessWidget {
  const _BottomBar({required this.extent});

  final ValueListenable<double> extent;

  @override
  Widget build(BuildContext context) => ValueListenableBuilder<double>(
    valueListenable: extent,
    builder: (context, extent, _) => extent <= 0
        ? const SizedBox.shrink()
        : Positioned(
            left: 0,
            right: 0,
            bottom: 0,
            height: extent,
            child: const IgnorePointer(
              child: ChromeSurfaceBar(child: SizedBox.expand()),
            ),
          ),
  );
}

// Builds the viewer again whenever [changes] notifies, so its chrome asks
// for the actions again; without changes it builds once.
final class _LiveViewer extends StatefulWidget {
  const _LiveViewer({required this.changes, required this.builder});

  final Listenable? changes;
  final MediaViewer Function() builder;

  @override
  State<_LiveViewer> createState() => _LiveViewerState();
}

final class _LiveViewerState extends State<_LiveViewer> {
  @override
  void initState() {
    super.initState();
    widget.changes?.addListener(_changed);
  }

  @override
  void didUpdateWidget(_LiveViewer oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (identical(widget.changes, oldWidget.changes)) return;
    oldWidget.changes?.removeListener(_changed);
    widget.changes?.addListener(_changed);
  }

  @override
  void dispose() {
    widget.changes?.removeListener(_changed);
    super.dispose();
  }

  void _changed() {
    if (mounted) setState(() {});
  }

  @override
  Widget build(BuildContext context) => widget.builder();
}
