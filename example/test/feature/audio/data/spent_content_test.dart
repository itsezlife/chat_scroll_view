/// Which messages played once are over: their content does not come back at
/// the next launch.
///
/// **Seam:** `SpentContent` over a key-value store.
library;

import 'package:chat_scroll_view_example/src/feature/audio/data/spent_content.dart';
import 'package:content_model/content_model.dart';
import 'package:content_model/testing.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  const chat = CachedChatId('ada');

  test('a spent message stays spent at the next launch, one spent before the '
      'storage was read with it', () async {
    final storage = FakeKeyValueStore();
    final first = SpentContent();
    addTearDown(first.dispose);
    await first.load(storage);
    var told = 0;
    first
      ..addListener(() => told++)
      ..add(chat, 7)
      ..add(chat, 7);
    expect(told, 1);
    expect(first.has(chat, 7), isTrue);
    expect(first.has(chat, 8), isFalse);
    expect(first.has(const CachedChatId('bob'), 7), isFalse);
    await pumpEventQueue();

    final next = SpentContent()..add(chat, 9);
    addTearDown(next.dispose);
    expect(next.has(chat, 7), isFalse);
    await next.load(storage);
    expect(next.has(chat, 7), isTrue);
    expect(next.has(chat, 9), isTrue);
  });

  test('a storage that cannot be read leaves what this run spent', () async {
    final spent = SpentContent()..add(chat, 7);
    addTearDown(spent.dispose);
    await spent.load(FakeKeyValueStore()..failure = Exception('no storage'));
    expect(spent.has(chat, 7), isTrue);
  });
}
