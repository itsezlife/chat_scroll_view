import 'package:content_model/src/identity/content_descriptor.dart';
import 'package:content_model/src/identity/content_key.dart';
import 'package:content_model/src/media/audio_details.dart';
import 'package:content_model/src/media/media_item.dart';
import 'package:content_model/src/media/media_item_id.dart';
import 'package:content_model/src/media/media_item_kind.dart';
import 'package:content_model/src/media/media_lifetime.dart';
import 'package:content_model/src/media/waveform.dart';

/// Media items of audio with what a server gives at the least for a row to
/// draw before the file is there: the kind, the length, the size and the
/// MIME type, and beside them a voice's waveform, a song's names, and a
/// round video's thumbnail.
abstract final class MediaItemFixtures {
  /// A waveform of a full recording: the peaks climb from 0 to 31 and start
  /// again.
  static final Waveform waveform = Waveform.fromPeaks([
    for (var i = 0; i < Waveform.standardLength; i++) i % 32,
  ]);

  /// A voice message.
  static MediaItem voice({
    String id = 'voice',
    Duration duration = const Duration(seconds: 12),
    Waveform? waveform,
    MediaLifetime lifetime = MediaLifetime.none,
  }) => MediaItem(
    id: MediaItemId(id),
    kind: MediaItemKind.voice,
    lifetime: lifetime,
    audio: AudioDetails.voice(waveform ?? MediaItemFixtures.waveform),
    descriptor: ContentDescriptor(
      key: ContentKey.document(id),
      mimeType: 'audio/ogg',
      byteSize: 48000,
      duration: duration,
    ),
  );

  /// An audio file; without a [title] and a [performer] it has only its
  /// [fileName].
  static MediaItem audio({
    String id = 'audio',
    String? title = 'Morning',
    String? performer = 'The Larks',
    ContentKey? cover,
    String? fileName = 'morning.mp3',
    String mimeType = 'audio/mpeg',
    Duration duration = const Duration(minutes: 3, seconds: 20),
  }) => MediaItem(
    id: MediaItemId(id),
    kind: MediaItemKind.audio,
    audio: AudioDetails.track(title: title, performer: performer, cover: cover),
    descriptor: ContentDescriptor(
      key: ContentKey.document(id),
      mimeType: mimeType,
      byteSize: 3200000,
      fileName: fileName,
      duration: duration,
    ),
  );

  /// A photo.
  static MediaItem photo({
    String id = 'photo',
    MediaLifetime lifetime = MediaLifetime.none,
    bool spoiler = false,
  }) => MediaItem(
    id: MediaItemId(id),
    kind: MediaItemKind.photo,
    lifetime: lifetime,
    spoiler: spoiler,
    descriptor: ContentDescriptor(
      key: ContentKey.document(id),
      mediaForm: MediaForm.still,
      mimeType: 'image/jpeg',
      byteSize: 240000,
      size: const ContentSize(1200, 800),
      thumbnail: ThumbnailRef('thumb:$id'),
    ),
  );

  /// A video with sound.
  static MediaItem video({
    String id = 'video',
    Duration duration = const Duration(seconds: 14),
    MediaLifetime lifetime = MediaLifetime.none,
  }) => MediaItem(
    id: MediaItemId(id),
    kind: MediaItemKind.video,
    lifetime: lifetime,
    descriptor: ContentDescriptor(
      key: ContentKey.document(id),
      mediaForm: MediaForm.video,
      mimeType: 'video/mp4',
      byteSize: 5200000,
      size: const ContentSize(1280, 720),
      duration: duration,
      thumbnail: ThumbnailRef('thumb:$id'),
    ),
  );

  /// A round video message.
  static MediaItem round({
    String id = 'round',
    Duration duration = const Duration(seconds: 8),
    MediaLifetime lifetime = MediaLifetime.none,
  }) => MediaItem(
    id: MediaItemId(id),
    kind: MediaItemKind.round,
    lifetime: lifetime,
    descriptor: ContentDescriptor(
      key: ContentKey.document(id),
      mediaForm: MediaForm.video,
      mimeType: 'video/mp4',
      byteSize: 900000,
      size: const ContentSize(400, 400),
      duration: duration,
      thumbnail: ThumbnailRef('thumb:$id'),
    ),
  );
}
