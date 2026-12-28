/// The stickers and GIF pages in the chat's panel: what each lists and what a
/// tap on each does: the local sticker corpus and the packs of the account's
/// server, and Giphy.
///
/// **Seam:** the chat's `ComposerSession` under the input harness with the app's
/// dependencies, the panel opened and a page selected by the shell, a cell
/// tapped through its semantics; observed through what the chat is told to
/// send, the recents and the panel.
library;

import 'dart:io';

import 'package:chat_scroll_view_example/src/backend/fake/chat_server_requests.dart';
import 'package:chat_scroll_view_example/src/backend/fake/fixtures/lottie_sticker_pack.dart';
import 'package:chat_scroll_view_example/src/backend/fake/fixtures/static_sticker_pack.dart';
import 'package:chat_scroll_view_example/src/backend/fake/fixtures/video_sticker_pack.dart';
import 'package:chat_scroll_view_example/src/common/model/sticker_message_body.dart';
import 'package:chat_scroll_view_example/src/feature/composer/widget/chat_composer_spec.dart';
import 'package:chat_scroll_view_example/src/feature/packs/data/corpus_sticker_pack.dart';
import 'package:chat_scroll_view_example/src/feature/packs/data/giphy_client.dart';
import 'package:content_model/content_model.dart';
import 'package:content_model/testing.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:panel_presentation/panel_presentation.dart';

import '../../../support/input_harness.dart';
import '../../../support/test_composer.dart';
import '../../../support/test_l10n.dart';

Future<InputRig> _openOn(
  WidgetTester tester,
  String pageId, {
  Future<TestComposer> Function()? create,
  Future<ContentKey?> Function()? onCreateSticker,
}) async {
  final dependencies = (await tester.runAsync(create ?? TestComposer.open))!;
  addTearDown(dependencies.dispose);
  final rig = await InputRig.pump(
    tester,
    dependencies: dependencies,
    policy: const PanelPresentationPolicy$Mobile(),
    onCreateSticker: onCreateSticker,
  );
  await rig.tapAction(tester, ChatComposerActions.panel);
  await rig.settle(tester);
  rig.set.shell.selectPage(pageId);
  // The stand-ins of content nobody decodes shimmer for good: run the clock
  // for a while rather than until it stops.
  for (var i = 0; i < 10; i++) {
    await tester.pump(const Duration(milliseconds: 100));
  }
  return rig;
}

// A corpus of one pack, `fox`, with one sticker, in a folder of its own.
Future<CorpusStickerPack> _foxCorpus() async {
  final dir = Directory.systemTemp.createTempSync('corpus_pages');
  addTearDown(() => dir.deleteSync(recursive: true));
  Directory('${dir.path}/fox').createSync();
  File('${dir.path}/fox/0.json').writeAsStringSync('{}');
  return CorpusStickerPack.load(bundle: rootBundle, directory: dir.path);
}

bool _has(String label) => find.semantics.byLabel(label).evaluate().isNotEmpty;

// Every name of the bundled demo stickers, clips and GIFs.
final _demoLabels = [
  LottieStickerPack.title,
  StaticStickerPack.title,
  VideoStickerPack.title,
  VideoStickerPack.gifsTitle,
  for (final item in [
    ...LottieStickerPack.stickers,
    ...StaticStickerPack.stickers,
    ...VideoStickerPack.items,
  ])
    item.descriptor.spokenName!,
];

