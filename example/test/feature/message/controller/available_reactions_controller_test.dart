/// Which reactions there are, from the device first and then as the server
/// answers.
///
/// **Seam:** [AvailableReactionsController] over a server that answers when
/// told to, and a key-value store.
library;

import 'dart:async';

import 'package:chat_scroll_view_example/src/backend/backend.dart';
import 'package:chat_scroll_view_example/src/common/model/available_reactions.dart';
import 'package:chat_scroll_view_example/src/feature/message/controller/available_reactions_controller.dart';
import 'package:chat_scroll_view_example/src/feature/message/controller/available_reactions_state.dart';
import 'package:chat_scroll_view_example/src/feature/message/data/available_reactions_setting.dart';
import 'package:content_model/content_model.dart';
import 'package:content_model/testing.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';

/// A server that keeps each question until the test answers it.
final class _SlowServer extends Fake implements AccountReactions {
  final List<Completer<AvailableReactions>> asked = [];

  @override
  Future<AvailableReactions> available() {
    final question = Completer<AvailableReactions>();
    asked.add(question);
    return question.future;
  }
}

void main() {
  final hearts = AvailableReactions(const [Reaction.emoji('❤️')]);
  final thumbs = AvailableReactions(const [Reaction.emoji('👍')]);

  late FakeKeyValueStore storage;
  late _SlowServer server;
  late ValueNotifier<ConnectionStatus> connection;

  setUp(() {
    storage = FakeKeyValueStore();
    server = _SlowServer();
    connection = ValueNotifier(ConnectionStatus.online);
    addTearDown(connection.dispose);
  });

  Future<AvailableReactionsController> open() async {
    final kept = await AvailableReactionsSetting.declaration.load(storage);
    addTearDown(kept.dispose);
    final controller = AvailableReactionsController(
      kept: kept,
      server: server,
      connection: connection,
    );
    addTearDown(() {
      if (!controller.isDisposed) controller.dispose();
    });
    return controller;
  }

  Future<void> answer(AvailableReactions reactions) async {
    server.asked.last.complete(reactions);
    await pumpEventQueue();
  }

  Future<void> fail(Object error) async {
    server.asked.last.completeError(error);
    await pumpEventQueue();
  }

  test('a slow server: with nothing kept there are none until it '
      'answers', () async {
    final controller = await open();
    var told = 0;
    controller.available.addListener(() => told++);
    expect(controller.state, isA<AvailableReactionsState$Idle>());

    unawaited(controller.refresh());
    expect(controller.state, isA<AvailableReactionsState$Processing>());
    expect(controller.available.value, AvailableReactions.none);

    await answer(hearts);
    expect(controller.state, isA<AvailableReactionsState$Succeeded>());
    expect(controller.available.value, hearts);
    expect(told, 1);
  });

  test('a slow server: the last answer shows at the next launch while it is '
      'asked, and the new one takes its place', () async {
    final first = await open();
    unawaited(first.refresh());
    await answer(hearts);

    final second = await open();
    unawaited(second.refresh());
    expect(second.state, isA<AvailableReactionsState$Processing>());
    expect(second.available.value, hearts);

    await answer(thumbs);
    expect(second.available.value, thumbs);
    expect((await open()).available.value, thumbs);
  });

  test('a server that names none clears what was kept', () async {
    final controller = await open();
    unawaited(controller.refresh());
    await answer(hearts);
    unawaited(controller.refresh());
    await answer(AvailableReactions.none);
    expect(controller.available.value, AvailableReactions.none);
    expect((await open()).available.value, AvailableReactions.none);
  });

  test('a server not reached: the last answer stays, and it is asked again '
      'once it is back, not after it has answered', () async {
    final controller = await open();
    unawaited(controller.refresh());
    await answer(hearts);

    connection.value = ConnectionStatus.connecting;
    unawaited(controller.refresh());
    await fail(const ReactionsUnreachable('cut'));
    expect(controller.state, isA<AvailableReactionsState$Failed>());
    expect(controller.available.value, hearts);
    connection.value = ConnectionStatus.updating;
    expect(server.asked, hasLength(2));

    connection.value = ConnectionStatus.online;
    expect(server.asked, hasLength(3));
    await answer(thumbs);
    expect(controller.available.value, thumbs);

    connection
      ..value = ConnectionStatus.connecting
      ..value = ConnectionStatus.online;
    expect(server.asked, hasLength(3));
  });

  test('a server that refuses: the last answer stays, and it is not asked '
      'again by itself', () async {
    final controller = await open();
    unawaited(controller.refresh());
    await fail(StateError('refused'));
    expect(controller.state.error, isStateError);
    expect(controller.available.value, AvailableReactions.none);

    connection
      ..value = ConnectionStatus.connecting
      ..value = ConnectionStatus.online;
    expect(server.asked, hasLength(1));
  });

  test('is asked once at a time, and an answer after the end is '
      'dropped', () async {
    final controller = await open();
    unawaited(controller.refresh());
    unawaited(controller.refresh());
    expect(server.asked, hasLength(1));
    controller.dispose();
    await answer(hearts);
    expect((await open()).available.value, AvailableReactions.none);
  });
}
