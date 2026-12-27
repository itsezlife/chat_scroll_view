/// How often a hint was shown, over a restart.
///
/// **Seam:** `HintCounts` over a key-value store.
library;

import 'package:chat_scroll_view_example/src/feature/audio/data/hint_counts.dart';
import 'package:chat_ui/chat_ui.dart' show PlayerBarHintRecord, ViewOnceKind;
import 'package:chat_ui/testing.dart';
import 'package:content_model/content_model.dart' show StoredValue;
import 'package:content_model/testing.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mpx_core/mpx_core.dart' show RecordHint;

void main() {
  final hint = RecordHint.values.first;
  late FakeKeyValueStore storage;
  setUp(() => storage = FakeKeyValueStore());

  Future<HintCounts> launch() async {
    final hints = HintCounts();
    await hints.load(storage);
    return hints;
  }

  ViewOnceHintStoreContract.run(launch);

  test('every count is there at the next launch', () async {
    (await launch())
      ..keepRecording(hint, 2)
      ..shown(kind: ViewOnceKind.round, isIncoming: true)
      ..shown(kind: ViewOnceKind.round, isIncoming: true)
      ..playerBar = const PlayerBarHintRecord(taps: 5, shown: 1);
    await pumpEventQueue();

    final next = await launch();
    expect(next.ofRecording(hint), 2);
    expect(next.timesOf(kind: ViewOnceKind.round, isIncoming: true), 2);
    expect(next.timesOf(kind: ViewOnceKind.voice, isIncoming: true), 0);
    expect(next.playerBar, const PlayerBarHintRecord(taps: 5, shown: 1));
  });

  test('one counted before the read does not count down', () async {
    (await launch()).keepRecording(hint, 3);
    await pumpEventQueue();
    final next = HintCounts()..keepRecording(hint, 1);
    await next.load(storage);
    expect(next.ofRecording(hint), 3);
  });

  test('a record that does not read counts from nothing', () async {
    final diagnostics = RecordingDiagnostics.install();
    (await launch()).keepRecording(hint, 3);
    await pumpEventQueue();
    await storage.write(
      'hint_counts',
      'counts',
      const StoredValue('[1', version: 1),
    );
    expect((await launch()).ofRecording(hint), 0);
    expect(diagnostics.events, hasLength(1));
  });
}
