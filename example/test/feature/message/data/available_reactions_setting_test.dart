/// The server's last answer of which reactions there are, as the device
/// keeps it.
///
/// **Seam:** [AvailableReactionsSetting.declaration] over a key-value store.
/// The namespace, key and text are literals: they are what is on users'
/// devices.
library;

import 'package:chat_scroll_view_example/src/common/model/available_reactions.dart';
import 'package:chat_scroll_view_example/src/feature/message/data/available_reactions_setting.dart';
import 'package:content_model/content_model.dart';
import 'package:content_model/testing.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  const thumb = Reaction.emoji('👍');
  const heart = Reaction.emoji('❤️');
  const custom = Reaction.custom(ContentKey.document('cat'));

  late FakeKeyValueStore storage;

  setUp(() => storage = FakeKeyValueStore());

  Future<AvailableReactions> read() async {
    final setting = await AvailableReactionsSetting.declaration.load(storage);
    addTearDown(setting.dispose);
    return setting.value.value;
  }

  Future<void> stored(String text) => storage.write(
    'available_reactions',
    'last_answer',
    StoredValue(text, version: 1),
  );

  test('nothing kept is no reactions', () async {
    expect(await read(), AvailableReactions.none);
  });

  test('is written in the server\'s order and read back', () async {
    final setting = await AvailableReactionsSetting.declaration.load(storage);
    addTearDown(setting.dispose);
    await setting.set(AvailableReactions(const [heart, thumb]));

    expect(
      (await storage.read('available_reactions', 'last_answer'))?.value,
      '["unicode:2764-FE0F","unicode:1F44D"]',
    );
    expect((await read()).order, [heart, thumb]);
  });

  test('an entry that names no emoji is left out, the rest kept', () async {
    await stored('["unicode:1F44D","new-kind:7",4,"document:cat"]');
    expect((await read()).order, [thumb]);
  });

  for (final text in ['', 'not json', '{"v":2}', 'null']) {
    test('a record that is no list ("$text") is as nothing kept', () async {
      await stored(text);
      expect(await read(), AvailableReactions.none);
    });
  }

  test('names each emoji once and no custom one, whatever it is given', () {
    final available = AvailableReactions(const [thumb, custom, heart, thumb]);
    expect(available.order, [thumb, heart]);
    expect(available.contains(heart), isTrue);
    expect(available.contains(custom), isFalse);
    expect(available, AvailableReactions(const [thumb, heart]));
    expect(available, isNot(AvailableReactions(const [heart, thumb])));
  });
}
