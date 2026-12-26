/// What the shared player gets of a chat's voice, round video or music.
library;

import 'package:chat_ui/chat_ui.dart';
import 'package:content_model/content_model.dart';
import 'package:content_model/testing.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mpx_core/mpx_core.dart';
import 'package:mpx_player/mpx_player.dart';

import 'playback_entries.dart';

void main() {
  ChatPlaybackEntry entryOf(MediaItem item, {String? owner}) =>
      ChatPlaybackEntry(chat: testChat, messageId: 5, item: item, owner: owner);

  test('an item is named by its owner and its media id, not its message', () {
    final item = MediaItemFixtures.voice(id: 'a');
    final entry = entryOf(item);
    expect(entry.key, PlaybackItemKey(testChat, '${item.id}'));
    expect(MediaItemId.parse(entry.key.id), item.id);
    expect(entryOf(item, owner: 'account 2').key.owner, 'account 2');
    expect(voiceEntry(9, id: 'a').key, entry.key);
  });

  for (final (item, kind) in [
    (MediaItemFixtures.voice(), SoundKind.voiceMessage),
    (MediaItemFixtures.round(), SoundKind.roundMessage),
    (MediaItemFixtures.audio(), SoundKind.music),
  ]) {
    test('${item.kind} plays as $kind, from its descriptor', () {
      final played = entryOf(item).toItem()!;
      expect(played.kind, kind);
      expect(played.media, MediaKey.remote(item.id.toString().split(':').last));
      expect(played.mimeType, item.descriptor.mimeType);
      expect(played.duration, item.descriptor.duration);
      expect(played.needsWhole, isFalse);
    });
  }

  test('a file without a type gets that of its kind', () {
    MediaItem bare(MediaItemKind kind) => MediaItem(
      id: const MediaItemId('a'),
      kind: kind,
      descriptor: const ContentDescriptor(key: ContentKey.document('a')),
    );
    expect(entryOf(bare(MediaItemKind.voice)).toItem()!.mimeType, 'audio/ogg');
    expect(entryOf(bare(MediaItemKind.audio)).toItem()!.mimeType, 'audio/mpeg');
    expect(entryOf(bare(MediaItemKind.round)).toItem()!.mimeType, 'video/mp4');
  });

  test('a picture, and what can be opened only once, is no item of it', () {
    final photo = MediaItem(
      id: const MediaItemId('p'),
      kind: MediaItemKind.photo,
      descriptor: const ContentDescriptor(key: ContentKey.document('p')),
    );
    expect(entryOf(photo).toItem(), isNull);
    final once = MediaItemFixtures.voice(lifetime: MediaLifetime.once);
    expect(entryOf(once).toItem(), isNull);
  });

  test('what was opened, and the own message, counts as listened to', () {
    expect(voiceEntry(1).toItem()!.isListened, isFalse);
    expect(voiceEntry(1, isOpened: true).toItem()!.isListened, isTrue);
    expect(voiceEntry(1, isIncoming: false).toItem()!.isListened, isTrue);
  });

  test('a playing item leads back to its message', () {
    final entry = voiceEntry(3);
    expect(ChatPlaybackEntry.of(entry.toItem()!), entry);
    const foreign = PlaybackItem(
      key: PlaybackItemKey('x', 'y'),
      kind: SoundKind.music,
      media: MediaKey.remote('z'),
      mimeType: 'audio/mpeg',
    );
    expect(ChatPlaybackEntry.of(foreign), isNull);
  });
}
