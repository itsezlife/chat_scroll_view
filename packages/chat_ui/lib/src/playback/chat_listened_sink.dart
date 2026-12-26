import 'dart:async';

import 'package:chat_ui/src/playback/chat_playback_entry.dart';
import 'package:content_model/content_model.dart';
import 'package:mpx_core/mpx_core.dart' show SoundKind, SoundPlatform;
import 'package:mpx_player/mpx_player.dart';

/// The other incoming messages with the media of [entry] that nobody opened
/// yet.
typedef ChatPlaybackCopiesOf =
    Iterable<OpenedMessage> Function(ChatPlaybackEntry entry);

/// Tells a chat's "content opened" flag what the shared player played.
///
/// Which moment of a play counts, and what it does, is the
/// [ContentOpenedPolicy] of [opened]: a preset per platform, or the host's
/// own. An item that is of no chat ([ChatPlaybackEntry.of]) is let be.
final class ChatListenedSink implements PlaybackListenedSink {
  /// Passes the plays of [kinds] on to [opened]. [copiesOf] is asked where the
  /// policy opens the copies of a message too.
  const ChatListenedSink(
    this.opened, {
    this.copiesOf,
    this.kinds = const {SoundKind.voiceMessage, SoundKind.roundMessage},
  });

  /// When a play on [platform] opens a message, unless the host has a rule of
  /// its own.
  static ContentOpenedPolicy policyOf(SoundPlatform platform) =>
      switch (platform) {
        SoundPlatform.android => ContentOpenedPolicy.android,
        SoundPlatform.ios => ContentOpenedPolicy.ios,
        SoundPlatform.desktop => ContentOpenedPolicy.desktop,
        SoundPlatform.web => ContentOpenedPolicy.web,
      };

  /// The flag, on the device and at the server.
  final ContentOpened opened;

  /// Finds the copies of a message; null for none.
  final ChatPlaybackCopiesOf? copiesOf;

  /// What has the flag.
  final Set<SoundKind> kinds;

  @override
  void reached(PlaybackItem item, PlaybackMoment moment) {
    if (!kinds.contains(item.kind)) return;
    final entry = ChatPlaybackEntry.of(item);
    if (entry == null) return;
    unawaited(
      opened.reached(
        switch (moment) {
          PlaybackMoment.asked => ContentOpenedMoment.asked,
          PlaybackMoment.playing => ContentOpenedMoment.playing,
          PlaybackMoment.progressed => ContentOpenedMoment.progressed,
        },
        (chat: entry.chat, id: entry.messageId),
        incoming: entry.isIncoming,
        opened: entry.isOpened,
        copies: copiesOf?.call(entry) ?? const [],
      ),
    );
  }
}
