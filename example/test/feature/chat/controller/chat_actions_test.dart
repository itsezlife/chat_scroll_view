/// The user's commands on an open chat: what each comes to, by what the user
/// may do there and by how far the message is on its way.
///
/// **Seam:** [ChatActions] over the real outbox, rights, protection, saves
/// and selection of one chat, everything beyond them in memory
/// ([ChatActionsRig]); no widget is built.
library;

import 'package:attach_model/attach_model.dart';
import 'package:attach_model/testing.dart';
import 'package:bulletins/bulletins.dart';
import 'package:chat_capabilities/chat_capabilities.dart';
import 'package:chat_scroll_view/chat_scroll_view.dart';
import 'package:chat_scroll_view_example/src/backend/fake/fixtures/bundled_photos.dart';
import 'package:chat_scroll_view_example/src/backend/fake/fixtures/video_sticker_pack.dart';
import 'package:chat_scroll_view_example/src/common/l10n/not_built.dart';
import 'package:chat_scroll_view_example/src/common/model/chat_message.dart';
import 'package:chat_scroll_view_example/src/common/model/sticker_message_body.dart';
import 'package:chat_scroll_view_example/src/common/util/chat_copy_feedback.dart';
import 'package:chat_scroll_view_example/src/feature/capabilities/controller/chat_protection.dart';
import 'package:chat_scroll_view_example/src/feature/chat/model/chat_action_outcome.dart';
import 'package:chat_scroll_view_example/src/feature/composer/model/chat_outgoing_message.dart';
import 'package:chat_scroll_view_example/src/feature/media_save/controller/chat_media_saves.dart';
import 'package:chat_scroll_view_example/src/feature/media_save/model/chat_save_entries.dart';
import 'package:content_assets/content_assets.dart' show ContentKeyMedia;
import 'package:content_model/content_model.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:message_media/message_media.dart'
    show LinkPreviewZone, MediaItemAction;
import 'package:mpx_core/mpx_core.dart'
    show MediaDimensions, PreparedKind, PreparedMedia;
import 'package:mpx_transfer/mpx_transfer.dart';

import '../../../support/chat_actions_rig.dart';

const _text = 1;
const _sticker = 2;
const _protected = 3;
const _album = 4;
const _protectedAlbum = 5;

final _photo = MediaItem(
  id: const MediaItemId('p'),
  descriptor: BundledPhotos.harbour.descriptor,
);
final _file = MediaItem(
  id: const MediaItemId('f'),
  kind: MediaItemKind.file,
  descriptor: const ContentDescriptor(
    key: ContentKey.document('doc-f'),
    fileName: 'report.pdf',
    mimeType: 'application/pdf',
  ),
);

class _Source extends ChatDataSource {
  _Source() {
    ChatMessage$User message(
      int id,
      String content, {
      bool isProtected = false,
      List<MediaItem> media = const [],
    }) => ChatMessage$User(
      id: id,
      sender: 'User',
      createdAt: DateTime(2026),
      updatedAt: DateTime(2026),
      content: content,
      isProtected: isProtected,
      media: media,
    );
    upsertMessages(<IChatMessage>[
      message(_text, 'hello **there**'),
      message(_sticker, StickerMessageBody.of(VideoStickerPack.stickers.first)),
      message(_protected, 'secret', isProtected: true),
      message(_album, 'caption', media: [_photo, _file]),
      message(
        _protectedAlbum,
        'kept',
        isProtected: true,
        media: [_photo, _file],
      ),
    ]);
  }

  @override
  Future<List<IChatMessage>> fetchRange({
    required int fromId,
    required int toId,
  }) async => const <IChatMessage>[];
}

final _cats = Pack(
  id: const PackId('cats'),
  kind: PackKind.stickers,
  title: 'Cats',
  items: const [],
);
final _faces = Pack(
  id: const PackId('faces'),
  kind: PackKind.emoji,
  title: 'Faces',
  items: const [],
);

const _denied = Capability.denied(DenialReason.everyone());

final _isQuiet = isA<ChatActionOutcome$Quiet>();

