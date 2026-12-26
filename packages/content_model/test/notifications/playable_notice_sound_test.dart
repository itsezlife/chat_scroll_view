import 'package:content_model/content_model.dart';
import 'package:content_model/testing.dart';
import 'package:test/test.dart';

void main() {
  const bell = NoticeToneId('bell');
  const chime = NoticeToneId('chime');
  const gone = NoticeToneId('gone');

  group('what a choice plays (V-50, N-14)', () {
    late FakeToneCatalog catalog;

    setUp(() async {
      catalog = FakeToneCatalog(
        known: const [
          NoticeTone(id: bell, title: 'Bell', origin: NoticeToneOrigin.account),
          NoticeTone(
            id: chime,
            title: 'Chime',
            origin: NoticeToneOrigin.account,
          ),
        ],
        pending: const {chime},
      );
      addTearDown(catalog.dispose);
      await catalog.load();
    });

    for (final (name, sound, expected) in [
      (
        'the default',
        const NoticeSound.standard(volume: 0.5),
        const PlayableNoticeSound.standard(volume: 0.5),
      ),
      ('none', const NoticeSound.none(), const PlayableNoticeSound.silence()),
      (
        'a tone at no volume',
        const NoticeSound.tone(bell, volume: 0),
        const PlayableNoticeSound.silence(),
      ),
      (
        'a tone',
        const NoticeSound.tone(bell, volume: 0.5),
        PlayableNoticeSound.file(FakeToneCatalog.fileOf(bell), volume: 0.5),
      ),
      (
        'a tone not on the device yet: the default',
        const NoticeSound.tone(chime, volume: 0.5),
        const PlayableNoticeSound.standard(volume: 0.5),
      ),
      (
        'a missing tone: the default',
        const NoticeSound.tone(gone),
        const PlayableNoticeSound.standard(),
      ),
    ]) {
      test(name, () async {
        expect(await PlayableNoticeSound.of(sound, catalog), expected);
      });
    }

    test('a tone whose catalogue fails: the default', () async {
      final told = RecordingDiagnostics.install();
      catalog.failure = Exception('offline');

      expect(
        await PlayableNoticeSound.of(const NoticeSound.tone(bell), catalog),
        const PlayableNoticeSound.standard(),
      );
      expect(
        told.whereOp(ToneCatalogOp.resolveFailed).single.error,
        isException,
      );
    });

    test('a tone not on the device is asked for, and plays the next '
        'time', () async {
      const sound = NoticeSound.tone(chime);
      await PlayableNoticeSound.of(sound, catalog);
      expect(catalog.resolved, [chime]);
      catalog.bring(chime);

      expect(
        await PlayableNoticeSound.of(sound, catalog),
        PlayableNoticeSound.file(FakeToneCatalog.fileOf(chime)),
      );
    });
  });
}
