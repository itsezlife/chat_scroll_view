/// The Files page as the app's attach sheet wires it: the files the user
/// sent, their search, the app's empty states.
///
/// **Seam:** [ChatAttach.open] over the app's test dependencies and message
/// cache, on both sheet platforms. The device's own sources are the
/// platform's, which has none here.
library;

import 'dart:convert';
import 'dart:io';

import 'package:attach_model/attach_model.dart';
import 'package:bulletins/bulletins.dart';
import 'package:chat_composer/chat_composer.dart';
import 'package:chat_scroll_view/chat_scroll_view.dart'
    show ChatPreImeBackBinding;
import 'package:chat_scroll_view_example/src/backend/fake/chat_server_message.dart';
import 'package:chat_scroll_view_example/src/common/l10n/generated/app_localizations.dart';
import 'package:chat_scroll_view_example/src/common/model/outgoing_payload.dart';
import 'package:chat_scroll_view_example/src/common/model/outgoing_source.dart';
import 'package:chat_scroll_view_example/src/feature/app/widget/app_chrome.dart';
import 'package:chat_scroll_view_example/src/feature/chat/model/chat_action_outcome.dart';
import 'package:chat_scroll_view_example/src/feature/composer/controller/chat_attach.dart';
import 'package:chat_scroll_view_example/src/feature/composer/widget/attach_surfaces_screen.dart';
import 'package:chat_scroll_view_example/src/feature/composer/widget/files_notice_sticker.dart';
import 'package:chrome_foundation/testing.dart';
import 'package:content_model/content_model.dart' hide RichText;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mpx_core/mpx_core.dart' show MediaKey, PreparedMedia;
import 'package:mpx_library/mpx_library.dart';
import 'package:mpx_transfer/mpx_transfer.dart' show PublishSource;
import 'package:mpx_ui/mpx_ui.dart';

import '../../../support/chat_actions_fake.dart';
import '../../../support/test_account.dart';
import '../../../support/test_dependencies.dart';
import '../../../support/test_l10n.dart';

/// Notes the names of the files each send goes out with.
final class _Sends extends ChatActions$Fake {
  _Sends(this.sent);

  final List<List<String?>> sent;

  @override
  Future<ChatActionOutcome> sendPlanned(
    List<PlannedSend> sends, {
    required Map<AttachItemId, PreparedMedia> prepared,
    required Map<AttachItemId, PublishSource> sources,
    required List<List<Rect?>> origins,
  }) async {
    sent.addAll([
      for (final send in sends)
        switch (send) {
          PlannedSend$Single(:final item) => [item.facts.name],
          PlannedSend$Group(:final items) => [
            for (final item in items) item.facts.name,
          ],
          PlannedSend$Text() => const [],
        },
    ]);
    return const ChatActionOutcome.quiet();
  }
}

/// The chat's attach host with its Files page open.
final class _Rig {
  _Rig(this.attach, this.sent);

  final ChatAttach attach;

  /// The names of the files each send went out with.
  final List<List<String?>> sent;

  /// A chat whose user sent [files] before, a day apart, the last newest.
  static Future<_Rig> open(WidgetTester tester, List<String> files) async {
    final messenger = tester.binding.defaultBinaryMessenger;
    for (final name in [
      'dev.mpx.device_signals',
      'dev.mpx.library',
      'dev.mpx.library/events',
      'dev.mpx.library/files',
      'chat_scroll_view_example/paths',
    ]) {
      final channel = MethodChannel(name);
      messenger.setMockMethodCallHandler(channel, (_) async => null);
      addTearDown(() => messenger.setMockMethodCallHandler(channel, null));
    }
    addTearDown(ChatPreImeBackBinding.debugReset);
    tester.view
      ..physicalSize = const Size(400, 800)
      ..devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final folder = Directory.systemTemp.createTempSync('sent_files');
    addTearDown(() => folder.deleteSync(recursive: true));
    final dependencies = (await tester.runAsync(() async {
      final dependencies = await createTestDependencies(
        // No library, no Gallery: the sheet opens on Files.
        mediaLibrary: () => null,
      );
      await dependencies.messageCache.put(const CachedChatId('chat'), [
        for (final (index, name) in files.indexed)
          _row(
            index + 1,
            name,
            (File('${folder.path}/$name')..writeAsStringSync('text')).path,
          ),
      ]);
      return dependencies;
    }))!;
    addTearDown(dependencies.dispose);
    final bulletins = BulletinController(
      policy: const BulletinPolicy.android(),
    );
    addTearDown(bulletins.dispose);
    final composer = ComposerController();
    addTearDown(composer.dispose);
    final sent = <List<String?>>[];
    final attach = ChatAttach(
      dependencies: dependencies.chat.attach,
      surfaces: AttachSurfaces$Screen(dependencies.editor),
      composer: composer,
      l10n: () => TestL10n.en,
      bulletins: BulletinSurfaces()..register(bulletins),
      actions: _Sends(sent),
    );
    addTearDown(attach.dispose);
    late BuildContext home;
    await tester.pumpWidget(
      MaterialApp(
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        builder: (context, child) =>
            AppChrome(dependencies: dependencies.chrome, child: child!),
        home: Scaffold(
          body: Builder(
            builder: (context) {
              home = context;
              return const SizedBox.expand();
            },
          ),
        ),
      ),
    );
    attach.open(home).ignore();
    final rig = _Rig(attach, sent);
    await rig.settle(tester);
    return rig;
  }

