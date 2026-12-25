import 'dart:async';

import 'package:chat_scroll_view/chat_scroll_view.dart';
import 'package:chat_scroll_view_example/src/common/model/chat_message.dart';
import 'package:content_assets/content_assets.dart' show ContentDescriptorMedia;
import 'package:content_model/content_model.dart';
import 'package:mpx_core/mpx_core.dart' show MediaKey;

/// The example's diagnostics ops for a chat's open (category `navigation`).
enum ChatOpenOp implements DiagnosticOp {
  /// The window a chat opens at is ready to show (info): `ms` since the open
  /// began, `media` the media items of its rows, `previews` how many of
  /// their previews were decoded before it showed (each such cell draws its
  /// preview on the first frame it is laid out), `late` whether the deadline
  /// ended the wait first. At warning, with the error, when the read or the
  /// warm failed: the chat opens all the same.
  firstWindow,
}

/// A message source that reads the rows a chat opens at as from the
/// device's own store: no network latency, nothing spawned, so they are in
/// hand before the chat shows.
abstract interface class ChatOpenWindowSource {
  /// Of a source with nothing of its own on the device: it reads no rows, and
  /// the chat shows as its data arrives.
  static const ChatOpenWindowSource none = _$NoWindow();

  /// The messages of `[fromId, toId]` (sparse: only those that exist), as
  /// the chat holds them now. The viewport's first fetch after it is
  /// answered as locally.
  Future<List<IChatMessage>> openWindow(int fromId, int toId);
}

final class _$NoWindow implements ChatOpenWindowSource {
  const _$NoWindow();

  @override
  Future<List<IChatMessage>> openWindow(int fromId, int toId) async => const [];
}

/// Makes the window a chat opens at ready before the chat shows: its rows
/// are read ([ChatOpenWindowSource.openWindow]) and the previews of their
/// media decoded, so each media cell draws its blurred preview on the first
/// frame it is laid out, as a client that keeps a photo's small preview in
/// the message draws it with the row. Without it the first frames after a
/// cold start painted the cells empty while each preview was read and
/// decoded on its own.
///
/// Bounded: a [deadline] ends the wait, so a slow disk never holds the
/// chat; previews still decoding then serve the cells once they land.
abstract final class ChatOpenWindow {
  /// The rows on each side of the anchor whose media is warmed: about a
  /// screen of rows either way, the most a tall phone shows at an open.
  static const int rowsAround = 24;

  /// The longest the open waits for the window and its previews.
  static const Duration deadline = Duration(milliseconds: 250);

  /// Reads the rows around [anchor] from [source] and decodes their media's
  /// previews through [warmPreviews] (which answers how many are decoded),
  /// within [deadline], then journals the open ([ChatOpenOp.firstWindow]),
  /// timed by [sinceOpen].
  static Future<void> prepare({
    required ChatOpenWindowSource source,
    required int anchor,
    required Future<int> Function(Iterable<MediaKey> keys) warmPreviews,
    required Stopwatch sinceOpen,
    ChatCorrelation correlation = ChatCorrelation.none,
    Duration deadline = ChatOpenWindow.deadline,
  }) async {
    var media = 0;
    var previews = 0;
    var late = false;
    Object? error;
    StackTrace? stackTrace;
    Future<void> warm() async {
      final messages = await source.openWindow(
        anchor - rowsAround,
        anchor + rowsAround,
      );
      final keys = _mediaKeysOf(messages);
      if (keys.isEmpty) return;
      media = keys.length;
      previews = await warmPreviews(keys);
    }

    try {
      await warm().timeout(deadline);
    } on TimeoutException {
      late = true;
    } on Object catch (failed, trace) {
      // A read that fails does not fail the open: the viewport fetches the
      // rows itself, and their cells show their previews as they decode.
      (error, stackTrace) = (failed, trace);
    }
    ChatDiagnostics.current.emit(
      error == null ? ChatEventLevel.info : ChatEventLevel.warning,
      ChatEventCategory.navigation,
      ChatOpenOp.firstWindow,
      correlation: correlation,
      error: error,
      stackTrace: stackTrace,
      fields: () => {
        'ms': sinceOpen.elapsedMilliseconds,
        'media': media,
        'previews': previews,
        'late': late,
      },
    );
  }

  static List<MediaKey> _mediaKeysOf(List<IChatMessage> messages) => [
    for (final message in messages)
      for (final item in message.media)
        if (item.descriptor.mediaDescriptor case final descriptor?)
          descriptor.key,
  ];
}
