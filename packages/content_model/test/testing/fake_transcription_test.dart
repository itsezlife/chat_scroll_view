import 'package:content_model/content_model.dart';
import 'package:content_model/testing.dart';
import 'package:test/test.dart';

void main() {
  const chat = CachedChatId('chat.a');
  const item = (chat: chat, message: 1, item: MediaItemId('v1'));

  TranscriptionContract.run(() {
    final fake = FakeTranscription();
    return TranscriptionHarness(
      transcription: fake,
      item: item,
      other: (chat: chat, message: 2, item: const MediaItemId('v1')),
      setAccess: fake.setAccess,
      hear: fake.hear,
      fail: fake.fail,
      download: fake.download,
      requests: () => fake.languages,
      close: fake.dispose,
    );
  });

  test('FakeTranscription starts a kept transcript as done', () {
    final fake = FakeTranscription()..restore(item, 'kept');
    addTearDown(fake.dispose);

    fake.transcribe(item);

    expect(fake.stateOf(item).value, const TranscriptionState.done('kept'));
    expect(fake.requests, isEmpty);
  });
}