  // As the account sync keeps a message of the in-process server.
  static CachedMessage _row(int id, String name, String path) {
    final at = DateTime.utc(2026, 1, id);
    return CachedMessage(
      id: id,
      sender: TestAccount.me.name,
      createdAt: at,
      updatedAt: at,
      body: jsonEncode(
        const ChatServerMessageCodec().encode(
          ChatServerMessage(
            id: id,
            sender: TestAccount.me.name,
            body: '',
            sentAt: at,
            media: {
              '${MediaItemId('m$id')}': const OutgoingMediaItemCodec().encode(
                OutgoingMediaItem(
                  mediaKey: MediaKey.remote('local:$id'),
                  kind: MediaItemKind.file,
                  byteSize: 1500,
                  fileName: name,
                  source: OutgoingSource.file(path),
                ),
              ),
            },
          ),
        ),
      ),
    );
  }

  /// Lets the sheet move and the sources read: the database and the files
  /// answer in real time.
  Future<void> settle(WidgetTester tester) async {
    for (var i = 0; i < 12; i++) {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 5)),
      );
      await tester.pump(const Duration(milliseconds: 100));
    }
  }

  List<String> shown(WidgetTester tester) => [
    for (final row in tester.widgetList<FileRow>(find.byType(FileRow)))
      row.name,
  ];

  Future<void> search(WidgetTester tester, String text) async {
    final browser = tester
        .widget<FileBrowserList>(find.byType(FileBrowserList))
        .controller;
    browser.openSearch();
    await settle(tester);
    await tester.enterText(find.byType(EditableText).last, text);
    await settle(tester);
  }
}

void main() {
  const platforms = TargetPlatformVariant({
    TargetPlatform.android,
    TargetPlatform.iOS,
  });

  testWidgets('lists the files the user sent, newest first', (tester) async {
    final rig = await _Rig.open(tester, ['old.txt', 'new.pdf']);
    expect(rig.shown(tester), ['new.pdf', 'old.txt']);
    expectChromeText(tester, within: find.byType(FileBrowserList));
  }, variant: platforms);

  testWidgets('finds a sent file by its name, asking the messages too', (
    tester,
  ) async {
    final rig = await _Rig.open(tester, ['report.pdf', 'notes.txt']);
    await rig.search(tester, 'rep');
    expect(rig.shown(tester), ['report.pdf']);
    // The browser found it among the recent files; the search source was
    // asked beside it and named the month.
    final results =
        tester
                .widget<FileBrowserList>(find.byType(FileBrowserList))
                .controller
                .search
                .value
            as FileSearchPhase$Results;
    expect(results.remote, isA<FileRemotePhase$Ready>());
  }, variant: platforms);

  testWidgets("no sent file is the app's sticker with the page's words", (
    tester,
  ) async {
    await _Rig.open(tester, const []);
    expect(find.byType(FilesNoticeSticker), findsOneWidget);
    final words = TestL10n.chrome.attach.files.noFiles;
    expect(find.text(words.title), findsOneWidget);
    expect(find.text(words.text), findsOneWidget);
    expectChromeText(tester, within: find.byType(FileBrowserList));
  }, variant: platforms);

  test('of the states of the gallery, those with nothing to show have the '
      'sticker, once the device holds one', () {
    const stickers = (
      empty: ContentKey.document('waiting'),
      notFound: ContentKey.document('missed'),
    );
    const access = LibraryAccess.full;
    for (final (status, sticker) in [
      (LibraryPickerStatus.denied(ask: () async {}), true),
      (LibraryPickerStatus.restricted(ask: () async {}), true),
      (const LibraryPickerStatus.empty(access: access), true),
      (
        LibraryPickerStatus.failed(
          access: access,
          error: 'no',
          retry: () async {},
        ),
        false,
      ),
      (const LibraryPickerStatus.notAllowed(access: access), false),
      (const LibraryPickerStatus.loading(access: access), false),
      (const LibraryPickerStatus.undetermined(), false),
    ]) {
      expect(
        FilesNoticeSticker.ofGallery(stickers, status),
        sticker ? isA<FilesNoticeSticker>() : isNull,
        reason: '$status',
      );
      expect(FilesNoticeSticker.ofGallery(null, status), isNull);
    }
  });

  testWidgets("a search without a match is the app's sticker", (tester) async {
    final rig = await _Rig.open(tester, ['notes.txt']);
    await rig.search(tester, 'zzz');
    expect(find.byType(FilesNoticeSticker), findsOneWidget);
    expect(find.textContaining('zzz'), findsWidgets);
  }, variant: platforms);

  testWidgets(
    'a tapped file is sent again',
    (tester) async {
      final rig = await _Rig.open(tester, ['notes.txt']);
      await tester.tap(find.byType(FileRow));
      await rig.settle(tester);
      expect(rig.sent, [
        ['notes.txt'],
      ]);
    },
    variant: TargetPlatformVariant.only(TargetPlatform.iOS),
  );
}
