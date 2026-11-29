import 'dart:async';
import 'dart:ui' show Size;

import 'package:chat_ui/src/media_viewer/chat_media_gallery_state.dart';
import 'package:chat_ui/src/media_viewer/chat_media_history.dart';
import 'package:chat_ui/src/media_viewer/chat_media_viewer_op.dart';
import 'package:content_assets/content_assets.dart';
import 'package:content_model/content_model.dart';
import 'package:control/control.dart';
import 'package:flutter/foundation.dart' show visibleForTesting;
import 'package:mpx_core/mpx_core.dart' show AutoDownloadContext;
import 'package:mpx_ui/mpx_ui.dart';

/// The gallery a viewer opened from a chat's cell pages through: a window
/// over the chat's media list of the opened item's kind, indexed by an
/// entry's place in the whole list once that is known.
///
/// It starts as the entry opened alone ([ChatMediaGalleryStateEntity
/// .finding]), so the viewer opens on it at once, with no wait for the
/// chat's list and no counter. [open] asks the history for the [window]
/// entries each side; they arrive as the history finds them (what is near
/// first, the counts once it has read the chat), and the viewer follows the
/// entry it shows by id (`GallerySource.indexOf`): neighbours and the count
/// move indexes, never the picture. A list with no place for the entry, or
/// one that fails, leaves the message's own pictures alone.
///
/// As the reader nears a loaded edge ([nearEdge]), [loadAround] loads
/// [window] more on that side. Each side is a lane of its own: a side that
/// is busy drops the ask, and the two sides never wait on each other. When
/// the history changes (an arrival, a removal, a send confirmed, entries or
/// counts it learnt) the window is read again around the entry shown, so
/// indexes follow the list; the entry shown gone is
/// [ChatMediaGalleryStateEntity.shownRemoved], and the viewer closes.
///
/// One per open viewer, disposed when it closes.
final class ChatMediaGallery extends StateController<ChatMediaGalleryState>
    implements GallerySource {
  /// The gallery of the chat [chatId] opened on [anchor], one of
  /// [message]'s pictures; [history] holds the chat's lists, and without it
  /// (a message on its way, a link preview's media) the message pages alone.
  ChatMediaGallery({
    required String chatId,
    required ChatMediaEntry anchor,
    required List<ChatMediaEntry> message,
    ChatMediaHistory? history,
    this.downloadContext,
  }) : _history = history,
       _filter = ChatMediaFilter.of(anchor.item.kind),
       _message = List.unmodifiable(message),
       _shown = anchor.id,
       super(
         initialState: ChatMediaGalleryState.initial(
           data: switch ((history, ChatMediaFilter.of(anchor.item.kind))) {
             (_?, _?) => ChatMediaGalleryStateEntity(
               chatId: chatId,
               anchor: anchor,
               entries: List.unmodifiable([anchor]),
               finding: true,
             ),
             _ => ChatMediaGalleryStateEntity(
               chatId: chatId,
               anchor: anchor,
               entries: List.unmodifiable(message),
             ),
           },
           message: 'Media of message ${anchor.messageId} of chat $chatId',
         ),
       );

  /// How many entries each side of the entry opened the first window holds,
  /// how many more a side loads, and how many each side a read of the list
  /// asks for at least.
  static const int window = 48;

  /// How close to a loaded edge, in entries, the reader is when that side
  /// loads more.
  static const int nearEdge = 28;

  /// Where the gallery shows, for the cache's auto-download policy.
  final AutoDownloadContext? downloadContext;

  final ChatMediaHistory? _history;
  final ChatMediaFilter? _filter;
  // The message's own pictures: what pages alone when the list has no
  // place for the entry, or fails.
  final List<ChatMediaEntry> _message;
  final Mutex _older = Mutex();
  final Mutex _newer = Mutex();
  final Mutex _refreshes = Mutex();
  bool _refreshAgain = false;
  // A change heard while the first window was asked: read again once it
  // is placed.
  bool _changedWhileFinding = false;
  bool _opened = false;

  // The entry the viewer shows: where the window is read again around when
  // the list changes.
  MediaItemId _shown;

  // The gallery item of each entry, made once: the viewer asks often. By
  // the entry's value, so an entry that changed (an edit) gets a new one.
  final Map<ChatMediaEntry, GalleryItem> _items = {};

  String get _chatId => state.data.chatId;

  ChatMediaEntry get _anchor => state.data.anchor;

  // --- Opening --------------------------------------------------------------

  /// Asks for the first window; completes when it is placed, or the
  /// message pages alone (no list, no place in it, a failure). The viewer
  /// does not wait for it: it opens on the entry alone.
  Future<void> open() {
    final history = _history;
    final filter = _filter;
    if (_opened) return Future.value();
    _opened = true;
    if (history == null || filter == null) {
      _reportAlone('noList');
      return Future.value();
    }
    history.addListener(_onHistory);
    return _around(history, filter);
  }

  Future<void> _around(ChatMediaHistory history, ChatMediaFilter filter) {
    final anchor = _anchor;
    return handle(
      () async {
        setState(
          ChatMediaGalleryState.processing(
            data: state.data,
            message:
                'Loading the media around message ${anchor.messageId} '
                'of chat $_chatId',
          ),
        );
        final slice = await history.around(
          anchor.messageId,
          anchor.id,
          filter: filter,
          before: window,
          after: window,
        );
        if (slice == null) {
          _reportAlone('noList');
          setState(
            ChatMediaGalleryState.idle(
              data: _alone(),
              message:
                  'Message ${anchor.messageId} of chat $_chatId is in no '
                  'media list: it pages alone',
            ),
          );
          return;
        }
        _place(slice, load: 'around', around: anchor);
        if (_changedWhileFinding) {
          _changedWhileFinding = false;
          _onHistory();
        }
      },
      error: (error, stackTrace) async {
        _reportAlone('failed');
        setState(
          ChatMediaGalleryState.failed(
            data: _alone(),
            message:
                'Failed to load the media around message '
                '${anchor.messageId} of chat $_chatId',
            error: error,
          ),
        );
      },
      done: _settle,
      name: 'around',
      meta: _meta(anchor),
    );
  }

  // The message's own pictures, counted as they are: the gallery pages
  // them alone.
  ChatMediaGalleryStateEntity _alone() => state.data.copyWith(
    entries: _message,
    skippedBefore: (0,),
    skippedAfter: (0,),
    paging: false,
    finding: false,
  );

  // --- Neighbours -----------------------------------------------------------

  @override
  void loadAround(int index) {
    final data = state.data;
    if (data.entryAt(index) case final entry?) _shown = entry.id;
    if (!data.paging || data.entries.isEmpty) return;
    final first = data.indexOf(data.entries.first.id)!;
    final last = first + data.entries.length - 1;
    // A side whose count is not known yet may have more.
    if ((data.skippedBefore ?? 1) > 0 && index - first < nearEdge) {
      _loadOlder();
    }
    if ((data.skippedAfter ?? 1) > 0 && last - index < nearEdge) {
      _loadNewer();
    }
  }

  void _loadOlder() {
    if (_older.locked) return;
    final history = _history;
    final filter = _filter;
    if (history == null || filter == null) return;
    final edge = state.data.entries.first;
    unawaited(
      _older.synchronize(
        () => handle(
          () async {
            setState(
              ChatMediaGalleryState.processing(
                data: state.data,
                message:
                    'Loading the media before message ${edge.messageId} '
                    'of chat $_chatId',
              ),
            );
            final slice = await history.before(
              edge.messageId,
              edge.id,
              filter: filter,
              limit: window,
            );
            final data = state.data;
            // The window moved meanwhile (the list changed): this answer
            // belongs to an edge that is gone.
            if (slice == null ||
                data.entries.isEmpty ||
                data.entries.first != edge) {
              return _settleDropped('older', edge);
            }
            setState(
              ChatMediaGalleryState.idle(
                data: data.copyWith(
                  entries: List.unmodifiable([
                    ...slice.entries,
                    ...data.entries,
                  ]),
                  skippedBefore: (slice.skippedBefore,),
                ),
                message:
                    'Loaded ${slice.entries.length} older media of chat '
                    '$_chatId',
              ),
            );
            _reportWindow('older', edge);
          },
          error: _failedNeighbours,
          done: _settle,
          name: 'older',
          meta: _meta(edge),
        ),
      ),
    );
  }

  void _loadNewer() {
    if (_newer.locked) return;
    final history = _history;
    final filter = _filter;
    if (history == null || filter == null) return;
    final edge = state.data.entries.last;
    unawaited(
      _newer.synchronize(
        () => handle(
          () async {
            setState(
              ChatMediaGalleryState.processing(
                data: state.data,
                message:
                    'Loading the media after message ${edge.messageId} '
                    'of chat $_chatId',
              ),
            );
            final slice = await history.after(
              edge.messageId,
              edge.id,
              filter: filter,
              limit: window,
            );
            final data = state.data;
            if (slice == null ||
                data.entries.isEmpty ||
                data.entries.last != edge) {
              return _settleDropped('newer', edge);
            }
            setState(
              ChatMediaGalleryState.idle(
                data: data.copyWith(
                  entries: List.unmodifiable([
                    ...data.entries,
                    ...slice.entries,
                  ]),
                  skippedAfter: (slice.skippedAfter,),
                ),
                message:
                    'Loaded ${slice.entries.length} newer media of chat '
                    '$_chatId',
              ),
            );
            _reportWindow('newer', edge);
          },
          error: _failedNeighbours,
          done: _settle,
          name: 'newer',
          meta: _meta(edge),
        ),
      ),
    );
  }

  Future<void> _failedNeighbours(Object error, StackTrace stackTrace) async {
    setState(
      ChatMediaGalleryState.failed(
        data: state.data,
        message: 'Failed to load more media of chat $_chatId',
        error: error,
      ),
    );
  }

  // --- Live changes ---------------------------------------------------------

  // The list changed: the window is read again around the entry shown, as
  // wide as it is now, so an arrival or a removal anywhere moves the
  // indexes as the list does. One read at a time; a change heard while one
  // runs reads again once it ends.
  void _onHistory() {
    if (isDisposed) return;
    if (state.data.finding) {
      _changedWhileFinding = true;
      return;
    }
    if (_refreshes.locked) {
      _refreshAgain = true;
      return;
    }
    unawaited(
      _refreshes.synchronize(() async {
        do {
          _refreshAgain = false;
          await _refresh();
        } while (_refreshAgain && !isDisposed);
      }),
    );
  }

  Future<void> _refresh() {
    final history = _history;
    final filter = _filter;
    final data = state.data;
    // Paging alone, there is no list to follow.
    if (history == null || filter == null || !data.paging) {
      return Future.value();
    }
    final at = data.indexOf(_shown) ?? data.anchorIndex;
    final shown = data.entryAt(at) ?? data.anchor;
    final first = data.indexOf(data.entries.first.id)!;
    final before = at - first;
    final after = first + data.entries.length - 1 - at;
    return handle(
      () async {
        // As wide as the window is, and at least [window] each side: a
        // window the history answered narrow (what it had near) grows as
        // it learns more.
        final slice = await history.around(
          shown.messageId,
          shown.id,
          filter: filter,
          before: before < window ? window : before,
          after: after < window ? window : after,
        );
        if (slice == null) {
          setState(
            ChatMediaGalleryState.idle(
              data: state.data.copyWith(shownRemoved: true),
              message:
                  'The media shown, of message ${shown.messageId} of chat '
                  '$_chatId, was removed',
            ),
          );
          return;
        }
        _place(slice, load: 'refresh', around: shown);
      },
      error: _failedNeighbours,
      name: 'refresh',
      meta: _meta(shown),
    );
  }

  // --- GallerySource --------------------------------------------------------

  @override
  int get count => state.data.count;

  @override
  GalleryItem? itemAt(int index) => switch (state.data.entryAt(index)) {
    final entry? => _items[entry] ??= _galleryItemOf(entry),
    null => null,
  };

  @override
  int? indexOf(Object id) => switch (id) {
    final MediaItemId id => state.data.indexOf(id),
    _ => null,
  };

  /// The entry at the gallery [index], or null while it is not loaded.
  ChatMediaEntry? entryAt(int index) => state.data.entryAt(index);

  /// Whether the viewer's "N of M" counter shows: once the count is known.
  bool get counted => state.data.counted;

  /// The message's run of held entries the entry at [index] is in, for the
  /// viewer's strip.
  GalleryGroup? groupOf(int index) => state.data.groupOf(index);

  /// The id of the entry the viewer shows now.
  @visibleForTesting
  MediaItemId get shown => _shown;

  @override
  void dispose() {
    _history?.removeListener(_onHistory);
    super.dispose();
  }

  GalleryItem _galleryItemOf(ChatMediaEntry entry) {
    final item = entry.item;
    return GalleryItem(
      item.descriptor.key.mediaKey,
      id: item.id,
      kind: switch (ChatMediaFilter.shownAs(item)) {
        MediaItemKind.video => GalleryMediaKind.video,
        MediaItemKind.animation => GalleryMediaKind.animation,
        _ => GalleryMediaKind.photo,
      },
      size: switch (item.descriptor.size) {
        final size? => Size(size.width.toDouble(), size.height.toDouble()),
        null => null,
      },
      hasAudio: false,
      descriptor: item.descriptor.mediaDescriptor,
      downloadContext: downloadContext,
    );
  }

  // --- Helpers --------------------------------------------------------------

  void _place(
    ChatMediaSlice slice, {
    required String load,
    required ChatMediaEntry around,
  }) {
    setState(
      ChatMediaGalleryState.idle(
        data: state.data.copyWith(
          entries: slice.entries,
          skippedBefore: (slice.skippedBefore,),
          skippedAfter: (slice.skippedAfter,),
          paging: true,
          finding: false,
        ),
        message:
            'Media around message ${around.messageId} of chat $_chatId: '
            '${slice.entries.length} of '
            '${slice.fullCount ?? 'a count not known yet'} held',
      ),
    );
    _reportWindow(load, around);
  }

  // A load that ends on processing (an answer dropped) settles to idle.
  Future<void> _settle() async {
    if (!state.isProcessing) return;
    setState(
      ChatMediaGalleryState.idle(
        data: state.data,
        message: 'Media load of chat $_chatId ended without a change',
      ),
    );
  }

  void _settleDropped(String side, ChatMediaEntry edge) => setState(
    ChatMediaGalleryState.idle(
      data: state.data,
      message:
          'The $side media of message ${edge.messageId} of chat $_chatId '
          'were dropped: the window moved',
    ),
  );

  Map<String, Object?> _meta(ChatMediaEntry entry) => {
    'chatId': _chatId,
    'messageId': entry.messageId,
    'filter': _filter?.name,
  };

  void _reportWindow(String load, ChatMediaEntry around) {
    final data = state.data;
    ChatDiagnostics.current.emit(
      ChatEventLevel.debug,
      ChatEventCategory.media,
      ChatMediaViewerOp.viewerWindow,
      correlation: ChatCorrelation(
        chatId: _chatId,
        scrollId: '${around.messageId}',
        mediaItemId: '${around.id}',
      ),
      fields: () => {
        'filter': ?_filter?.name,
        'load': load,
        'skippedBefore': ?data.skippedBefore,
        'loaded': data.entries.length,
        'skippedAfter': ?data.skippedAfter,
      },
    );
  }

  void _reportAlone(String why) {
    final anchor = _anchor;
    ChatDiagnostics.current.emit(
      ChatEventLevel.debug,
      ChatEventCategory.media,
      ChatMediaViewerOp.viewerAlone,
      correlation: ChatCorrelation(
        chatId: _chatId,
        scrollId: '${anchor.messageId}',
        mediaItemId: '${anchor.id}',
      ),
      fields: () => {'why': why, 'items': state.data.entries.length},
    );
  }
}
