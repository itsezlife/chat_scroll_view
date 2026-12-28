/// A recording in the forms the outbox takes it.
///
/// **Seam:** `OutgoingRecording.of`.
library;

import 'package:chat_scroll_view_example/src/common/model/outgoing_payload.dart';
import 'package:chat_scroll_view_example/src/common/model/outgoing_source.dart';
import 'package:chat_scroll_view_example/src/feature/audio/data/outgoing_recording.dart';
import 'package:content_model/content_model.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mpx_core/mpx_core.dart';
import 'package:mpx_transfer/mpx_transfer.dart';

void main() {
  const key = MediaKey.remote('take');
  const length = Duration(seconds: 4);

  for (final (kind, once, filesLast) in const [
    (RecordKind.voice, false, true),
    (RecordKind.voice, true, true),
    (RecordKind.voice, false, false),
    (RecordKind.round, false, true),
    (RecordKind.round, true, false),
  ]) {
    test('${kind.name}${once ? ', played once' : ''}'
        '${filesLast ? '' : ', of a page'}', () {
      final isRound = kind == RecordKind.round;
      final recording = OutgoingRecording.of(
        RecordedTake(
          path: '/recordings/1',
          kind: kind,
          duration: length,
          waveform: const [0, 7, 31],
          viewOnce: once,
        ),
        key: key,
        byteSize: 1200,
        filesLast: filesLast,
      );

      final facts = recording.facts;
      expect(recording.take.kind, facts.kind);
      expect(facts.mediaKey, key);
      expect(facts.byteSize, 1200);
      expect(facts.duration, length);
      expect(facts.lifetime, once ? MediaLifetime.once : MediaLifetime.none);
      expect(facts.mimeType, isRound ? 'video/mp4' : 'audio/ogg');
      expect((
        facts.width,
        facts.height,
        facts.form,
      ), isRound ? (384, 384, MediaForm.video) : (null, null, null));
      expect(
        facts.audio,
        isRound
            ? null
            : AudioDetails.voice(Waveform.fromPeaks(const [0, 7, 31])),
      );
      expect(
        facts.source,
        filesLast ? const OutgoingSource.file('/recordings/1') : null,
      );

      final item = recording.item;
      expect(item.mediaKey, key);
      expect(item.localKey, OutgoingMediaItem.localKeyOf(key));
      if (filesLast) {
        final media = (item.source as PublishSource$Prepared).media;
        expect(
          (media.kind, media.path, media.byteSize, media.isOriginal),
          (
            isRound ? PreparedKind.video : PreparedKind.file,
            '/recordings/1',
            1200,
            true,
          ),
        );
      } else {
        expect(item.source, isA<PublishSource$Remote>());
      }
    });
  }
}
