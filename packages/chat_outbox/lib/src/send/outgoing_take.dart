import 'package:chat_outbox/src/send/outgoing_send_item.dart';
import 'package:content_model/content_model.dart';
import 'package:flutter/foundation.dart';

/// How far a take's file is written, for a reader that starts before it is
/// whole.
///
/// The bytes up to [bytes] do not change any more.
@immutable
final class OutgoingFileGrowth {
  /// Written up to byte [bytes], and still growing.
  const OutgoingFileGrowth.written(this.bytes) : isFinished = false;

  /// Whole, at [bytes] bytes.
  const OutgoingFileGrowth.finished(this.bytes) : isFinished = true;

  /// How many bytes stand.
  final int bytes;

  /// Whether the file is whole.
  final bool isFinished;

  @override
  bool operator ==(Object other) =>
      other is OutgoingFileGrowth &&
      other.bytes == bytes &&
      other.isFinished == isFinished;

  @override
  int get hashCode => Object.hash(bytes, isFinished);

  @override
  String toString() =>
      'OutgoingFileGrowth.${isFinished ? 'finished' : 'written'}($bytes)';
}

/// The file of an [OutgoingTake]: whole, or still being written.
@immutable
sealed class OutgoingTakeFile {
  const OutgoingTakeFile._(this.path);

  /// The whole file at [path], [byteSize] bytes long.
  const factory OutgoingTakeFile.finished(
    String path, {
    required int byteSize,
  }) = OutgoingTakeFile$Finished;

  /// The file at [path], written as far as [growth] says.
  ///
  /// Its upload is the host's sender's: the job has nothing of it to
  /// upload, and the sender reads the file from
  /// `OutgoingSendRequest.growing` as it grows.
  const factory OutgoingTakeFile.growing(
    String path,
    ValueListenable<OutgoingFileGrowth> growth,
  ) = OutgoingTakeFile$Growing;

  /// Where the file is.
  final String path;

  /// How many bytes it has, or null while it grows.
  int? get byteSize;
}

/// [OutgoingTakeFile.finished].
final class OutgoingTakeFile$Finished extends OutgoingTakeFile {
  /// See [OutgoingTakeFile.finished].
  const OutgoingTakeFile$Finished(super.path, {required this.byteSize})
    : super._();

  @override
  final int byteSize;

  @override
  String toString() => 'OutgoingTakeFile.finished($byteSize)';
}

/// [OutgoingTakeFile.growing].
final class OutgoingTakeFile$Growing extends OutgoingTakeFile {
  /// See [OutgoingTakeFile.growing].
  const OutgoingTakeFile$Growing(super.path, this.growth) : super._();

  /// How far it is written.
  final ValueListenable<OutgoingFileGrowth> growth;

  @override
  int? get byteSize {
    final OutgoingFileGrowth(:bytes, :isFinished) = growth.value;
    return isFinished ? bytes : null;
  }

  @override
  String toString() => 'OutgoingTakeFile.growing(${growth.value})';
}

/// A recording to send: a voice message or a round video, as the host's
/// recorder made it.
///
/// `ChatOutbox.sendTake` sends it as one message with one item, and
/// [itemOf] is that item, of the same types as one the server sends, so the
/// provisional row draws as the sent one will.
@immutable
final class OutgoingTake {
  /// A voice message in [file], [duration] long; without a [waveform] its
  /// row draws a flat one.
  const OutgoingTake.voice({
    required this.file,
    required this.duration,
    this.waveform,
    this.lifetime = MediaLifetime.none,
    this.mimeType,
  }) : kind = MediaItemKind.voice,
       size = null;

  /// A round video in [file], [duration] long and [size] in pixels.
  const OutgoingTake.round({
    required this.file,
    required this.duration,
    this.size,
    this.lifetime = MediaLifetime.none,
    this.mimeType,
  }) : kind = MediaItemKind.round,
       waveform = null;

  /// [MediaItemKind.voice] or [MediaItemKind.round].
  final MediaItemKind kind;

  /// The recording.
  final OutgoingTakeFile file;

  /// How long it is.
  final Duration duration;

  /// A voice message's loudness profile.
  final Waveform? waveform;

  /// A round video's size in pixels.
  final ContentSize? size;

  /// How long it can be heard or seen once opened: [MediaLifetime.once] for
  /// a view-once one.
  final MediaLifetime lifetime;

  /// The file's MIME type, when the recorder says it.
  final String? mimeType;

  /// The media item [id] this take is in its message, its content under
  /// [key].
  MediaItem itemOf(MediaItemId id, ContentKey key) => MediaItem(
    id: id,
    kind: kind,
    lifetime: lifetime,
    audio: switch (waveform) {
      final waveform? => AudioDetails.voice(waveform),
      null => null,
    },
    descriptor: ContentDescriptor(
      key: key,
      mediaForm: kind == MediaItemKind.round
          ? MediaForm.video
          : MediaForm.unknown,
      size: size,
      byteSize: file.byteSize,
      duration: duration,
      mimeType: mimeType,
    ),
  );

  @override
  String toString() => 'OutgoingTake($kind, $duration, $file)';
}

/// The host's [OutgoingSendItem] for a take: the keys it is cached under and
/// its finished file as a source. A growing file has no source for the
/// engine yet, so the outbox takes only the keys of its answer.
typedef OutgoingTakeResolver = OutgoingSendItem Function(OutgoingTake take);
