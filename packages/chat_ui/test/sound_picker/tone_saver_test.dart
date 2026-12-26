/// "Save for notifications" of a message: when it is offered, that it agrees
/// with an upload in the picker on every file, and saving.
///
/// **Seam:** `ToneSaver`, against `SoundPickerController.add`, over
/// `FakeToneCatalog`.
library;

import 'package:chat_ui/chat_ui.dart';
import 'package:content_model/content_model.dart';
import 'package:content_model/testing.dart';
import 'package:flutter_test/flutter_test.dart';

ToneCandidate _file(
  String name, {
  String? mimeType,
  int bytes = 100 * 1024,
  Duration? length = const Duration(seconds: 5),
}) => ToneCandidate(
  file: Uri(scheme: 'fake', path: name),
  name: name,
  bytes: bytes,
  length: length,
  mimeType: mimeType,
);

final List<ToneCandidate> _files = [
  _file('at the limits.mp3'),
  _file('no extension', mimeType: 'audio/mpeg'),
  _file('voice.ogg', mimeType: 'audio/ogg'),
  _file('song.m4a', mimeType: 'audio/x-m4a'),
  _file('sound.wav'),
  _file('notes.txt', mimeType: 'text/plain'),
  _file('unknown'),
  _file('one byte over.mp3', bytes: 100 * 1024 + 1),
  _file('a bit over.mp3', length: const Duration(milliseconds: 5001)),
  _file('empty.mp3', length: Duration.zero),
  _file('unread.mp3', length: null),
];

const Map<String, ToneRules> _rules = {
  'android': ToneRules.android,
  'ios': ToneRules.ios,
  'desktop': ToneRules.desktop,
  'web': ToneRules.web,
};

List<NoticeTone> _saved(int count) => [
  for (var i = 0; i < count; i++)
    NoticeTone(
      id: NoticeToneId('own-$i'),
      title: 'Own $i',
      origin: NoticeToneOrigin.account,
    ),
];

void main() {
  FakeToneCatalog catalogOf(
    ToneRules rules, [
    List<NoticeTone> known = const [],
  ]) {
    final catalog = FakeToneCatalog(rules: rules, known: known);
    addTearDown(catalog.dispose);
    return catalog;
  }

  group('N-10 N-11 the menu and the upload agree', () {
    for (final MapEntry(key: name, value: rules) in _rules.entries) {
      for (final count in const [0, 99, 100]) {
        test('on $name with $count saved, on every file', () async {
          final offered = <String>[];
          final uploaded = <String>[];
          for (final file in _files) {
            final catalog = catalogOf(rules, _saved(count));
            await catalog.load();
            if (ToneSaver(catalog).offers(MessageTone(file))) {
              offered.add(file.name);
            }
            final picker = SoundPickerController(
              catalog: catalog,
              scope: const SoundPickerScope.kind(ChatKind.group),
              policy: const SoundPickerPolicy(),
              sounds: () => const NoticeSounds(),
              onSave: (_) {},
              onPreview: (_) {},
            );
            addTearDown(picker.dispose);
            await pumpEventQueue();
            await picker.add(file);
            if (catalog.tones.value.length > count) uploaded.add(file.name);
          }
          expect(offered, uploaded);
          expect(offered, switch ((name, count)) {
            ('android', _) => [
              'at the limits.mp3',
              'no extension',
              'voice.ogg',
              'song.m4a',
            ],
            ('web', _) || (_, 100) => isEmpty,
            _ => ['at the limits.mp3', 'no extension'],
          });
        });
      }
    }
  });

  group('N-11 it is not offered', () {
    final fits = _file('fits.mp3');
    const id = NoticeToneId('own-0');

    test('for a view-once item, nor for a protected one', () async {
      final catalog = catalogOf(ToneRules.ios);
      final saver = ToneSaver(catalog);
      final once = MessageTone(fits, isViewOnce: true);
      final kept = MessageTone(fits, isProtected: true);
      expect(saver.offers(MessageTone(fits)), isTrue);
      expect(saver.offers(once), isFalse);
      expect(saver.offers(kept), isFalse);
      expect(await saver.save(once), isNull);
      expect(await saver.save(kept), isNull);
      expect(catalog.offered, isEmpty);
    });

    test('while the host does not allow it, asked each time', () async {
      final catalog = catalogOf(ToneRules.ios);
      var allowed = false;
      final saver = ToneSaver(catalog, isAllowed: () => allowed);
      expect(saver.offers(MessageTone(fits)), isFalse);
      expect(await saver.save(MessageTone(fits)), isNull);
      expect(catalog.offered, isEmpty);
      allowed = true;
      expect(saver.offers(MessageTone(fits)), isTrue);
    });

    test('once it is a tone already', () async {
      final catalog = catalogOf(ToneRules.ios, _saved(1));
      await catalog.load();
      final saver = ToneSaver(catalog);
      expect(saver.offers(MessageTone(fits, id: id)), isFalse);
      expect(await saver.save(MessageTone(fits, id: id)), isNull);
      expect(
        saver.offers(MessageTone(fits, id: const NoticeToneId('new'))),
        isTrue,
      );
    });
  });

  group('N-11 saving', () {
    final fits = MessageTone(_file('fits.mp3'));

    test('puts the tone in the catalogue', () async {
      final catalog = catalogOf(ToneRules.ios);
      final saved = await ToneSaver(catalog).save(fits);
      expect(saved, ToneSaving.saved(catalog.tones.value.single));
      expect(catalog.offered, [fits.file]);
    });

    test('one that no longer fits says why', () async {
      final catalog = catalogOf(ToneRules.ios, _saved(100));
      final saver = ToneSaver(catalog);
      // The list was not here yet as the menu opened.
      expect(saver.offers(fits), isTrue);
      expect(
        await saver.save(fits),
        const ToneSaving.failed(
          SoundPickerNotice.refused(ToneRefusal.tooMany, ToneRules.ios),
        ),
      );
    });

    test(
      'that cannot reach the host says so, and can be tried again',
      () async {
        final told = RecordingDiagnostics.install();
        final catalog = catalogOf(ToneRules.ios)..failure = Exception();
        final saver = ToneSaver(catalog);
        expect(
          await saver.save(fits),
          const ToneSaving.failed(SoundPickerNotice.addFailed()),
        );
        expect(told.whereOp(ToneCatalogOp.addFailed).single.error, isException);
        catalog.failure = null;
        expect(await saver.save(fits), isA<ToneSaving$Saved>());
      },
    );

    test('a burst of taps saves one', () async {
      final catalog = catalogOf(ToneRules.ios)..gate.pause();
      final saver = ToneSaver(catalog);
      final burst = [for (var i = 0; i < 5; i++) saver.save(fits)];
      catalog.gate.resume();
      final came = await burst.wait;
      expect(came.nonNulls, hasLength(1));
      expect(catalog.tones.value, hasLength(1));
    });
  });
}
