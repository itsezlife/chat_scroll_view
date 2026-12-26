/// The account's connection is every request's: with the network gone, the
/// server silent or the account closed, no handler answers.
///
/// **Seam:** `ChatServer$Fake`'s handlers over the link of an open
/// `AccountBackend$Fake`.
library;

import 'package:chat_scroll_view_example/src/backend/fake/account_backend.dart';
import 'package:chat_scroll_view_example/src/backend/fake/chat_server.dart';
import 'package:chat_scroll_view_example/src/backend/fake/chat_server_requests.dart';
import 'package:chat_scroll_view_example/src/common/model/chat_id.dart';
import 'package:chat_scroll_view_example/src/feature/outbox/data/local_id_store.dart';
import 'package:chat_scroll_view_example/src/feature/outbox/data/outgoing_media.dart';
import 'package:chat_scroll_view_example/src/feature/packs/data/bundled_packs.dart';
import 'package:content_model/content_model.dart';
import 'package:content_model/testing.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../support/test_account.dart';

Future<Object?> _ask(ChatServer$Fake server, ChatServerRequest request) =>
    switch (request) {
      ChatServerRequest.chatFacts => server.chatFacts(const ChatId('ada')),
      ChatServerRequest.availableReactions => server.availableReactions(),
    };

void main() {
  for (final request in ChatServerRequest.values) {
    for (final (name, cut)
        in <(String, void Function(ConnectionMonitor, AccountBackend$Fake))>[
          (
            'the network gone',
            (monitor, _) => monitor.networkChanged(online: false),
          ),
          (
            'the server silent',
            (_, backend) => backend.serverLink.silent.value = true,
          ),
          ('the account closed', (_, backend) => backend.dispose()),
        ]) {
      test('${request.name}: answered, and not with $name', () async {
        final monitor = ConnectionMonitor(network: true);
        final server = ChatServer$Fake(seed: TestAccount.seed);
        final backend = await AccountBackend$Fake.open(
          server: server,
          draftOf: null,
          monitor: monitor,
          commandLatency: Duration.zero,
          media: OutgoingMedia(),
          describe: BundledPacks.describe,
          ids: LocalIdStore(FakeKeyValueStore()),
        );
        addTearDown(() {
          backend.dispose();
          server.dispose();
          monitor.dispose();
        });
        await expectLater(_ask(server, request), completion(isNotNull));

        cut(monitor, backend);

        await expectLater(
          _ask(server, request),
          throwsA(isA<ChatServerUnreachable>()),
        );
      });
    }
  }
}
