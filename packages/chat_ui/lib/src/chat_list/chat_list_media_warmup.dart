import 'package:content_assets/content_assets.dart';
import 'package:content_model/content_model.dart';
import 'package:mpx_core/mpx_core.dart';

/// Warms the media of the chat list's top messages ahead of their rows:
/// each thumb's content is told to the media pipeline as its message
/// describes it, and its picture is fetched and decoded at the row thumb's
/// size, at preload priority, once.
///
/// ## Why
///
/// A row's thumb is the newest message's picture. Without a warm-up the row
/// asks for it only when it is built, and content the pipeline has no
/// descriptor for (an item only its chat's messages describe) cannot even
/// show its small preview until that chat is opened. Warmed, the thumb is
/// drawn from the summary alone: its preview from the first frame the
/// pipeline has decoded it for, its picture once fetched.
///
/// ## What it shares with the chat
///
/// The chat's cell of the same item reads the same content: the same key
/// and descriptor, the same decoded preview (the pipeline keeps one per
/// content, for every size), and the bytes the warm-up fetched (the host's
/// fetcher keeps them). It decodes at its own, larger size, as every surface
/// does, and draws the warmed thumb's decode while its own is under way.
///
/// ## Cost
///
/// Only the first [count] chats of the list are warmed: the rows on screen
/// and the next ones a short scroll shows. Rows further down ask for their
/// own thumbs as they are built. The work is preloads
/// (`AssetCacheScope.preload`), which the pipeline serves after everything a
/// surface shows is waiting for, so it never runs ahead of the open chat's
/// media, and pauses while the scope holds preloads (a fling). Missing
/// content downloads only as the scope's auto-download policy allows.
///
/// [update] with the list as it changes: a chat whose thumbs stay the same
/// keeps its warm-up; one whose top message changed is warmed again for the
/// new thumbs; one that left the first [count] gives its warm-up back.
final class ChatListMediaWarmup {
  /// Warms into [scope] at [preset] (the row thumb's,
  /// `ChatListPreviewText.thumbPreset`) the thumbs of the first [count]
  /// chats.
  ChatListMediaWarmup({
    required ContentAssetScope scope,
    required AssetPreset preset,
    this.count = defaultCount,
  }) : assert(count >= 0, 'A warm-up warms no chats or more.'),
       _scope = scope,
       _preset = preset;

  /// The chats warmed by default: a screenful of rows and a little more.
  static const int defaultCount = 20;

  final ContentAssetScope _scope;
  final AssetPreset _preset;

  /// How many chats from the top of the list are warmed.
  final int count;

  // The warmed chats, each by the thumbs it was warmed for and the preloads
  // that hold them.
  final Map<CachedChatId, _Warmed> _warmed = {};
  bool _disposed = false;

  /// Warms the first [count] of [chats] (in list order) that are not warm
  /// for their thumbs yet, and gives back the warm-ups of the chats that
  /// left them or changed their thumbs.
  void update(List<ChatSummary> chats) {
    if (_disposed) return;
    final wanted = <CachedChatId, List<MessagePreviewThumb>>{
      for (final chat in chats.take(count))
        if (chat.topMessage case ChatTopMessage(
          preview: MessagePreview(:final thumbs),
        ) when thumbs.isNotEmpty)
          chat.chat: thumbs,
    };
    for (final id in _warmed.keys.toList()) {
      final kept = wanted[id];
      if (kept == null || !_sameThumbs(_warmed[id]!.thumbs, kept)) {
        _warmed.remove(id)!.release();
      }
    }
    var distance = 0;
    for (final MapEntry(key: id, value: thumbs) in wanted.entries) {
      if (_warmed.containsKey(id)) {
        distance += thumbs.length;
        continue;
      }
      final preloads = <AssetPreload>[];
      for (final thumb in thumbs) {
        // A glyph is never fetched: nothing to warm.
        if (thumb.content is ContentKey$Unicode) continue;
        if (thumb.descriptor?.mediaDescriptor case final media?) {
          _scope.media.know(media);
        }
        preloads.add(
          _scope.media.preload(
            thumb.content.mediaKey,
            _preset.spec,
            stage: AssetPreloadStage.firstFrame,
            distance: distance++,
          ),
        );
      }
      _warmed[id] = _Warmed(thumbs, preloads);
    }
  }

  /// Gives every warm-up back: what was decoded waits in the cache's budget
  /// like any other picture nobody shows. Idempotent.
  void dispose() {
    if (_disposed) return;
    _disposed = true;
    for (final warmed in _warmed.values) {
      warmed.release();
    }
    _warmed.clear();
  }

  static bool _sameThumbs(
    List<MessagePreviewThumb> a,
    List<MessagePreviewThumb> b,
  ) {
    if (a.length != b.length) return false;
    for (var i = 0; i < a.length; i++) {
      if (a[i] != b[i]) return false;
    }
    return true;
  }
}

final class _Warmed {
  _Warmed(this.thumbs, this.preloads);

  final List<MessagePreviewThumb> thumbs;
  final List<AssetPreload> preloads;

  void release() {
    for (final preload in preloads) {
      preload.cancel();
    }
  }
}
