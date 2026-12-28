import 'package:content_model/content_model.dart';
import 'package:content_model/testing.dart';

void main() {
  const ready = NoticeToneId('bell');
  const pending = NoticeToneId('chime');
  ToneCandidate file(int bytes) => ToneCandidate(
    file: Uri.parse('file:///mine.mp3'),
    name: 'mine.mp3',
    bytes: bytes,
    length: const Duration(seconds: 2),
  );

  ToneCatalogContract.run(() {
    final fake = FakeToneCatalog(
      known: const [
        NoticeTone(id: ready, title: 'Bell', origin: NoticeToneOrigin.builtIn),
        NoticeTone(
          id: pending,
          title: 'Chime',
          origin: NoticeToneOrigin.system,
        ),
      ],
      pending: const {pending},
    );
    return ToneCatalogHarness(
      catalog: fake,
      ready: ready,
      pending: pending,
      accepted: file(1000),
      refused: (file(200 * 1024), ToneRefusal.tooLarge),
      bring: fake.bring,
      setFailing: ({required failing}) =>
          fake.failure = failing ? Exception('offline') : null,
      close: fake.dispose,
    );
  });
}
