import 'package:chat_ui/src/playback/chat_playback_entry.dart';
import 'package:content_model/content_model.dart';
import 'package:content_model/testing.dart';
import 'package:mpx_player/mpx_player.dart';

/// The chat the tests play in.
const CachedChatId testChat = CachedChatId('7:chat');

/// The voice message [message], an item of its own.
ChatPlaybackEntry voiceEntry(
  int message, {
  String? id,
  bool isIncoming = true,
  bool isOpened = false,
}) => ChatPlaybackEntry(
  chat: testChat,
  messageId: message,
  item: MediaItemFixtures.voice(id: id ?? 'voice-$message'),
  isIncoming: isIncoming,
  isOpened: isOpened,
);

/// The name [entry] has in a player.
PlaybackItemKey keyOf(ChatPlaybackEntry entry) => entry.key;
