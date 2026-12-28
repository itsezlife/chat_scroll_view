/// What the app's session asks, answered by the chat on screen and the host.
library;

import 'dart:async';

import 'package:chat_ui/chat_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mpx_core/mpx_core.dart';
import 'package:mpx_core/testing.dart';

void main() {
  RecordSenderContract.run(() {
    final sent = <(Object, RecordedTake)>[];
    var takes = true;
    return RecordSenderHarness(
      sender: ChatRecordDesk(
        onTake: (ownerKey, take) async {
          if (takes) sent.add((ownerKey, take));
          return takes;
        },
      ),
      sent: () => sent,
      refuse: () => takes = false,
    );
  });

  Future<bool> take(Object ownerKey, RecordedTake take) async => true;

  test('the chat on screen answers first, then the host', () {
    var chat = const RecordSendAnswer.send();
    final asked = <Object>[];
    final desk = ChatRecordDesk(
      onTake: take,
      host: RecordRules(
        mayStart: (ownerKey, kind) => ownerKey != 'full',
        maySend: (ownerKey, kind) {
          asked.add(ownerKey);
          return const RecordSendAnswer.no();
        },
        offersViewOnce: (ownerKey, kind) => ownerKey == 'person',
      ),
    );
    final close = desk.open('chat', (kind) => chat);
    final rules = desk.rules;
    expect(rules.maySend('chat', RecordKind.voice), isA<RecordSendAnswer$No>());
    expect(asked, ['chat']);

    chat = RecordSendAnswer.wait(Completer<bool>().future);
    expect(rules.maySend('chat', RecordKind.voice), same(chat));
    expect(asked, ['chat'], reason: 'the chat answered');

    expect(rules.mayStart('full', RecordKind.voice), isFalse);
    expect(rules.mayStart('chat', RecordKind.voice), isTrue);
    expect(rules.offersViewOnce('person', RecordKind.voice), isTrue);
    expect(rules.offersViewOnce('chat', RecordKind.voice), isFalse);

    close();
    expect(desk.isOpen('chat'), isFalse);
    expect(rules.maySend('chat', RecordKind.voice), isA<RecordSendAnswer$No>());
  });

  test('a chat that closes late leaves its successor open', () {
    final desk = ChatRecordDesk(onTake: take);
    RecordSendAnswer first(RecordKind kind) => const RecordSendAnswer.no();
    RecordSendAnswer second(RecordKind kind) => const RecordSendAnswer.no();
    final closeFirst = desk.open('chat', first);
    final closeSecond = desk.open('chat', second);
    closeFirst();
    expect(desk.isOpen('chat'), isTrue);
    closeSecond();
    expect(desk.isOpen('chat'), isFalse);
  });

  test('a recording that grows is offered to the host', () {
    final grown = <Object>[];
    final desk = ChatRecordDesk(
      onTake: take,
      onGrowing: (ownerKey, output) => grown.add((ownerKey, output)),
    );
    final output = FakeGrowingOutput();
    desk.begin('chat', output);
    expect(grown, [('chat', output)]);
  });
}
