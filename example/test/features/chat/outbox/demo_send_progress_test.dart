/// The progress of an edited video's preparation in what its cells watch.
library;

import 'dart:async';

import 'package:chat_scroll_view_example/src/features/chat/outbox/demo_send_progress.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mpx_core/mpx_core.dart';
import 'package:mpx_core/testing.dart';
import 'package:mpx_transfer/mpx_transfer.dart';

void main() {
  final key = MediaKey.local('3f2a8c51-6d1e-4b7a-9c0e-5a1b2c3d4e5f');
  late FakeTrackedTransfers engine;
  late DemoSendProgress progress;
  late StreamController<List<PublishJobSnapshot>> jobs;

  setUp(() {
    engine = FakeTrackedTransfers()
      ..drive(key, const AssetTransfer.waitingToSend());
    progress = DemoSendProgress(engine, madeBytesOf: (_) => 100);
    jobs = StreamController(sync: true);
    final following = progress.follow(jobs.stream);
    addTearDown(following.cancel);
    addTearDown(jobs.close);
  });

  void prepared(double fraction) => jobs.add([
    PublishJobSnapshot(
      id: const PublishJobId.parse('job'),
      createdAt: DateTime.utc(2026),
      state: const PublishJobState.preparing(),
      items: [
        PublishItemSnapshot(
          itemId: 'clip',
          key: key,
          state: PublishItemState.preparing(fraction),
        ),
      ],
    ),
  ]);

  test('one listened to again goes on, beside one asked for meanwhile', () {
    final told = <String>[];
    void Function() teller(String name, ValueListenable<AssetTransfer> watch) =>
        () => told.add('$name ${watch.value.fraction}');
    final first = progress.watch(key);
    final before = teller('first', first);
    first
      ..addListener(before)
      ..removeListener(before);
    final second = progress.watch(key);
    second.addListener(teller('second', second));
    first.addListener(before);

    prepared(0.5);
    expect(told, unorderedEquals(['first 0.25', 'second 0.25']));
    first.removeListener(before);
    prepared(1);
    expect(told, hasLength(3));
    expect(told.last, 'second 0.5');
  });
}
