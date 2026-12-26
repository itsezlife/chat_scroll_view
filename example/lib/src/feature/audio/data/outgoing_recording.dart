import 'package:chat_outbox/chat_outbox.dart'
    show OutgoingSendItem, OutgoingTake, OutgoingTakeFile;
import 'package:chat_scroll_view_example/src/common/model/outgoing_payload.dart';
import 'package:chat_scroll_view_example/src/common/model/outgoing_source.dart';
import 'package:content_model/content_model.dart';
import 'package:meta/meta.dart';
import 'package:mpx_core/mpx_core.dart';
import 'package:mpx_transfer/mpx_transfer.dart' show PublishSource;

/// A finished recording in the forms the outbox takes it.
@immutable
final class OutgoingRecording {
  /// [take], a file of [byteSize] bytes, as the media [key].
  ///
  /// [filesLast]: whether the recording is a file of the device, which
  /// outlives the app's run. A page's object is none, and is found by the
  /// page's own record.
  factory OutgoingRecording.of(
    RecordedTake take, {
    required MediaKey key,
    required int byteSize,
    required bool filesLast,
  }) {
    final isRound = take.kind == RecordKind.round;
    final lifetime = take.viewOnce ? MediaLifetime.once : MediaLifetime.none;
    final file = OutgoingTakeFile.finished(take.path, byteSize: byteSize);
    final waveform = Waveform.fromPeaks(take.waveform);
    final outgoing = isRound
        ? OutgoingTake.round(
            file: file,
            duration: take.duration,
            size: const ContentSize(roundSide, roundSide),
            lifetime: lifetime,
            mimeType: 'video/mp4',
          )
        : OutgoingTake.voice(
            file: file,
            duration: take.duration,
            waveform: waveform,
            lifetime: lifetime,
            mimeType: 'audio/ogg',
          );
    return OutgoingRecording._(
      take: outgoing,
      facts: OutgoingMediaItem(
        mediaKey: key,
        kind: outgoing.kind,
        width: isRound ? roundSide : null,
        height: isRound ? roundSide : null,
        byteSize: byteSize,
        duration: take.duration,
        mimeType: outgoing.mimeType,
        form: isRound ? MediaForm.video : null,
        audio: isRound ? null : AudioDetails.voice(waveform),
        lifetime: lifetime,
        source: filesLast ? OutgoingSource.file(take.path) : null,
      ),
      item: OutgoingSendItem(
        localKey: OutgoingMediaItem.localKeyOf(key),
        mediaKey: key,
        source: filesLast
            ? PublishSource.prepared(
                PreparedMedia(
                  kind: isRound ? PreparedKind.video : PreparedKind.file,
                  path: take.path,
                  isOriginal: true,
                  byteSize: byteSize,
                  mimeType: outgoing.mimeType,
                  duration: take.duration,
                  hasAudio: true,
                ),
              )
            : const PublishSource.remote(),
      ),
    );
  }

  const OutgoingRecording._({
    required this.take,
    required this.facts,
    required this.item,
  });

  /// The side of the square the recorder writes for a round video.
  static const int roundSide = 384;

  /// What the outbox sends.
  final OutgoingTake take;

  /// What the message says of it.
  final OutgoingMediaItem facts;

  /// Where its bytes come from.
  final OutgoingSendItem item;
}
