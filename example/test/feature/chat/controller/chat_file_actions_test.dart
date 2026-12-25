import 'package:bulletins/bulletins.dart';
import 'package:chat_scroll_view_example/src/common/model/chat_id.dart';
import 'package:chat_scroll_view_example/src/feature/chat/controller/chat_file_actions.dart';
import 'package:content_assets/content_assets.dart' show ContentKeyMedia;
import 'package:content_model/content_model.dart';
import 'package:content_model/testing.dart';
import 'package:fake_async/fake_async.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mpx_core/mpx_core.dart' show ContentFileLease, MediaKey;
import 'package:mpx_library/mpx_library.dart';
import 'package:mpx_library/testing.dart';

import '../../../support/test_l10n.dart';

MediaItem _file(String id, {String? name = 'report.pdf'}) => MediaItem(
  id: MediaItemId(id),
  kind: MediaItemKind.file,
  descriptor: ContentDescriptor(
    key: ContentKey.document('doc-$id'),
    fileName: name,
    mimeType: 'application/pdf',
  ),
);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late RecordingDiagnostics diagnostics;
  late FakeFileOpener opener;
  late BulletinController chat;
  late BulletinSurfaces surfaces;
  late Map<MediaKey, String> files;
  late List<String> released;
  late List<MediaKey> downloads;
  late List<({String path, String name, String mimeType})> shares;
  late int keyboardCloses;

  setUp(() {
    diagnostics = RecordingDiagnostics.install();
    opener = FakeFileOpener();
    chat = BulletinController();
    addTearDown(chat.dispose);
    surfaces = BulletinSurfaces()..register(chat);
    files = {};
    released = [];
    downloads = [];
    shares = [];
    keyboardCloses = 0;
  });

  ChatFileActions actionsOf({bool share = true}) {
    final actions = ChatFileActions(
      chatId: const ChatId('c'),
      opener: opener,
      bulletins: surfaces,
      strings: () => ChatFileStrings.of(TestL10n.en),
      lease: (key) async => switch (files[key]) {
        final path? => ContentFileLease(
          path: path,
          onRelease: () async => released.add(path),
        ),
        null => null,
      },
      download: downloads.add,
      closeKeyboard: () => keyboardCloses++,
      share: share
          ? (path, {required name, required mimeType}) async =>
                shares.add((path: path, name: name, mimeType: mimeType))
          : null,
    );
    addTearDown(actions.dispose);
    return actions;
  }

  String? shownOn(BulletinController controller) =>
      controller.current.value?.bulletin.message;

  group('open', () {
    test('a local file goes to the system under the name the user knows, '
        'its lease given back', () async {
      final report = _file('1');
      files[report.descriptor.key.mediaKey] = '/cache/9f3a';

      final result = await actionsOf().open(7, report);

      expect(result, FileOpenResult.opened);
      expect(opener.opens.single, (
        path: '/cache/9f3a',
        name: 'report.pdf',
        mimeType: 'application/pdf',
      ));
      expect(released, ['/cache/9f3a']);
      expect(shownOn(chat), isNull);
      expect(keyboardCloses, 1, reason: 'another app takes the screen');
      expect(
        diagnostics.events.map((e) => e.op),
        containsAllInOrder([ChatFileOp.openStarted, ChatFileOp.openEnded]),
      );
      expect(
        diagnostics.events.first.correlation,
        isA<ChatCorrelation>()
            .having((c) => c.scrollId, 'scrollId', '7')
            .having((c) => c.mediaItemId, 'item', report.id.toString()),
      );
      for (final event in diagnostics.events) {
        expect('$event', isNot(contains('report.pdf')));
        expect('$event', isNot(contains('9f3a')));
      }
    });

    test('a file not on the device starts its download, opens nothing and '
        'says nothing', () async {
      final report = _file('1');

      final result = await actionsOf().open(7, report);

      expect(result, isNull);
      expect(downloads, [report.descriptor.key.mediaKey]);
      expect(opener.opens, isEmpty);
      expect(shownOn(chat), isNull);
      expect(
        diagnostics.events.map((e) => e.op),
        contains(ChatFileOp.openDownloading),
      );
    });

    test('no app for the type says so, with the type', () async {
      final report = _file('1');
      files[report.descriptor.key.mediaKey] = '/cache/a';
      opener.result = FileOpenResult.noHandler;

      await actionsOf().open(7, report);

      expect(
        shownOn(chat),
        ChatFileStrings.of(TestL10n.en).noHandler('application/pdf'),
      );
      expect(shownOn(chat), contains('application/pdf'));
    });

    test('a file gone and any other failure each have their text', () async {
      final actions = actionsOf();
      final a = _file('1');
      final b = _file('2');
      files[a.descriptor.key.mediaKey] = '/cache/a';
      files[b.descriptor.key.mediaKey] = '/cache/b';

      opener.result = FileOpenResult.missing;
      await actions.open(7, a);
      expect(shownOn(chat), ChatFileStrings.of(TestL10n.en).missing);

      opener.result = FileOpenResult.unavailable;
      await actions.open(7, b);
      expect(shownOn(chat), ChatFileStrings.of(TestL10n.en).openFailed);
    });

    test('a burst of taps on one file opens it once', () {
      fakeAsync((async) {
        final actions = actionsOf();
        final report = _file('1');
        files[report.descriptor.key.mediaKey] = '/cache/a';

        for (var i = 0; i < 5; i++) {
          actions.open(7, report);
        }
        async.flushMicrotasks();
        expect(opener.opens, hasLength(1));
        expect(
          diagnostics.events.where((e) => e.op == ChatFileOp.actionDropped),
          hasLength(4),
        );

        async.elapse(ChatFileActions.guardWindow);
        actions.open(7, report);
        async.flushMicrotasks();
        expect(opener.opens, hasLength(2), reason: 'the guard lifted');
      });
    });

    test('its failure shows on the topmost live surface, and stays there '
        'when that surface closes', () async {
      final sheet = BulletinController();
      addTearDown(sheet.dispose);
      final registration = surfaces.register(sheet)!;
      final report = _file('1');
      files[report.descriptor.key.mediaKey] = '/cache/a';
      opener.result = FileOpenResult.noHandler;

      await actionsOf().open(7, report);

      expect(shownOn(sheet), isNotNull);
      expect(shownOn(chat), isNull);
      registration.remove();
      expect(shownOn(chat), isNull, reason: 'it did not move below');
    });

    test('after dispose nothing opens', () async {
      final actions = actionsOf();
      final report = _file('1');
      files[report.descriptor.key.mediaKey] = '/cache/a';
      actions.dispose();

      expect(await actions.open(7, report), isNull);
      expect(opener.opens, isEmpty);
    });
  });

  group('share', () {
    test(
      'a local file goes to the share sheet, its lease given back',
      () async {
        final report = _file('1');
        files[report.descriptor.key.mediaKey] = '/cache/a';

        await actionsOf().share(7, report);

        expect(shares.single, (
          path: '/cache/a',
          name: 'report.pdf',
          mimeType: 'application/pdf',
        ));
        expect(released, ['/cache/a']);
      },
    );

    test('a host without a share sheet shares nothing', () async {
      final actions = actionsOf(share: false);
      expect(actions.canShare, isFalse);
      await actions.share(7, _file('1'));
      expect(shares, isEmpty);
    });
  });

  group('show in folder', () {
    test('is offered only for a file a save of this run put somewhere, on a '
        'platform with a file manager', () async {
      final actions = actionsOf();
      final report = _file('1');
      final photo = _file('2');
      expect(actions.canReveal(report), isFalse);

      final saver = FakeMediaSaver(
        resultFor: (write) =>
            const SaveResult.saved('/Users/me/Downloads/r.pdf'),
      );
      final job = saver.save([
        const SaveItem.file(
          '/cache/a',
          name: 'report.pdf',
          mimeType: 'application/pdf',
          kind: SaveItemKind.file,
        ),
      ], const SaveDestination.ask());
      actions.follow(job, [report], const SaveDestination.ask());
      await job.results;
      await pumpEventQueue();

      expect(actions.canReveal(report), isTrue);
      expect(actions.canReveal(photo), isFalse);
      await actions.reveal(7, report);
      expect(opener.reveals, ['/Users/me/Downloads/r.pdf']);

      opener.canReveal = false;
      expect(actions.canReveal(report), isFalse);
    });

    test('a gallery save keeps no folder to show', () async {
      final actions = actionsOf();
      final report = _file('1');
      final job = FakeMediaSaver().save([
        const SaveItem.file(
          '/cache/a',
          name: 'a.jpg',
          mimeType: 'image/jpeg',
          kind: SaveItemKind.photo,
        ),
      ], const SaveDestination.gallery());
      actions.follow(job, [report], const SaveDestination.gallery());
      await job.results;
      await pumpEventQueue();

      expect(actions.canReveal(report), isFalse);
    });
  });
}
