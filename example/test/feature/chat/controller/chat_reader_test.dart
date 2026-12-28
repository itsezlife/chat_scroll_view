/// Reading a chat from its screen's first build: whose notices are held back,
/// and what the app hiding or the chat closing sends.
library;

import 'package:chat_scroll_view/chat_scroll_view.dart'
    show ChatListLocalChange$ReadUpTo, ChatListLocalSlot, ChatScrollController;
import 'package:chat_scroll_view_example/src/backend/fake/fixtures/generated_chat_data_source.dart';
import 'package:chat_scroll_view_example/src/common/model/chat_id.dart';
import 'package:chat_scroll_view_example/src/feature/chat/controller/chat_reader.dart';
import 'package:chat_scroll_view_example/src/feature/initialization/model/dependencies.dart';
import 'package:chat_scroll_view_example/src/feature/lab/data/chat_repository_lab.dart';
import 'package:chat_ui/chat_ui.dart' show UnreadBoundaryController;
import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart' show AppLifecycleState;
import 'package:flutter_test/flutter_test.dart';

import '../../../support/test_dependencies.dart';

const _chat = ChatId('ada');

void main() {
  final binding = TestWidgetsFlutterBinding.ensureInitialized();

  late Dependencies dependencies;
  late int hides;
  ChatReader? made;

  setUp(() async {
    dependencies = await createTestDependencies(accountSync: true);
    hides = 0;
  });
  tearDown(() {
    made?.dispose();
    made = null;
    dependencies.dispose();
  });

  ChatReader make({ValueListenable<bool>? preview, bool routeCurrent = true}) =>
      made = ChatReader(
        chatId: _chat,
        account: dependencies.account,
        notifications: dependencies.notifications,
        preview: preview,
        routeCurrent: routeCurrent,
        onHidden: () => hides++,
      );

  // The one chat no notice shows for.
  Object? visible() => dependencies.notices.visibleChat.value.value;

  test('the chat is the visible one before it is open, and not while another '
      'page covers it', () {
    final reader = make();
    expect(visible(), _chat);

    reader.update(preview: null, routeCurrent: false);
    expect(visible(), isNull);
    reader.update(preview: null, routeCurrent: true);
    expect(visible(), _chat);

    reader.dispose();
    expect(visible(), isNull);
    made = null;
  });

  test('a preview is not the visible chat until it expands', () {
    final previewing = ValueNotifier(true);
    addTearDown(previewing.dispose);
    make(preview: previewing);
    expect(visible(), isNull);

    previewing.value = false;
    expect(visible(), _chat);
  });

  test('the app hiding closes the gate before the host is told, and showing '
      'opens it', () {
    final reader = make();
    void go(List<AppLifecycleState> states) =>
        states.forEach(binding.handleAppLifecycleStateChanged);
    addTearDown(
      () => binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed),
    );
    go([AppLifecycleState.resumed]);
    expect(hides, 0);

    go([AppLifecycleState.inactive, AppLifecycleState.hidden]);
    expect(reader.gate.value, isFalse);
    expect(visible(), isNull);
    expect(hides, 1);

    go([AppLifecycleState.inactive, AppLifecycleState.resumed]);
    expect(reader.gate.value, isTrue);
    expect(visible(), _chat);
    expect(hides, 1);
  });

  test('what the reader sees read shows in the chat list at once; under '
      'another page nothing is read, nor once closed', () async {
    final source = GeneratedChatDataSource(messageCount: 50);
    final chat = await ChatRepository$Lab(
      dependencies.chat,
      source: () async => source,
    ).open(_chat);
    final scroll = ChatScrollController();
    addTearDown(scroll.dispose);
    final boundary = UnreadBoundaryController(
      dataSource: source,
      controller: scroll,
      isSelfMessage: (_) => false,
    );
    addTearDown(boundary.dispose);
    int? readUpTo() => switch (dependencies.accountSync.localChanges.changeOf(
      _chat,
      ChatListLocalSlot.read,
    )) {
      ChatListLocalChange$ReadUpTo(:final upTo) => upTo,
      _ => null,
    };
    int markAt(int id) => chat.outbox.binding.serverReadMarkAt(id);

    final isAtTail = ValueNotifier(true);
    addTearDown(isAtTail.dispose);
    final reader = make()
      ..open(chat, readMark: 10, boundary: boundary, isAtTail: isAtTail);
    expect(readUpTo(), isNull, reason: 'the mark it opened with');
    reader.baseline.value = 30;
    expect(readUpTo(), markAt(30));

    bool readsOnArrival() =>
        dependencies.notices.visibleChat.readsOnArrival(_chat);
    expect(readsOnArrival(), isTrue);
    isAtTail.value = false;
    expect(readsOnArrival(), isFalse, reason: 'its end is not on screen');

    reader.update(preview: null, routeCurrent: false);
    reader.baseline.value = 40;
    expect(readUpTo(), markAt(30));

    reader
      ..close()
      ..update(preview: null, routeCurrent: true)
      ..baseline.value = 45;
    expect(readUpTo(), markAt(30), reason: 'closed');
  });
}
