/// Saving a file the server keeps: downloaded into the bytes store by the
/// engine, then copied out of it.
///
/// **Seam:** a `MediaSaver` over the engine `AppTransfers` opens on the
/// server's files.
library;

import 'dart:io';

import 'package:chat_scroll_view_example/src/backend/fake/fixtures/bundled_documents.dart';
import 'package:chat_scroll_view_example/src/common/l10n/generated/app_localizations_en.dart';
import 'package:chat_scroll_view_example/src/feature/media_save/data/chat_save_wiring.dart';
import 'package:chat_scroll_view_example/src/feature/outbox/data/app_transfers.dart';
import 'package:chat_scroll_view_example/src/feature/packs/data/known_content.dart';
import 'package:chat_scroll_view_example/src/feature/packs/data/library_files.dart';
import 'package:content_assets/content_assets.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http_bytes_cache/http_bytes_cache.dart';
import 'package:mpx_core/mpx_core.dart';
import 'package:mpx_library/mpx_library.dart';
import 'package:mpx_library/testing.dart';
import 'package:mpx_transfer/mpx_transfer.dart';
import 'package:mpx_transfer/testing.dart' show FakeTransferEnvelope;

import '../../../support/test_library.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  final notes = BundledDocuments.all.singleWhere((d) => d.id == 'notes');
  final key = notes.key.mediaKey;

  Future<(TestLibrary, TrackedTransfers)> open() async {
    final folder = await Directory.systemTemp.createTemp('library-save-');
    addTearDown(() => folder.delete(recursive: true));
    final store = await BytesCache.open(
      directory: folder.path,
      diagnostics: const BytesDiagnostics.silent(),
    );
    addTearDown(store.close);
    final server = TestLibrary(files: BundledDocuments.all);
    final known = KnownContent(items: BundledDocuments.all)
      ..follow(server.library, account: 'demo');
    addTearDown(known.dispose);
    final files = LibraryFiles(store: store, ask: known.file);
    addTearDown(files.close);
    final lifecycle = WidgetsPlaybackLifecycleSource();
    addTearDown(lifecycle.dispose);
    final engine = await AppTransfers.open(
      lifecycle: lifecycle,
      transports: const [],
      online: true,
      l10n: AppLocalizationsEn.new,
      store: store,
      directory: '${folder.path}/transfers',
      envelope: FakeTransferEnvelope(),
      downloads: TransferDownloads(
        fetcher: files.fetcher,
        resolver: ContentMediaResolver(known),
        store: store,
      ),
    );
    addTearDown(engine.dispose);
    return (server, engine.tracked);
  }

  Future<SaveResult> save(TrackedTransfers transfers, FakeMediaSaver saver) =>
      saver
          .saveContent([
            SaveRequest(
              key,
              name: notes.name,
              mimeType: notes.mimeType,
              kind: SaveItemKind.file,
            ),
          ], ChatSaveWiring.downloads)
          .results
          .then((results) => results.single);

  test('a document of a message is downloaded, saved as the server has it, '
      'and saved again without asking', () async {
    final (server, transfers) = await open();
    final saver = FakeMediaSaver(transfers: transfers);
    expect(await transfers.leaseFile(key), isNull);

    expect(await save(transfers, saver), isA<SaveResult$Saved>());
    final lease = await transfers.leaseFile(key);
    final stored = await rootBundle.load(notes.assetPath);
    expect(await File(lease!.path).readAsBytes(), stored.buffer.asUint8List());
    await lease.release();

    final asked = server.asked;
    server.cut = true;
    expect(await save(transfers, saver), isA<SaveResult$Saved>());
    expect(server.asked, asked);
  });

  test('a document whose server is not reached fails, and is downloaded when '
      'asked for again', () async {
    final (server, transfers) = await open();
    server.cut = true;
    final watched = transfers.watch(key);
    transfers.download(key);
    await Future<void>.delayed(const Duration(milliseconds: 200));
    printOnFailure('${watched.value}');
    expect(watched.value, isA<AssetTransfer$Failed>());

    server.cut = false;
    transfers.download(key);
    await Future<void>.delayed(const Duration(milliseconds: 300));
    final lease = await transfers.leaseFile(key);
    expect(lease, isNotNull);
    await lease?.release();
  });

  test(
    'a document the server does not have ends failed, not waiting',
    () async {
      final (_, transfers) = await open();
      const other = MediaKey.remote('document:unheard-of');
      final watched = transfers.watch(other);
      transfers.download(other);
      for (var i = 0; i < 50 && watched.value is! AssetTransfer$Failed; i++) {
        await Future<void>.delayed(const Duration(milliseconds: 5));
      }
      expect(watched.value, isA<AssetTransfer$Failed>());
    },
  );
}