void main() {
  testWidgets('the stickers page has the button that makes a sticker, where '
      'the chat takes one', (tester) async {
    final semantics = tester.ensureSemantics();
    var asked = 0;
    final rig = await _openOn(
      tester,
      'stickers',
      onCreateSticker: () async {
        asked++;
        return null;
      },
    );
    tester.semantics.tap(find.semantics.byLabel('Создать стикер'));
    await tester.pump();
    expect(asked, 1);
    expect(rig.sent, isEmpty);

    rig.set.shell.selectPage('emoji');
    await tester.pumpAndSettle(const Duration(milliseconds: 100));
    expect(_has('Создать стикер'), isFalse);
    semantics.dispose();
  });

  testWidgets('without a way to make one it has none', (tester) async {
    final semantics = tester.ensureSemantics();
    await _openOn(tester, 'stickers');
    expect(_has('Создать стикер'), isFalse);
    semantics.dispose();
  });

  testWidgets('a tap on a corpus sticker of the stickers page sends it and '
      'the panel stays open', (tester) async {
    final semantics = tester.ensureSemantics();
    final corpus = (await tester.runAsync(_foxCorpus))!;
    final rig = await _openOn(
      tester,
      'stickers',
      create: () => TestComposer.open(corpus: corpus),
    );
    // Picked by folder: a developer may have linked corpus files into the
    // (gitignored) bundled assets folder, which add packs.
    final sticker = corpus.packs
        .singleWhere((pack) => pack.folder == 'fox')
        .stickers
        .single;

    expect(_has('fox'), isTrue, reason: 'the strip names the pack');
    // Its tab brings the pack into view, wherever linked packs put it. With
    // the fox pack alone (no linked corpus) its section header is on screen
    // too and carries the same label, so tap the first match: either one
    // leaves the pack in view.
    tester.semantics.tap(find.semantics.byLabel('fox').first);
    for (var i = 0; i < 10; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
    tester.semantics.tap(find.semantics.byLabel('fox 0'));
    await tester.pump();

    expect(rig.sent, [StickerMessageBody.of(sticker)]);
    expect(rig.set.presentation.state.value, isA<PanelVisibility$Shown>());
    semantics.dispose();
  });

  testWidgets('without a corpus the stickers page lists the bundled demo '
      'packs, installed on the first run', (tester) async {
    final semantics = tester.ensureSemantics();
    await _openOn(tester, 'stickers');

    expect(_has(LottieStickerPack.title), isTrue);
    expect(find.text(TestL10n.chrome.panel.stickersEmpty), findsNothing);
    semantics.dispose();
  });

  testWidgets('a recent sticker is listed and sent from the stickers page '
      'without a corpus', (tester) async {
    final semantics = tester.ensureSemantics();
    final sticker = LottieStickerPack.stickers.first;
    final rig = await _openOn(
      tester,
      'stickers',
      create: () async {
        final dependencies = await TestComposer.open();
        dependencies.panel.packs.library.apply(
          LibraryEdit.addRecentSticker(sticker.key),
        );
        return dependencies;
      },
    );

    // Listed in the recents and in its installed pack: the recents first.
    tester.semantics.tap(find.semantics.byLabel(sticker.spokenName).first);
    await tester.pump();

    expect(rig.sent, [StickerMessageBody.of(sticker)]);
    expect(find.text(TestL10n.chrome.panel.stickersEmpty), findsNothing);
    semantics.dispose();
  });

  testWidgets('a favourite sticker is listed under its own title and tab, '
      'and sent from there', (tester) async {
    final semantics = tester.ensureSemantics();
    final favourite = StaticStickerPack.stickers.first;
    final recent = LottieStickerPack.stickers.first;
    final rig = await _openOn(
      tester,
      'stickers',
      create: () async {
        final dependencies = await TestComposer.open();
        dependencies.panel.packs.library
          ..apply(LibraryEdit.addRecentSticker(recent.key))
          ..apply(LibraryEdit.favouriteSticker(favourite.key));
        return dependencies;
      },
    );
    final panel = TestL10n.chrome.panel;

    // A tab and a section header each.
    expect(
      find.semantics.byLabel(panel.favouriteStickersTitle).evaluate(),
      hasLength(2),
    );
    tester.semantics.tap(find.semantics.byLabel(favourite.spokenName));
    await tester.pump();

    expect(rig.sent, [StickerMessageBody.of(favourite)]);
    expect(rig.dependencies.panel.packs.library.recentStickers.value, [
      favourite.key,
      recent.key,
    ]);
    semantics.dispose();
  });

  group('with Giphy', () {
    // A hand-written answer in the shape of the documentation: one trending
    // clip, and nothing for the downloads, which nobody plays here.
    http.Client giphy() => MockClient((request) async {
      if (request.url.host != 'api.giphy.com') {
        return http.Response('', 404);
      }
      return http.Response(
        '{"data":[{"id":"abc123","title":"happy cat","images": '
        '{"fixed_width":{"mp4":"https://media.example/abc123.mp4",'
        '"width":"200","height":"150"}}}],'
        '"pagination":{"total_count":1,"count":1,"offset":0}}',
        200,
      );
    });

    Future<InputRig> openGif(WidgetTester tester, {http.Client? client}) =>
        _openOn(
          tester,
          'gif',
          create: () => TestComposer.open(giphyClient: client ?? giphy()),
        );

    testWidgets('a tap on a trending clip sends it as a lone document that '
        'names the Giphy clip, saves it, and the page '
        'credits Giphy', (tester) async {
      final semantics = tester.ensureSemantics();
      final rig = await openGif(tester);

      expect(find.text(GiphyClient.attribution), findsOneWidget);
      tester.semantics.tap(find.semantics.byLabel('happy cat'));
      await tester.pump();

      expect(rig.sent, ['![happy cat](document:giphy:abc123)']);
      expect(rig.dependencies.panel.packs.library.savedGifs.value, [
        const ContentKey.document('giphy:abc123'),
      ]);
      for (final label in _demoLabels) {
        expect(_has(label), isFalse, reason: label);
      }
      semantics.dispose();
    });

    testWidgets('offline the page says the load failed, with a retry, and '
        'no demo clip beneath', (tester) async {
      final semantics = tester.ensureSemantics();
      await openGif(
        tester,
        client: MockClient((_) async => throw const SocketException('offline')),
      );

      expect(find.text(TestL10n.chrome.panel.gifsFailed), findsOneWidget);
      expect(find.text(TestL10n.chrome.panel.retryAction), findsOneWidget);
      for (final label in _demoLabels) {
        expect(_has(label), isFalse, reason: label);
      }
      semantics.dispose();
    });

    testWidgets('the page declares search', (tester) async {
      final rig = await openGif(tester);

      final page = rig.set.shell.pages.firstWhere((p) => p.id == 'gif');
      expect(page.capabilities.search, isTrue);
    });
  });

  testWidgets('without a key the GIF page lists no demo clip, says it has '
      'none, credits nobody and does not search', (tester) async {
    final semantics = tester.ensureSemantics();
    final rig = await _openOn(tester, 'gif');

    expect(find.text(GiphyClient.attribution), findsNothing);
    for (final label in _demoLabels) {
      expect(_has(label), isFalse, reason: label);
    }
    expect(find.text(TestL10n.chrome.panel.gifsEmpty), findsOneWidget);
    final page = rig.set.shell.pages.firstWhere((p) => p.id == 'gif');
    expect(page.capabilities.search, isFalse);
    semantics.dispose();
  });

  group('the account\'s packs and a server that', () {
    // One launch with a server that answers, so the device holds the packs.
    Future<FakeKeyValueStore> held() async {
      final storage = FakeKeyValueStore();
      final dependencies = await TestComposer.open(storage: storage);
      // The stores write behind the launch.
      await Future<void>.delayed(const Duration(milliseconds: 50));
      dependencies.dispose();
      return storage;
    }

    void refuseAll(ChatServerRequests requests) => requests.refusals.addAll({
      for (final request in ChatServerRequest.values) request: 'not_now',
    });

    for (final (how, serve) in <(String, void Function(ChatServerRequests))>[
      (
        'is slow',
        (requests) => requests
          ..latency = const Duration(hours: 1)
          // The files are no part of what the page lists.
          ..latencies[ChatServerRequest.file] = Duration.zero,
      ),
      ('fails', refuseAll),
    ]) {
      testWidgets('$how: the page paints them as ever, from the device', (
        tester,
      ) async {
        final semantics = tester.ensureSemantics();
        await _openOn(
          tester,
          'stickers',
          create: () async =>
              TestComposer.open(storage: await held(), serve: serve),
        );
        expect(_has(LottieStickerPack.title), isTrue);
        expect(
          _has(LottieStickerPack.stickers.first.descriptor.spokenName!),
          isTrue,
        );
        semantics.dispose();
      });
    }

    testWidgets('has never answered: the page waits for it and has them once '
        'it does', (tester) async {
      final semantics = tester.ensureSemantics();
      final rig = await _openOn(
        tester,
        'stickers',
        create: () => TestComposer.open(
          serve: (requests) => requests.latency = const Duration(seconds: 1),
          asksForPacks: false,
        ),
      );
      // Asked in the test's own time, which its pumps move.
      final asked = rig.dependencies.accountPacks!.load();
      await tester.pump(const Duration(milliseconds: 900));
      expect(tester.takeException(), isNull);
      expect(_has(LottieStickerPack.title), isFalse);

      for (var i = 0; i < 40; i++) {
        await tester.pump(const Duration(milliseconds: 100));
      }
      await asked;
      expect(_has(LottieStickerPack.title), isTrue);
      semantics.dispose();
    });

    testWidgets(
      'fails the first launch: the page asks again as the panel opens, '
      'and not over and over',
      (tester) async {
        final semantics = tester.ensureSemantics();
        var asked = 0;
        late final ChatServerRequests requests;
        final rig = await _openOn(
          tester,
          'stickers',
          create: () => TestComposer.open(
            serve: (served) {
              requests = served;
              refuseAll(served);
              served.isCut = () {
                asked++;
                return false;
              };
            },
          ),
        );
        final before = asked;
        for (var i = 0; i < 30; i++) {
          await tester.pump(const Duration(milliseconds: 100));
        }
        expect(asked - before, lessThan(5));

        requests.refusals.clear();
        for (var i = 0; i < 2; i++) {
          await rig.tapAction(tester, ChatComposerActions.panel);
          await tester.pump(const Duration(seconds: 1));
          await tester.pump(const Duration(seconds: 1));
        }
        for (var i = 0; i < 10; i++) {
          await tester.pump(const Duration(milliseconds: 100));
        }
        expect(_has(LottieStickerPack.title), isTrue);
        semantics.dispose();
      },
    );
  });
}
