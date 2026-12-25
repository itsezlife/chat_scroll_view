import 'package:chat_outbox/chat_outbox.dart' hide ChatId;
import 'package:chat_outbox/testing.dart';
import 'package:chat_scroll_view_example/src/backend/fake/chat_server_fake.dart';
import 'package:chat_scroll_view_example/src/backend/fake/fixtures/generated_chat_data_source.dart';
import 'package:chat_scroll_view_example/src/common/model/chat_id.dart';
import 'package:chat_scroll_view_example/src/feature/outbox/controller/app_outbox.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../../support/test_outbox.dart';

void main() {
  const chat = ChatId('c1');
  const history = 5;

  late FakeOutboxTransfers transfers;
  late DemoChatServer server;
  late AppOutbox outbox;
  late GeneratedChatDataSource source;

  setUp(() {
    transfers = FakeOutboxTransfers();
    server = DemoChatServer(peerDelay: Duration.zero);
    outbox = TestOutbox.over(transfers, server: server);
    source = GeneratedChatDataSource(messageCount: history);
  });

  tearDown(() => outbox.dispose());

  test('a chat opened again keeps its binding, and its marks follow the '
      'kind of chat that open knows', () async {
    final bound = outbox.chat(chat);
    final first = bound.bind(source);
    await first.restore();
    bound.sendText('hello');
    await pumpEventQueue();
    expect(first.deliveryOf(history), DeliveryMark.sent);

    final second = bound.bind(source, delivery: DeliveryChat.self);

    expect(second, same(first));
    expect(second.deliveryOf(history), DeliveryMark.read);
  });

  test('a chat holds one message source for the run', () {
    final bound = outbox.chat(chat)..bind(source);
    final other = GeneratedChatDataSource(messageCount: history);
    addTearDown(other.dispose);

    expect(bound.holds(source), isTrue);
    expect(bound.holds(other), isFalse);
    expect(() => bound.bind(other), throwsStateError);
  });

  test('a chat not opened this run is read from its notification, and sends '
      'nothing', () async {
    final bound = outbox.chat(chat)..markRead(3);
    await pumpEventQueue();

    expect(outbox.actions.readMarkOf(chat), 3);
    expect(() => bound.sendText('hello'), throwsStateError);
  });
}
