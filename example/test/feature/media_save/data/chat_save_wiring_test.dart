import 'package:chat_scroll_view_example/src/backend/fake/fixtures/bundled_documents.dart';
import 'package:chat_scroll_view_example/src/feature/diagnostics/data/diagnostics_journal.dart';
import 'package:chat_scroll_view_example/src/feature/diagnostics/model/journal_record.dart';
import 'package:chat_scroll_view_example/src/feature/media_save/data/chat_save_wiring.dart';
import 'package:chat_scroll_view_example/src/feature/packs/data/known_content.dart';
import 'package:content_assets/content_assets.dart' show ContentKeyMedia;
import 'package:content_model/content_model.dart';
import 'package:content_model/testing.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mpx_core/mpx_core.dart'
    show
        AssetTransfer,
        AssetTransfer$None,
        MediaKey,
        MpxDiagnostics,
        TrackedTransfers;
import 'package:mpx_core/testing.dart' show FakeTrackedTransfers;
import 'package:mpx_library/mpx_library.dart';
import 'package:mpx_library/testing.dart';

import '../../../support/test_library.dart';

void main() {
  late RecordingDiagnostics diagnostics;

  setUp(() => diagnostics = RecordingDiagnostics.install());

  ChatEvent wired() => diagnostics.events.singleWhere(
    (event) => event.op == ChatSaveOp.saverWired,
  );

  group('saverWired', () {
    test('reports the tracked transfers, the sub-folder and, off Apple, no '
        'define to need, at info in the save category', () async {
      await ChatSaveWiring.report(FakeMediaSaver(), transfers: true);

      final event = wired();
      expect(event.category, ChatEventCategory.save);
      expect(event.level, ChatEventLevel.info);
      expect(event.correlation, ChatCorrelation.none);
      expect(event.fields, {
        'transfers': true,
        'subfolder': true,
        'define': 'notNeeded',
      });
    });

    test('says when no tracked transfers are composed', () async {
      await ChatSaveWiring.report(FakeMediaSaver(), transfers: false);

      expect(wired().fields['transfers'], isFalse);
    });

    for (final platform in [TargetPlatform.iOS, TargetPlatform.macOS]) {
      group('on ${platform.name}', () {
        setUp(() => debugDefaultTargetPlatformOverride = platform);
        tearDown(() => debugDefaultTargetPlatformOverride = null);

        test('reads the define as on when the gallery is not unavailable '
            '(the save code is compiled)', () async {
          final saver = FakeMediaSaver()..saveAccess = SaveAccess.notDetermined;

          await ChatSaveWiring.report(saver, transfers: true);

          expect(wired().fields['define'], 'on');
          expect(saver.accessRequests, 0, reason: 'it reads, never asks');
        });

        test(
          'reads the define as off when the gallery is unavailable',
          () async {
            final saver = FakeMediaSaver()..saveAccess = SaveAccess.unavailable;

            await ChatSaveWiring.report(saver, transfers: true);

            expect(wired().fields['define'], 'off');
          },
        );

        test('a read that throws reports the define unknown, with the '
            'error\'s type and code but never its message, at '
            'warning', () async {
          await ChatSaveWiring.report(_ThrowingAccess(), transfers: true);

          final event = wired();
          expect(event.level, ChatEventLevel.warning);
          expect(event.fields, containsPair('define', 'unknown'));
          expect(event.fields, containsPair('errorType', 'PlatformException'));
          expect(event.fields, containsPair('errorCode', 'boom'));
          expect(event.error, isNull);
          expect('$event', isNot(contains('secret')));
        });
      });
    }
  });

  test('the sub-folder is the example\'s own name, and the downloads '
      'destination carries it', () {
    expect(ChatSaveWiring.subfolder, isNotEmpty);
    expect(
      ChatSaveWiring.downloads,
      const SaveDestination.downloads(subfolder: ChatSaveWiring.subfolder),
    );
  });

  group('the folder saves land in', () {
    const paths = MethodChannel('chat_scroll_view_example/paths');

    void answer(Future<Object?> Function(MethodCall call)? handler) {
      debugDefaultTargetPlatformOverride = TargetPlatform.android;
      addTearDown(() => debugDefaultTargetPlatformOverride = null);
      final messenger =
          TestWidgetsFlutterBinding.ensureInitialized().defaultBinaryMessenger;
      messenger.setMockMethodCallHandler(paths, handler);
      addTearDown(() => messenger.setMockMethodCallHandler(paths, null));
    }

    Iterable<ChatEvent> unknown() => diagnostics.events.where(
      (event) => event.op == ChatSaveOp.folderUnknown,
    );

    test("is the example's own in the platform's Downloads", () async {
      answer((_) async => '/downloads');
      expect(
        await ChatSaveWiring.savesFolder(),
        '/downloads/${ChatSaveWiring.subfolder}',
      );
      expect(unknown(), isEmpty);
    });

    test('is none, and reported by type and code, when the platform '
        'fails', () async {
      answer(
        (_) async => throw PlatformException(code: 'boom', message: '/secret'),
      );
      expect(await ChatSaveWiring.savesFolder(), isNull);
      final event = unknown().single;
      expect(event.level, ChatEventLevel.warning);
      expect(event.stackTrace, isNotNull);
      expect(event.fields, {
        'errorType': 'PlatformException',
        'errorCode': 'boom',
      });
    });

    test('is none, and reported, when nothing answers', () async {
      answer(null);
      expect(await ChatSaveWiring.savesFolder(), isNull);
      expect(unknown().single.fields, {'errorType': 'MissingPluginException'});
    });
  });

  group('bundled content', () {
    late FakeTrackedTransfers engine;
    late TrackedTransfers transfers;
    late FakeMediaSaver saver;

    setUp(() {
      // The bundle is read through the binding's asset channel.
      TestWidgetsFlutterBinding.ensureInitialized();
      final server = TestLibrary(files: BundledDocuments.all);
      final known = KnownContent()..follow(server.library, account: 'demo');
      addTearDown(known.dispose);
      engine = FakeTrackedTransfers();
      transfers = ChatSaveWiring.withLocal(
        engine,
        sources: [
          ChatSaveWiring.bundled(bundle: rootBundle, pathOf: known.fileOf),
        ],
      );
      saver = FakeMediaSaver(transfers: transfers);
    });

    // The engine holds no bundled file: a download of one ends at once with
    // nothing cached, as the app's engine (which composes no downloads) ends
    // it.
    Future<List<SaveResult>> saveAll(List<SaveRequest> requests) async {
      final job = saver.saveContent(requests, ChatSaveWiring.downloads);
      for (var i = 0; i < 20; i++) {
        await pumpEventQueue();
        for (final (:key, origin: _) in engine.downloads) {
          if (engine.valueOf(key) case AssetTransfer$None()) continue;
          engine.drive(key, AssetTransfer.none);
        }
      }
      return job.results;
    }

    SaveRequest requestOf(BundledDocument document) => SaveRequest(
      document.key.mediaKey,
      name: document.name,
      mimeType: document.mimeType,
      kind: SaveItemKind.file,
    );

    test('a bundled demo document saves from its bytes in the bundle, '
        'with no download asked of the engine', () async {
      final notes = BundledDocuments.all.singleWhere((d) => d.id == 'notes');

      final results = await saveAll([requestOf(notes)]);

      expect(results.single, isA<SaveResult$Saved>());
      expect(engine.downloads, isEmpty);
      final bundled = await rootBundle.load(notes.assetPath);
      expect(saver.writes.single.item.bytes, bundled.buffer.asUint8List());
    });

    test("content that is not bundled is the engine's", () async {
      const key = MediaKey.remote('peer-photo');
      engine.setBytes(key, Uint8List.fromList([1, 2, 3]));

      expect(await transfers.readBytes(key), [1, 2, 3]);
      expect(await transfers.leaseFile(key), isNull);
      transfers.download(key);
      expect(engine.downloads.single.key, key);
      expect(transfers.watch(key), same(engine.watch(key)));
    });
  });

  test(
    "mpx's save events reach the journal through the media bridge",
    () async {
      final journal = DiagnosticsJournal.memory();
      addTearDown(journal.dispose);
      final previous = MpxDiagnostics.current;
      MpxDiagnostics.current = journal.mediaDiagnostics;
      addTearDown(() => MpxDiagnostics.current = previous);

      final job = FakeMediaSaver().save([
        SaveItem.bytes(
          Uint8List(4),
          name: 'photo.jpg',
          mimeType: 'image/jpeg',
          kind: SaveItemKind.photo,
        ),
      ], ChatSaveWiring.downloads);
      await job.results;

      final saves = [
        for (final record in journal.records)
          if (record.source == JournalSource.media && record.category == 'save')
            record,
      ];
      expect(
        saves.map((record) => record.op),
        containsAllInOrder(['jobStarted', 'itemSaved', 'jobFinished']),
      );
      expect(saves.map((record) => record.correlation.jobId).toSet(), {job.id});
      for (final record in saves) {
        expect(record.encode(), isNot(contains('photo.jpg')));
        expect(record.encode(), isNot(contains(ChatSaveWiring.subfolder)));
      }
    },
  );
}

/// A saver whose access read fails, as a missing plugin would.
final class _ThrowingAccess implements MediaSaver {
  @override
  Future<SaveAccess> access(SaveDestination destination) async =>
      throw PlatformException(code: 'boom', message: 'at /secret/photos');

  @override
  Never noSuchMethod(Invocation invocation) =>
      throw UnimplementedError('${invocation.memberName}');
}
