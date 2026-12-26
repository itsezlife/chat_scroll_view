import 'package:chat_scroll_view_example/src/backend/fake/account_library.dart';
import 'package:chat_scroll_view_example/src/backend/fake/account_seed.dart';
import 'package:chat_scroll_view_example/src/backend/fake/chat_server.dart';
import 'package:chat_scroll_view_example/src/backend/fake/chat_server_requests.dart';
import 'package:chat_scroll_view_example/src/common/model/bundled_item.dart';
import 'package:content_model/content_model.dart';
import 'package:flutter_test/flutter_test.dart';

import 'test_account.dart';

/// The packs of an in-process server and how its requests go: cut off, late
/// or refused as a test says. Freed with the test.
final class TestLibrary {
  /// The library of a server with [packs], [content] and the [files] its
  /// messages carry, its lists read [pageSize] at a time.
  TestLibrary({
    List<Pack> packs = const [],
    List<BundledItem> content = const [],
    List<BundledItem> files = const [],
    int pageSize = 2,
  }) : _server = ChatServer$Fake(
         seed: AccountSeed(
           self: TestAccount.me,
           packs: packs,
           content: content,
           files: files,
         ),
       ) {
    _server.requests.isCut = () {
      if (!cut) asked++;
      return cut;
    };
    library = AccountLibrary$Fake(_server, pageSize: pageSize);
    addTearDown(() {
      library.dispose();
      _server.dispose();
    });
  }

  final ChatServer$Fake _server;

  /// What the app asks.
  late final AccountLibrary$Fake library;

  /// Whether the server cannot be reached.
  bool cut = false;

  /// Whether the server refuses each request.
  set failing(bool failing) {
    final refusals = _server.requests.refusals..clear();
    if (!failing) return;
    for (final request in ChatServerRequest.values) {
      refusals[request] = 'not_now';
    }
  }

  /// How long each answer takes.
  set latency(Duration latency) => _server.requests.latency = latency;

  /// How many requests reached the server; one that takes time counts again
  /// as its answer goes out.
  int asked = 0;
}

/// A piece of content a test names, its file no real one.
final class TestContent implements BundledItem {
  /// The [kind] of content called [name], of [pack] when it is in one.
  const TestContent(
    this.name, {
    this.pack,
    this.kind = SemanticKind.sticker,
    this.emoji,
  });

  /// The id of its document.
  final String name;

  /// The pack it is of.
  final String? pack;

  /// What it is.
  final SemanticKind kind;

  /// The emoji it stands for.
  final String? emoji;

  @override
  ContentKey get key => ContentKey.document(name);

  @override
  ContentDescriptor get descriptor => ContentDescriptor(
    key: key,
    semanticKind: kind,
    spokenName: 'a good $name',
    emoji: emoji,
    pack: switch (pack) {
      final pack? => PackId(pack),
      null => null,
    },
  );

  @override
  String get assetPath => 'assets/$name.png';

  /// The pack [id] of [items].
  static Pack packOf(
    String id,
    List<TestContent> items, {
    PackKind kind = PackKind.stickers,
  }) => Pack(
    id: PackId(id),
    kind: kind,
    title: id,
    items: [for (final item in items) item.descriptor],
  );
}
