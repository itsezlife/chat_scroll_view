/// The language the user was last heard in, over a restart.
///
/// **Seam:** `LastHeardLanguage$Stored` over a fake store.
library;

import 'package:chat_scroll_view_example/src/feature/speech/data/last_heard_language_stored.dart';
import 'package:content_model/content_model.dart';
import 'package:content_model/testing.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mpx_core/mpx_core.dart';

void main() {
  const de = SpokenLanguage('de');
  const uz = SpokenLanguage('uz-Cyrl');
  late FakeKeyValueStore storage;

  LastHeardLanguage$Stored make() {
    final heard = LastHeardLanguage$Stored(storage);
    addTearDown(heard.dispose);
    return heard;
  }

  setUp(() => storage = FakeKeyValueStore());

  test('is there after a restart, and gone once it is taken away', () async {
    final first = make();
    await first.load();
    expect(first.language, isNull);
    first.language = uz;
    expect(first.language, uz);
    await pumpEventQueue();

    final next = make();
    await next.load();
    expect(next.language, uz);
    next.language = null;
    await pumpEventQueue();
    final last = make();
    await last.load();
    expect(last.language, isNull);
  });

  test('heard before the stored one was read, it stays and is kept', () async {
    final first = make();
    await first.load();
    first.language = uz;
    await pumpEventQueue();

    final next = make()..language = de;
    await next.load();
    await pumpEventQueue();
    expect(next.language, de);
    final last = make();
    await last.load();
    expect(last.language, de);
  });

  test('a record nobody can read is none', () async {
    const setting = LastHeardLanguage$Stored.setting;
    await storage.write(
      setting.namespace,
      setting.key,
      const StoredValue('', version: 1),
    );
    final heard = make();
    await heard.load();
    expect(heard.language, isNull);
  });
}
