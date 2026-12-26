/// Whose a draft is: the account's, so that every device's chat list shows
/// it, or this device's alone.
///
/// | The composer's draft of | Goes to the server | Kept on the device |
/// | --- | --- | --- |
/// | a chat of the account's list | yes, without a message being edited | yes |
/// | a chat the list does not have | no | yes |
///
/// **Seam:** the app's draft store and chat list over the in-process server.
library;

import 'package:chat_scroll_view_example/src/backend/fake/account_backend.dart';
import 'package:chat_scroll_view_example/src/common/model/chat_id.dart';
import 'package:chat_scroll_view_example/src/feature/composer/data/draft_store.dart';
import 'package:chat_scroll_view_example/src/feature/initialization/model/dependencies.dart';
import 'package:content_model/content_model.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../../support/test_dependencies.dart';

const _ada = ChatId('ada');
const _lone = ChatId('chat');

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  Future<Dependencies> start() async {
    final dependencies = await createTestDependencies(accountSync: true);
    addTearDown(dependencies.dispose);
    // The launch's difference takes the server's own time.
    for (
      var i = 0;
      i < 100 && dependencies.accountSync.chatList.value.isEmpty;
      i++
    ) {
      await Future<void>.delayed(const Duration(milliseconds: 20));
    }
    return dependencies;
  }

  RichText? listed(Dependencies dependencies, ChatId chat) => dependencies
      .accountSync
      .chatList
      .value
      .singleWhere((summary) => summary.chat == chat)
      .draft
      ?.text;

  // What the server has: another device's list would show it.
  Future<RichText?> served(Dependencies dependencies, ChatId chat) async =>
      (await (dependencies.account.backend as AccountBackend$Fake).log
              .chatsById([chat]))
          .firstOrNull
          ?.draft
          ?.text;

  test('the draft of a chat in the list is the account\'s: the server has it, '
      'the row shows it, and an empty composer takes it off', () async {
    final dependencies = await start();
    final drafts = dependencies.chatStores.drafts;
    const text = RichText.plain('See you at');

    await drafts.write(_ada, const ComposerDraft(markdown: 'See you at'));
    await pumpEventQueue();
    expect(await served(dependencies, _ada), text);
    expect(listed(dependencies, _ada), text);

    await drafts.write(_ada, null);
    await pumpEventQueue();
    expect(await served(dependencies, _ada), isNull);
    expect(listed(dependencies, _ada), isNull);
  });

  test('an edit under way is no draft of the list, and stays on the '
      'device', () async {
    final dependencies = await start();
    final drafts = dependencies.chatStores.drafts;
    const edit = ComposerDraft(markdown: 'Fixed', editing: 4);

    await drafts.write(_ada, edit);
    await pumpEventQueue();

    expect(await served(dependencies, _ada), isNull);
    expect(listed(dependencies, _ada), isNull);
    expect(await drafts.read(_ada), edit);
  });

  test('the draft of a chat the list does not have stays on the '
      'device', () async {
    final dependencies = await start();
    final drafts = dependencies.chatStores.drafts;
    final before = dependencies.serverLog.pts;
    const draft = ComposerDraft(markdown: 'Not sent');

    await drafts.write(_lone, draft);
    await pumpEventQueue();

    expect(dependencies.serverLog.pts, before);
    expect(await drafts.read(_lone), draft);
  });

  test('a draft of another device is what the row shows; the composer here '
      'keeps its own', () async {
    final dependencies = await start();
    final drafts = dependencies.chatStores.drafts;
    const here = ComposerDraft(markdown: 'From here');
    await drafts.write(_ada, here);
    await pumpEventQueue();

    dependencies.serverLog.putDraft(_ada, const RichText.plain('From there'));
    await pumpEventQueue();

    expect(listed(dependencies, _ada), const RichText.plain('From there'));
    expect(await drafts.read(_ada), here);
  });
}