Matcher _isDenied(CapabilityAction action, [DenialReason? reason]) {
  final denied = isA<ChatActionOutcome$Denied>().having(
    (outcome) => outcome.action,
    'action',
    action,
  );
  return reason == null
      ? denied
      : denied.having((outcome) => outcome.reason, 'reason', reason);
}

Matcher _isNotBuilt(NotBuilt feature) => isA<ChatActionOutcome$NotBuilt>()
    .having((outcome) => outcome.feature, 'feature', feature);

Matcher _isCopied(ChatCopyKind kind, Object text) =>
    isA<ChatActionOutcome$Done>().having(
      (outcome) => outcome.notice,
      'notice',
      isA<ChatActionNotice$Copied>()
          .having((notice) => notice.kind, 'kind', kind)
          .having((notice) => notice.text, 'text', text),
    );

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late _Source source;

  setUp(() {
    source = _Source();
    addTearDown(source.dispose);
  });

  ChatActionsRig start({
    ChatCapabilities initial = const ChatCapabilities(
      editing: EditingCapabilities.unrestricted,
    ),
    ChatSelectionPolicy policy = const ChatSelectionPolicy.mobile(),
  }) {
    final selection = ChatSelectionController(policy: policy, chatId: 'chat-1');
    addTearDown(selection.dispose);
    return ChatActionsRig(
      source,
      initial: initial,
      selection: selection,
      packs: [_cats, _faces],
      shares: true,
    );
  }

  void on(TargetPlatform platform) {
    debugDefaultTargetPlatformOverride = platform;
    addTearDown(() => debugDefaultTargetPlatformOverride = null);
  }

  Future<String?> clipboardOf(ChatActionsRig rig) async =>
      (await rig.clipboard.read())?.plain;

  // The newest row: what was sent last.
  ChatMessage$User newest() =>
      source.getMessage(source.newestKnownId!)! as ChatMessage$User;

  group('send', () {
    test('shows the row at once and tells who listens, once each', () async {
      final rig = start();
      await rig.bound.binding.restore();
      var heard = 0;
      rig.actions.addSentListener(() => heard++);

      expect(rig.actions.sendText('hi'), _isQuiet);
      expect(newest().text, 'hi');
      expect(
        await rig.actions.sendComposed(const ChatOutgoingMessage(body: 'two')),
        _isQuiet,
      );
      expect(newest().text, 'two');
      expect(heard, 2);
      await pumpEventQueue();
    });

    test("is denied over the chat's limit: no row, nobody told, the "
        'denial shown once', () async {
      final rig = start(
        initial: const ChatCapabilities(limits: ChatLimits(messageLength: 3)),
      );
      await rig.bound.binding.restore();
      final before = source.newestKnownId;
      var heard = 0;
      rig.actions.addSentListener(() => heard++);

      expect(
        rig.actions.sendText('long'),
        _isDenied(CapabilityAction.sendText),
      );
      expect(source.newestKnownId, before);
      expect(heard, 0);
      expect(rig.denial, isNotNull);
    });

    test("starts slow mode's wait, in which the next is denied", () async {
      final rig = start(
        initial: const ChatCapabilities(
          slowMode: SlowMode.active(interval: Duration(minutes: 1)),
        ),
      );
      await rig.bound.binding.restore();

      expect(rig.actions.sendText('one'), _isQuiet);
      expect(rig.actions.sendText('two'), _isDenied(CapabilityAction.sendNow));
      await pumpEventQueue();
    });

    test("of the sheet's plan shows each message's caption beside its items, "
        'none without one', () async {
      final rig = start();
      await rig.bound.binding.restore();
      Future<ChatMessage$User> send(PlannedSend planned) async {
        final outcome = await rig.actions.sendPlanned(
          [planned],
          prepared: const {},
          sources: const {},
          origins: [
            switch (planned) {
              PlannedSend$Group(:final items) => [for (final _ in items) null],
              PlannedSend$Single() => const [null],
              PlannedSend$Text() => const [],
            },
          ],
        );
        expect(outcome, _isQuiet);
        return newest();
      }

      List<PlannedSend> plan(List<AttachItem> items, [String caption = '']) =>
          (planSend(
                    SendRequest(items: items, caption: RichText.plain(caption)),
                    const AttachPolicy.android(),
                    const AttachLimits(),
                  )
                  as SendPlan$Ready)
              .sends;

      final album = await send(
        plan([AttachItems.photo('a'), AttachItems.photo('b')], 'both').single,
      );
      expect(album.text, 'both');
      expect(album.media, hasLength(2));
      final bare = await send(plan([AttachItems.photo('c')]).single);
      expect(bare.text, isEmpty);
      final words = await send(const PlannedSend.text(RichText.plain('words')));
      expect(words.text, 'words');
    });

    test('of pasted media is not built', () {
      expect(
        start().actions.sendPasted(const []),
        _isNotBuilt(NotBuilt.pastedMedia),
      );
    });
  });

  group('a message on its way', () {
    // Two photos ready to upload: the message stays on its way until told.
    Future<int> sendPhoto(ChatActionsRig rig) async {
      await rig.bound.binding.restore();
      await rig.actions.sendPlanned(
        [
          PlannedSend.group([
            AttachItems.photo('a'),
            AttachItems.photo('b'),
          ], form: SendForm.media),
        ],
        prepared: {
          for (final id in ['a', 'b'])
            AttachItemId(id): PreparedMedia(
              kind: PreparedKind.photo,
              path: '/$id.jpg',
              isOriginal: false,
              byteSize: 100,
              dimensions: const MediaDimensions(480, 270),
            ),
        },
        sources: const {},
        origins: const [
          [null, null],
        ],
      );
      await pumpEventQueue();
      return newest().id;
    }

    void fail(ChatActionsRig rig) {
      final job = rig.transfers.jobs.last;
      const reason = PublishFailureReason('network');
      rig.transfers.setState(
        job.id,
        const PublishJobState.failed(
          stage: PublishStage.upload,
          reason: reason,
          retryable: true,
        ),
        items: {
          for (final item in job.items)
            item.itemId: const PublishItemState.failed(
              stage: PublishStage.upload,
              reason: reason,
              retryable: true,
            ),
        },
      );
    }

    test('is cancelled whole, its row gone', () async {
      final rig = start();
      final id = await sendPhoto(rig);
      expect(rig.actions.delivery.isSending(id), isTrue);

      expect(rig.actions.deleteUnsent(id), _isQuiet);
      await pumpEventQueue();

      expect(rig.transfers.cancelled, hasLength(1));
      expect(source.getMessage(id), isNot(isA<ChatMessage$User>()));
    });

    test('loses the one item whose sending is cancelled', () async {
      final rig = start();
      final id = await sendPhoto(rig);
      final item = newest().media.first;

      expect(rig.actions.cancelSending(id, item), _isQuiet);
      await pumpEventQueue();

      expect(rig.transfers.cancelled, isEmpty);
      expect(rig.transfers.removedItems.single.$2, '${item.id}');
    });

    test('that failed is sent again, once for a burst', () async {
      final rig = start();
      final id = await sendPhoto(rig);
      fail(rig);
      await pumpEventQueue();
      expect(rig.actions.delivery.isFailed(id), isTrue);

      for (var i = 0; i < 5; i++) {
        expect(rig.actions.retry(id), _isQuiet);
      }
      await pumpEventQueue();

      expect(rig.actions.delivery.isFailed(id), isFalse);
    });

    test('that failed is deleted', () async {
      final rig = start();
      final id = await sendPhoto(rig);
      fail(rig);
      await pumpEventQueue();

      rig.actions
        ..deleteUnsent(id)
        ..deleteUnsent(id);
      await pumpEventQueue();

      expect(rig.transfers.cancelled, hasLength(1));
      expect(source.getMessage(id), isNot(isA<ChatMessage$User>()));
    });
  });

  group('edit', () {
    test('takes the text to the composer and ends the selection', () {
      final rig = start();
      rig.selection.startSelection(_text);

      expect(
        rig.actions.editSelected(),
        isA<ChatActionOutcome$Edits>()
            .having((o) => o.messageId, 'message', _text)
            .having((o) => o.content, 'content', 'hello **there**')
            .having((o) => o.caption, 'caption', isFalse),
      );
      expect(rig.selection.isSelectionMode, isFalse);
    });

    test("of a media message is its caption's", () {
      expect(
        start().actions.beginEdit(_album),
        isA<ChatActionOutcome$Edits>().having(
          (o) => o.caption,
          'caption',
          isTrue,
        ),
      );
    });

    test('of a sticker, of a message not there or of two selected is '
        'nothing', () {
      final rig = start();
      expect(rig.actions.canEdit(_sticker), isFalse);
      expect(rig.actions.beginEdit(_sticker), _isQuiet);
      expect(rig.actions.beginEdit(99), _isQuiet);
      rig.selection
        ..startSelection(_text)
        ..toggle(_album);
      expect(rig.actions.editSelected(), _isQuiet);
      expect(rig.selection.count, 2, reason: 'the selection stays');
    });

    test('saves the new text at once', () async {
      final rig = start();
      await rig.bound.binding.restore();

      expect(await rig.actions.edit(_text, 'changed'), _isQuiet);
      expect((source.getMessage(_text)! as ChatMessage$User).text, 'changed');
      await pumpEventQueue();
    });
  });

  group('delete', () {
    test('takes the selected messages away and ends the selection', () async {
      final rig = start();
      await rig.bound.binding.restore();
      rig.selection
        ..startSelection(_text)
        ..toggle(_album);

      expect(rig.actions.deleteSelected(), _isQuiet);
      expect(source.getMessage(_text), isNot(isA<ChatMessage$User>()));
      expect(source.getMessage(_album), isNot(isA<ChatMessage$User>()));
      expect(source.getMessage(_sticker), isA<ChatMessage$User>());
      expect(rig.selection.isSelectionMode, isFalse);
      await pumpEventQueue();
    });

    test('of one item keeps the others, the caption and the protection; of '
        'the last, the message goes', () async {
      final rig = start();
      await rig.bound.binding.restore();

      expect(rig.actions.deleteItem(_protectedAlbum, _photo), _isQuiet);
      final left = source.getMessage(_protectedAlbum)! as ChatMessage$User;
      expect(left.media, [_file]);
      expect(left.text, 'kept');
      expect(left.isProtected, isTrue);
      expect(
        rig.actions.forward([_protectedAlbum]),
        _isDenied(CapabilityAction.forward),
        reason: 'still protected',
      );

      rig.actions.deleteItem(_protectedAlbum, _file);
      expect(
        source.getMessage(_protectedAlbum),
        isNot(isA<ChatMessage$User>()),
      );
      await pumpEventQueue();
    });

    test('in the viewer is not built', () {
      expect(
        start().actions.deleteViewed(_album, _photo),
        _isNotBuilt(NotBuilt.delete),
      );
    });
  });

  group('copy', () {
    test('the selected messages: a phone ends the selection, a desktop keeps '
        'it', () async {
      for (final (policy, selected) in const [
        (ChatSelectionPolicy.mobile(), false),
        (ChatSelectionPolicy.desktop(), true),
      ]) {
        final rig = start(policy: policy);
        rig.selection.startSelection(_text);

        expect(
          rig.actions.copySelected(),
          _isCopied(ChatCopyKind.messages, contains('hello there')),
        );
        expect(await clipboardOf(rig), contains('hello there'));
        expect(rig.selection.isSelectionMode, selected);
      }
    });

    test('a link and code, by what they are', () async {
      final rig = start();
      expect(
        await rig.actions.copyLink('https://a.b'),
        _isCopied(ChatCopyKind.link, 'https://a.b'),
      );
      expect(await clipboardOf(rig), 'https://a.b');
      expect(
        await rig.actions.copyCode(_text, 'x = 1'),
        _isCopied(ChatCopyKind.code, 'x = 1'),
      );
      expect(await clipboardOf(rig), 'x = 1');
    });

    test("a text selection that has gone since is the menu's snapshot; an "
        'empty one is nothing', () async {
      final rig = start();
      expect(
        await rig.actions.copyTextSelection(_text, 'hell'),
        _isCopied(ChatCopyKind.textSelection, 'hell'),
      );
      expect(await clipboardOf(rig), 'hell');
      expect(await rig.actions.copyTextSelection(_text, ''), _isQuiet);
    });

    test('is denied for a protected message, once each, and an address is '
        'still copied', () async {
      final rig = start();
      const reason = DenialReason.other(
        ChatProtectionBinding.protectedMessageTag,
      );
      expect(
        await rig.actions.copyMessages([_text, _protected]),
        _isDenied(CapabilityAction.copy),
      );
      expect(rig.denial, isNotNull);
      expect(
        await rig.actions.copyCode(_protected, 'x'),
        _isDenied(CapabilityAction.copy, reason),
      );
      expect(
        await rig.actions.copyTextSelection(_protected, 'x'),
        _isDenied(CapabilityAction.copy),
      );
      expect(
        rig.actions.actOn(_protectedAlbum, _file, MediaItemAction.copyFileName),
        _isDenied(CapabilityAction.copy),
      );
      expect(await rig.clipboard.read(), isNull);

      await rig.actions.copyLink('https://a.b');
      expect(await clipboardOf(rig), 'https://a.b');
    });

    test("a file's name", () async {
      final rig = start();
      expect(
        rig.actions.actOn(_album, _file, MediaItemAction.copyFileName),
        isA<ChatActionOutcome$Done>().having(
          (o) => o.notice,
          'notice',
          isA<ChatActionNotice$FileNameCopied>(),
        ),
      );
      expect(await clipboardOf(rig), 'report.pdf');
    });
  });

  test('a reaction is set by the chat, and nothing is told of it', () {
    final rig = start();
    const thumb = Reaction.emoji('👍');
    expect(rig.actions.react(_text, thumb), _isQuiet);
    expect(rig.bound.reactions.effectiveAt(_text).own, [thumb]);
  });

  group('forward, reply and pin', () {
    test('are not built', () {
      final actions = start().actions;
      expect(actions.forward([_text, _album]), _isNotBuilt(NotBuilt.forward));
      expect(actions.reply(_text), _isNotBuilt(NotBuilt.reply));
      expect(actions.pin(_text), _isNotBuilt(NotBuilt.pin));
    });

    test('a forward is denied for a protected message and in a chat that '
        'turned protection on since', () {
      final rig = start();
      expect(
        rig.actions.forward([_text, _protected]),
        _isDenied(CapabilityAction.forward),
      );
      expect(rig.denial, isNotNull);

      rig.rights.set(
        const ChatCapabilities(protection: ChatProtection(forward: false)),
      );
      expect(
        rig.actions.forward([_album]),
        _isDenied(CapabilityAction.forward, const DenialReason.everyone()),
      );
    });
  });

  test('a denial shows on the surface the command was run from, a viewer or '
      'a sheet over the chat, never behind it', () async {
    final rig = start();
    final viewer = BulletinController();
    addTearDown(viewer.dispose);
    rig.surfaces.register(viewer);

    rig.actions.saveViewed(rig.saves.forViewer(_protectedAlbum), _photo);
    final save = viewer.current.value?.bulletin.message;
    expect(save, isNotNull);
    rig.actions.forward([_protectedAlbum]);
    expect(viewer.current.value?.bulletin.message, isNot(save));
    expect(rig.denial, isNull);
  });

  group('save', () {
    test('starts one job for an album, once for a burst', () {
      final rig = start();
      expect(
        rig.actions.saveEntryOf(_album, [_photo, _file]),
        isNull,
        reason: 'a photo and a file go to different places',
      );
      final entry = rig.actions.saveEntryOf(_album, [_photo])!;
      for (var i = 0; i < 5; i++) {
        expect(
          rig.actions.save(
            _album,
            [_photo, _file],
            entry,
            source: ChatSaveSource.album,
          ),
          _isQuiet,
        );
      }
      expect(rig.saver.contentBatches.single.requests, hasLength(2));
    });

    test('of the selection ends it once started', () {
      final rig = start();
      rig.selection.startSelection(_album);
      final entry = ChatSaveEntries.android.entryOf(MediaItemKind.file);

      expect(rig.actions.saveSelected(entry), _isQuiet);
      expect(rig.saver.contentBatches, hasLength(1));
      expect(rig.selection.isSelectionMode, isFalse);
    });

    test('is denied for a protected message, from the menu, the selection '
        'and the viewer', () {
      final rig = start();
      final entry = ChatSaveEntries.android.entryOf(MediaItemKind.photo);
      expect(
        rig.actions.save(
          _protectedAlbum,
          [_photo],
          entry,
          source: ChatSaveSource.menu,
        ),
        _isDenied(CapabilityAction.save),
      );
      rig.selection.startSelection(_protectedAlbum);
      expect(rig.actions.saveSelected(entry), _isDenied(CapabilityAction.save));
      expect(rig.selection.isSelectionMode, isTrue);
      expect(
        rig.actions.saveViewed(rig.saves.forViewer(_protectedAlbum), _photo),
        _isDenied(CapabilityAction.save),
      );
      expect(rig.saver.contentBatches, isEmpty);
      expect(rig.denial, isNotNull);
    });

    test('a GIF among the user\'s is a library edit, denied for a protected '
        'message', () {
      final rig = start();
      const gif = ContentKey.document('gif');
      expect(
        rig.actions.saveGif(_text, gif),
        isA<ChatActionOutcome$Done>().having(
          (o) => o.notice,
          'notice',
          isA<ChatActionNotice$LibraryEdited>(),
        ),
      );
      expect(rig.library.savedGifs.value, [gif]);
      expect(
        rig.actions.saveGif(_protected, const ContentKey.document('other')),
        _isDenied(CapabilityAction.save),
      );
      expect(rig.library.savedGifs.value, [gif]);
    });
  });

  group('share', () {
    test("hands a file on the device to the system; a picture's is not "
        'built', () async {
      final rig = start();
      rig.localContent.setFile(_file.descriptor.key.mediaKey, '/f');
      expect(rig.actions.actOn(_album, _file, MediaItemAction.share), _isQuiet);
      await pumpEventQueue();
      expect(rig.shared, ['report.pdf']);
      expect(
        rig.actions.actOn(_album, _photo, MediaItemAction.share),
        _isNotBuilt(NotBuilt.share),
      );
      expect(
        rig.actions.actOn(_album, _photo, MediaItemAction.copyImage),
        _isNotBuilt(NotBuilt.copyImage),
      );
    });

    test('is denied for a protected message', () async {
      final rig = start();
      rig.localContent.setFile(_file.descriptor.key.mediaKey, '/f');
      expect(
        rig.actions.actOn(_protectedAlbum, _file, MediaItemAction.share),
        isA<ChatActionOutcome$Denied>(),
      );
      await pumpEventQueue();
      expect(rig.shared, isEmpty);
    });
  });

  group('a pack', () {
    test('opens by what it holds; content of no pack opens nothing', () async {
      final rig = start();
      Matcher opens(PackKind kind, {required bool canPick}) =>
          isA<ChatActionOutcome$OpensPack>()
              .having((o) => o.kind, 'kind', kind)
              .having((o) => o.canPick, 'canPick', canPick);
      expect(
        await rig.libraryActions.openPack(_cats.id),
        opens(PackKind.stickers, canPick: true),
      );
      expect(await rig.libraryActions.openPack(null), _isQuiet);

      rig.rights.set(
        const ChatCapabilities(sending: SendingCapabilities(stickers: _denied)),
      );
      expect(
        await rig.libraryActions.openPack(_cats.id),
        opens(PackKind.stickers, canPick: false),
      );
      expect(
        await rig.libraryActions.openPack(_faces.id),
        opens(PackKind.emoji, canPick: true),
        reason: 'emoji are text',
      );
    });

    test('is added at once; a phone removes it with Undo, a desktop asks '
        'first', () async {
      on(TargetPlatform.android);
      final rig = start();
      await rig.packs.lookup(_cats.id);
      final install = LibraryEdit$InstallPack(_cats.id, _cats.kind);
      final remove = LibraryEdit$RemovePack(_cats.id, _cats.kind);

      expect(
        rig.libraryActions.editPack(install),
        isA<ChatActionOutcome$Done>(),
      );
      expect(rig.library.installStateOf(_cats.id), PackInstallState.installed);
      final removed = rig.libraryActions.editPack(remove);
      expect(
        rig.library.installStateOf(_cats.id),
        PackInstallState.notInstalled,
      );
      switch (removed) {
        case ChatActionOutcome$Done(
          notice: ChatActionNotice$PacksEdited(:final edits),
        ):
          edits.undo();
        case _:
          fail('no Undo in $removed');
      }
      expect(rig.library.installStateOf(_cats.id), PackInstallState.installed);

      debugDefaultTargetPlatformOverride = TargetPlatform.macOS;
      final asked = rig.libraryActions.editPack(remove);
      expect(
        rig.library.installStateOf(_cats.id),
        PackInstallState.installed,
        reason: 'only asked',
      );
      switch (asked) {
        case ChatActionOutcome$AsksPackRemoval(:final requests):
          expect(rig.libraryActions.applyPackEdits(requests), _isQuiet);
        case _:
          fail('nothing asked in $asked');
      }
      expect(
        rig.library.installStateOf(_cats.id),
        PackInstallState.notInstalled,
      );
      await pumpEventQueue();
      expect(rig.library.committed.last, remove);
    });
  });

  test("a link preview's card opens its page; its button is not built", () {
    final rig = start();
    final page = LinkPreview(url: Uri.parse('https://a.test/x'));
    expect(
      rig.actions.openLinkPreview(LinkPreviewZone.body, page),
      isA<ChatActionOutcome$OpensLink>().having(
        (opened) => opened.url,
        'url',
        'https://a.test/x',
      ),
    );
    expect(
      rig.actions.openLinkPreview(LinkPreviewZone.button, page),
      isA<ChatActionOutcome$NotBuilt>().having(
        (missing) => missing.feature,
        'feature',
        NotBuilt.pageInPlace,
      ),
    );
  });

  test('a send is heard once by a listener added twice, and no more once it '
      'is taken off', () {
    final rig = start();
    var heard = 0;
    void hear() => heard++;
    rig.actions
      ..addSentListener(hear)
      ..addSentListener(hear)
      ..sendText('one');
    expect(heard, 1);
    rig.actions
      ..removeSentListener(hear)
      ..sendText('two');
    expect(heard, 1);
  });

  test('the commands on the library of a closed chat do nothing', () async {
    final rig = start();
    await rig.packs.lookup(_cats.id);
    rig.libraryActions.dispose();
    for (final outcome in [
      await rig.libraryActions.openPack(_cats.id),
      rig.libraryActions.openEmojiPacks([_faces.id]),
      rig.libraryActions.editPack(
        LibraryEdit$InstallPack(_cats.id, _cats.kind),
      ),
      rig.libraryActions.edit(
        const LibraryEdit.saveGif(ContentKey.document('gif')),
      ),
    ]) {
      expect(outcome, _isQuiet);
    }
    expect(rig.library.savedGifs.value, isEmpty);
    expect(rig.library.installStateOf(_cats.id), PackInstallState.notInstalled);
  });

  test('a closed chat does nothing, whatever is asked', () async {
    final rig = start();
    await rig.bound.binding.restore();
    final newestId = source.newestKnownId;
    var heard = 0;
    rig.actions
      ..addSentListener(() => heard++)
      ..dispose()
      ..dispose();

    final entry = ChatSaveEntries.android.entryOf(MediaItemKind.photo);
    for (final outcome in [
      rig.actions.sendText('late'),
      rig.actions.beginEdit(_text),
      rig.actions.delete([_text]),
      rig.actions.deleteItem(_album, _photo),
      rig.actions.copySelected(),
      await rig.actions.copyMessages([_text]),
      await rig.actions.copyLink('https://a.b'),
      rig.actions.forward([_protected]),
      rig.actions.reply(_text),
      rig.actions.save(_album, [_photo], entry, source: ChatSaveSource.menu),
      rig.actions.actOn(_album, _file, MediaItemAction.share),
      rig.actions.showMessage(_text),
      rig.actions.saveGif(_text, const ContentKey.document('gif')),
    ]) {
      expect(outcome, _isQuiet);
    }
    expect(heard, 0);
    expect(source.newestKnownId, newestId);
    expect(source.getMessage(_text), isA<ChatMessage$User>());
    expect(
      (source.getMessage(_album)! as ChatMessage$User).media,
      hasLength(2),
    );
    expect(await rig.clipboard.read(), isNull);
    expect(rig.saver.contentBatches, isEmpty);
    expect(rig.library.savedGifs.value, isEmpty);
    expect(rig.denial, isNull);
  });
}
