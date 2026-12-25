/// What the chat list keeps on the device: the values until the user
/// chooses, and each choice a record of its own.
library;

import 'package:chat_scroll_view/chat_scroll_view.dart' show ChatSwipeAction;
import 'package:chat_scroll_view_example/src/common/storage/stored_setting.dart';
import 'package:chat_scroll_view_example/src/feature/chat_list/data/chat_list_settings.dart';
import 'package:content_model/testing.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  late FakeKeyValueStore storage;

  setUp(() => storage = FakeKeyValueStore());

  Future<StoredSetting<T>> load<T>(SettingDeclaration<T> declaration) async {
    final setting = await declaration.load(storage);
    addTearDown(setting.dispose);
    return setting;
  }

  test("the platform's swipe action, a pinned archive and no hint shown, "
      'until the user chooses', () async {
    expect((await load(ChatListSettings.swipeAction)).value.value, isNull);
    expect((await load(ChatListSettings.archiveHidden)).value.value, isFalse);
    expect(
      (await load(ChatListSettings.archiveHintShown)).value.value,
      isFalse,
    );
    expect(
      (await load(ChatListSettings.archiveHelpShown)).value.value,
      isFalse,
    );
  });

  test('each choice is kept as a record of its own', () async {
    await (await load(ChatListSettings.swipeAction)).set(ChatSwipeAction.mute);
    await (await load(ChatListSettings.archiveHidden)).set(true);
    await (await load(ChatListSettings.archiveHelpShown)).set(true);

    expect(
      (await load(ChatListSettings.swipeAction)).value.value,
      ChatSwipeAction.mute,
    );
    expect((await load(ChatListSettings.archiveHidden)).value.value, isTrue);
    expect((await load(ChatListSettings.archiveHelpShown)).value.value, isTrue);
    expect(
      (await load(ChatListSettings.archiveHintShown)).value.value,
      isFalse,
    );
  });
}
