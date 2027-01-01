import 'package:chat_ui/chat_ui.dart';
import 'package:content_model/content_model.dart';
import 'package:flutter/foundation.dart';
import 'package:mpx_core/mpx_core.dart'
    show ClipFile, ClipRecogniser, SpeechContext;

/// An item of an open chat, with what is written under it.
typedef TranscribedMedia = ({MediaItem item, String caption});

/// Finds an item of an open chat; null for one that is gone.
typedef TranscribedMediaOf =
    TranscribedMedia? Function(int message, MediaItemId item);

/// The transcripts of the app's chats, one for all of them: a recording is
/// heard on after the chat it was asked in is closed.
///
/// What is asked, kept and shown is [transcripts]'; this finds a recording in
/// the chats that are open.
final class AppTranscription {
  /// Heard by [device], and by [server] where [route] says so; without a
  /// [route] nothing leaves the device. [lend] gives a recording's file, and
  /// what was heard is in [store].
  ///
  /// The recognisers, [store] and [route] are the caller's, and outlive this.
  AppTranscription({
    required ClipRecogniser device,
    required TranscriptStore store,
    required Future<ClipFile> Function(ContentKey key) lend,
    ClipRecogniser? server,
    ValueListenable<TranscriptionRoutePolicy>? route,
  }) : _lend = lend,
       _route = route {
    transcripts = ClipTranscription(
      device: device,
      server: server,
      policy: route?.value ?? TranscriptionRoutePolicy.device,
      store: store,
      recordingOf: _recordingOf,
    );
    route?.addListener(_followRoute);
  }

  /// The words of the chats' voices and round videos, asked for one by one.
  late final ClipTranscription transcripts;

  final Future<ClipFile> Function(ContentKey key) _lend;
  final ValueListenable<TranscriptionRoutePolicy>? _route;
  // The last opened last: one may be open twice.
  final List<_OpenChat> _$chats = [];

  /// Lets the items of [chat] be asked about, [mediaOf] finding each; the
  /// answer closes it. A request goes on without its chat.
  ///
  /// Nothing of an [isSecret] chat leaves the device, by any policy. [title] is
  /// the chat's name, which may be said in it.
  VoidCallback open(
    CachedChatId chat,
    TranscribedMediaOf mediaOf, {
    required bool isSecret,
    String title = '',
  }) {
    final opened = _OpenChat(chat, mediaOf, isSecret: isSecret, title: title);
    _$chats.add(opened);
    return () => _$chats.remove(opened);
  }

  TranscribedRecording? _recordingOf(TranscribedItem item) {
    for (final chat in _$chats.reversed) {
      if (chat.id != item.chat) continue;
      if (chat.mediaOf(item.message, item.item) case (
        item: final media,
        :final caption,
      )) {
        final key = media.descriptor.key;
        return TranscribedRecording(
          key: key,
          mimeType:
              media.descriptor.mimeType ??
              (media.kind == MediaItemKind.round ? 'video/mp4' : 'audio/ogg'),
          open: () => _lend(key),
          isSecret: chat.isSecret,
          duration: media.descriptor.duration,
          context: SpeechContext(title: chat.title, caption: caption),
          // What is heard once leaves no copy of its words.
          mayBeKept: !media.lifetime.isLimited,
        );
      }
    }
    return null;
  }

  void _followRoute() => transcripts.policy = _route!.value;

  /// Stops every request.
  void dispose() {
    _route?.removeListener(_followRoute);
    transcripts.dispose();
    _$chats.clear();
  }
}

/// A chat whose items are asked about.
final class _OpenChat {
  const _OpenChat(
    this.id,
    this.mediaOf, {
    required this.isSecret,
    required this.title,
  });

  final CachedChatId id;
  final TranscribedMediaOf mediaOf;
  final bool isSecret;
  final String title;
}
