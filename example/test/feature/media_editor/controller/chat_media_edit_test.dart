/// A sent message's media changed while it is edited: what the bar offers on
/// each platform, and every way from an entry to the changed history, to a new
/// message, or to a refusal the user is told.
///
/// **Seam:** `ChatMediaEdit` over the real input set, attach host and outbox
/// of one generated chat; `FakeOutboxTransfers` are the publish jobs, the
/// picker is a stub, and the editor is driven through the controller its open
/// surface holds.
library;

import 'dart:async';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:attach_model/attach_model.dart';
import 'package:attach_sheet/attach_sheet.dart';
import 'package:bulletins/bulletins.dart';
import 'package:chat_capabilities/chat_capabilities.dart';
import 'package:chat_outbox/chat_outbox.dart' hide ChatId;
import 'package:chat_outbox/testing.dart';
import 'package:chat_scroll_view/chat_scroll_view.dart'
    show ChatPreImeBackBinding;
import 'package:chat_scroll_view_example/src/backend/fake/fixtures/animated_emoji_pack.dart';
import 'package:chat_scroll_view_example/src/backend/fake/fixtures/generated_chat_data_source.dart';
import 'package:chat_scroll_view_example/src/common/model/chat_id.dart';
import 'package:chat_scroll_view_example/src/common/model/chat_message.dart';
import 'package:chat_scroll_view_example/src/common/model/outgoing_source.dart';
import 'package:chat_scroll_view_example/src/feature/capabilities/controller/chat_capabilities_binding.dart';
import 'package:chat_scroll_view_example/src/feature/capabilities/model/chat_denial_strings.dart';
import 'package:chat_scroll_view_example/src/feature/chat/model/chat_action_outcome.dart';
import 'package:chat_scroll_view_example/src/feature/composer/controller/chat_attach.dart';
import 'package:chat_scroll_view_example/src/feature/composer/widget/attach_surfaces_screen.dart';
import 'package:chat_scroll_view_example/src/feature/initialization/model/dependencies.dart';
import 'package:chat_scroll_view_example/src/feature/media_editor/controller/chat_media_edit.dart';
import 'package:chat_scroll_view_example/src/feature/media_editor/model/chat_edit_strings.dart';
import 'package:chat_scroll_view_example/src/feature/media_save/data/chat_save_wiring.dart';
import 'package:chat_scroll_view_example/src/feature/message/model/message_editability.dart';
import 'package:chat_scroll_view_example/src/feature/outbox/controller/outbox_chat.dart';
import 'package:content_assets/content_assets.dart' show ContentKeyMedia;
import 'package:content_model/content_model.dart' as content;
import 'package:content_model/content_model.dart' hide RichText;
import 'package:flutter/foundation.dart' show defaultTargetPlatform;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mpx_capture/mpx_capture.dart' show CaptureFailed;
import 'package:mpx_core/mpx_core.dart' hide MediaKind;
import 'package:mpx_core/testing.dart';
import 'package:mpx_editor/mpx_editor.dart';
import 'package:mpx_library/mpx_library.dart' show IntakeFile, IntakeSource;
import 'package:mpx_transfer/mpx_transfer.dart';

import '../../../support/chat_actions_fake.dart';
import '../../../support/editor_forms.dart';
import '../../../support/input_harness.dart';
import '../../../support/test_composer.dart';
import '../../../support/test_dependencies.dart';
import '../../../support/test_l10n.dart';

const _chat = ChatId('rig-chat');
const _history = 20;
final _strings = ChatEditStrings.of(TestL10n.ru);

const Map<String, MessageEditPolicy> _policies = {
  'android': MessageEditPolicy.android,
  'ios': MessageEditPolicy.ios,
  'desktop': MessageEditPolicy.desktop,
  'web': MessageEditPolicy.web,
};

// The fake encoder with the files it names on disk, as an app's are.
final class _DiskEncoder implements PixelEncoder {
  final FakePixelEncoder _inner = FakePixelEncoder();

  @override
  Set<StillFormat> get formats => _inner.formats;

  @override
  Future<EncodedPixels> encode(
    PixelImage pixels, {
    required StillFormat format,
    int quality = 87,
    bool alpha = false,
    String? outputPath,
  }) async {
    final encoded = await _inner.encode(
      pixels,
      format: format,
      quality: quality,
      alpha: alpha,
      outputPath: outputPath,
    );
    if (outputPath case final path?) {
      File(path)
        ..parent.createSync(recursive: true)
        ..writeAsBytesSync(_inner.files[path]!);
    }
    return encoded;
  }
}

/// Sends a plan to the chat's outbox, as the app's commands do.
final class _OutboxActions extends ChatActions$Fake {
  _OutboxActions(this.outbox);

  final OutboxChat outbox;

  @override
  Future<ChatActionOutcome> sendPlanned(
    List<PlannedSend> sends, {
    required Map<AttachItemId, PreparedMedia> prepared,
    required Map<AttachItemId, PublishSource> sources,
    required List<List<Rect?>> origins,
  }) async {
    outbox.sendPlanned(
      sends,
      bodies: [
        for (final send in sends)
          switch (send) {
            PlannedSend$Single(:final caption) => caption?.plain ?? '',
            PlannedSend$Group() => '',
            PlannedSend$Text(:final caption) => caption.plain,
          },
      ],
      prepared: prepared,
      sources: sources,
      origins: origins,
    );
    return const ChatActionOutcome.quiet();
  }
}

final class _Rig {
  _Rig(this.tester, this.root);

  final WidgetTester tester;
  final Directory root;
  final transfers = FakeOutboxTransfers();
  final tracked = FakeTrackedTransfers();
  final source = GeneratedChatDataSource(messageCount: _history);
  final picks = <Completer<AttachOutcome>>[];
  DateTime now = DateTime.now();
  late Dependencies dependencies;
  late InputRig input;
  late OutboxChat outbox;
  late ChatCapabilitiesBinding rights;
  late ChatAttach attach;
  late ChatMediaEdit media;
  late BuildContext home;

  static Future<_Rig> create(
    WidgetTester tester, {
    MessageEditPolicy policy = MessageEditPolicy.android,
    ChatCapabilities rights = const ChatCapabilities(),
    bool stubsPicker = true,
    bool holdsFiles = true,
  }) async {
    final messenger = tester.binding.defaultBinaryMessenger;
    for (final name in [
      'dev.mpx.device_signals',
      'dev.mpx.library',
      'dev.mpx.library/events',
      'plugins.flutter.io/path_provider',
    ]) {
      final channel = MethodChannel(name);
      messenger.setMockMethodCallHandler(channel, (_) async => null);
      addTearDown(() => messenger.setMockMethodCallHandler(channel, null));
    }
    addTearDown(ChatPreImeBackBinding.debugReset);
    TestL10n.speakRussian(tester);
    final rig = _Rig(
      tester,
      Directory.systemTemp.createTempSync('chat_media_edit_'),
    );
    final cache = Directory('${rig.root.path}/cache')..createSync();
    messenger.setMockMethodCallHandler(
      const MethodChannel('plugins.flutter.io/path_provider'),
      (_) async => cache.path,
    );
    addTearDown(() => rig.root.deleteSync(recursive: true));
    await tester.runAsync(() async {
      for (final name in ['a', 'b', 'c', 'x']) {
        final recorder = ui.PictureRecorder();
        ui.Canvas(recorder).drawColor(const Color(0xFF3366CC), BlendMode.src);
        final image = await recorder.endRecording().toImage(80, 60);
        final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
        image.dispose();
        File(rig.path(name)).writeAsBytesSync(bytes!.buffer.asUint8List());
      }
    });
    final dependencies = rig.dependencies = (await tester.runAsync(
      () => createTestDependencies(
        outboxTransfers: rig.transfers,
        mediaLibrary: () => null,
        databaseDirectory: () async => '${rig.root.path}/app',
      ),
    ))!;
    addTearDown(() => tester.runAsync(() async => dependencies.dispose()));
    final surfaces = BulletinSurfaces();
    final host = rig.rights = ChatCapabilitiesBinding(
      chatId: _chat,
      strings: () => ChatDenialStrings.of(TestL10n.ru),
      initial: rights,
      bulletins: surfaces,
      now: () => rig.now,
    );
    addTearDown(host.dispose);
    await tester.pumpWidget(const SizedBox());
    final input = rig.input = await InputRig.pump(
      tester,
      dependencies: TestComposer.of(dependencies),
      messages: rig.source,
      capabilities: host.capabilities,
      chat: Builder(
        builder: (context) {
          rig.home = context;
          return const SizedBox.expand();
        },
      ),
    );
    surfaces.register(input.bulletins);
    final outbox = rig.outbox = dependencies.account.outbox.chat(_chat);
    final binding = outbox.bind(rig.source);
    addTearDown(binding.followCapabilities(host.capabilities));
    await tester.runAsync(binding.restore);
    rig.attach = ChatAttach(
      dependencies: dependencies.chat.attach,
      drops: () => null,
      composer: input.set.composer,
      bulletins: surfaces,
      capabilities: host.attach,
      encoder: _DiskEncoder(),
      chatKey: () => 'chat.1',
      picker: stubsPicker
          ? (_) {
              final pick = Completer<AttachOutcome>();
              rig.picks.add(pick);
              return pick.future;
            }
          : null,
      actions: _OutboxActions(outbox),
      l10n: () => TestL10n.ru,
      surfaces: AttachSurfaces$Screen(dependencies.editor),
    );
    addTearDown(rig.attach.dispose);
    final tracked = ChatSaveWiring.withLocal(
      rig.tracked,
      sources: [if (holdsFiles) dependencies.account.outbox.media],
    );
    rig.media = ChatMediaEdit(
      input: input.set,
      attach: rig.attach,
      rights: host,
      policy: policy,
      outbox: outbox,
      factsOf: (message, item) => MessageEditability.factsOf(
        message,
        isOwn: true,
        item: item,
        describe: dependencies.panel.describe,
      ),
      transfers: tracked,
      l10n: () => TestL10n.ru,
      bulletins: surfaces,
      now: () => rig.now,
    )..bindMessages(rig.source);
    _rigs.add(rig);
    return rig;
  }

  String path(String name) => '${root.path}/$name.png';

  /// Where the newest item sent is read from.
  File get newest => File(
    (dependencies.account.outbox.media.sources.last as OutgoingSource$File)
        .path,
  );

  AttachItem photo(String name) => AttachItem(
    id: AttachItemId(name),
    kind: AttachKind.photo,
    source: AttachSource.file(path(name)),
    facts: AttachFacts(
      name: '$name.png',
      dimensions: const AttachDimensions(80, 60),
    ),
  );

  AttachItem file(String name) => AttachItem(
    id: AttachItemId(name),
    kind: AttachKind.file,
    source: AttachSource.file(path(name)),
    facts: AttachFacts(name: '$name.pdf', byteSize: 10),
  );

  ChatMessage$User row([int id = _history]) =>
      source.getMessage(id)! as ChatMessage$User;

  /// The names of the files the server's message holds, in order.
  List<String?> names([int id = _history]) => [
    for (final item in row(id).media) item.descriptor.fileName,
  ];

  Future<void> pumpQueue() async {
    await tester.runAsync(pumpEventQueue);
    await tester.pump();
  }

  Future<void> publishAll() async {
    for (final job in transfers.jobs) {
      if (job.state is PublishJobState$Completed) continue;
      transfers.setState(job.id, const PublishJobState.publishing());
    }
    await pumpQueue();
    await tester.pump(const Duration(seconds: 1));
    await pumpQueue();
  }

  /// A message of [items] with [body], delivered.
  Future<void> sent(
    List<AttachItem> items, {
    String body = 'caption',
    SendForm form = SendForm.media,
  }) async {
    if (items.isEmpty) {
      outbox.sendText(body);
    } else {
      outbox.sendPlanned(
        [
          if (items case [final only])
            PlannedSend.single(only, form: form)
          else
            PlannedSend.group(items, form: form),
        ],
        bodies: [body],
        sources: {
          for (final item in items)
            item.id: PublishSource.prepare(
              PreparationInput((item.source as AttachSource$File).path),
              const PreparationIntent.file(),
            ),
        },
      );
    }
    await publishAll();
    expect(outbox.binding.isSendingAt(_history), isFalse);
  }

  void begin({int item = 0}) => input.set.beginEdit(
    _history,
    row().content,
    caption: row().media.isNotEmpty,
    item: row().media.elementAtOrNull(item)?.id,
  );

  AttachOutcome outcome(AttachItem item, String caption) => AttachOutcome.send(
    SendRequest(
      items: [item],
      caption: content.RichText.plain(caption),
      options: const SendOptions(),
    ),
  );

  int get edits => transfers.jobs
      .where((job) => job.publisher == ChatEdits.publisherId)
      .length;

  bool get isEditing => input.set.editing.value != null;

  Future<void> until(bool Function() condition) async {
    for (var i = 0; !condition(); i++) {
      if (i > 500) fail('It never came.');
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 2)),
      );
      await tester.pump(const Duration(milliseconds: 16));
    }
  }

  Future<void> rest([int turns = 40]) async {
    var left = turns;
    await until(() => left-- <= 0);
  }

  EditSurfaceController get surface =>
      tester.widget<EditSurface>(find.byType(EditSurface)).controller;

  Future<void> editorOpen() async {
    await until(() => find.byType(EditSurface).evaluate().isNotEmpty);
    await until(() => surface.session.value is EditSessionState$Editing);
    await rest(20);
  }

  Future<void> draw() async {
    surface.enter(EditTool.brush);
    await rest();
    surface.session.paint
      ..addShape(PaintShapeKind.ellipse)
      ..releaseShape();
    surface.accept();
    await rest();
  }

  /// Puts an emoji of the chat that moves over the picture.
  Future<void> addMoving() async {
    surface.enter(EditTool.brush);
    await rest();
    surface.session.entities.add(
      EntityPick.host(
        content: HostContentKey(
          AnimatedEmojiPack.descriptors.first.key.encoded,
        ),
        size: SourceSize(1, 1),
        hint: HostContentHint.emoji,
        animated: true,
      ),
    );
    await rest();
    surface.accept();
    await rest();
  }

  /// Finishes the edit as the platform saves it: with Done, and on a desktop
  /// with Save in the box Done goes on to.
  Future<void> save() async {
    surface.done();
    if (defaultTargetPlatform == TargetPlatform.macOS) {
      await until(() => find.byType(ConfirmBoxView).evaluate().isNotEmpty);
      await rest();
      expect(edits, 0, reason: 'the box saves, not Done');
      await tester.tap(find.byKey(const ValueKey('attach-send')));
    }
    await until(() => !media.isBusy);
    // The box prepares what it shows, and a test has no native side for it.
    expect(
      '${tester.takeException() ?? 'no native side'}',
      contains('no native side'),
    );
  }

  Finder get newButton => find.bySemanticsLabel(_strings.sendAsNew);
}

ChatCapabilities _noAnimations(ChatCapabilities chat) => chat.copyWith(
  sending: chat.sending.copyWith(
    media: SendableMedia(
      allowed: MediaKindSet.of([
        for (final kind in MediaKind.values)
          if (kind != MediaKind.animation) kind,
      ]),
      denials: const {MediaKind.animation: DenialReason.everyone()},
    ),
  ),
);

final _rigs = <_Rig>[];

// A rig of an edit under way counts down to the end of its window: it goes
// before the test's own look for timers.
void _test(
  String name,
  Future<void> Function(WidgetTester tester) body, {
  TestVariant<Object?> variant = const DefaultTestVariant(),
}) => testWidgets(name, (tester) async {
  _rigs.clear();
  await body(tester);
  for (final rig in _rigs) {
    rig.media.dispose();
  }
  await tester.pump(const Duration(seconds: 1));
}, variant: variant);

// The editor's row and its window.
const _forms = TargetPlatformVariant({
  TargetPlatform.android,
  TargetPlatform.macOS,
});

void main() {
  group('what the bar offers', () {
    // (replaces, edits) per platform, in the order of [_policies].
    const both = (true, true);
    const replaces = (true, false);
    final table =
        <String, (List<AttachItem> Function(_Rig), List<(bool, bool)>)>{
          'a text': ((_) => [], [replaces, replaces, replaces, replaces]),
          'a photo': ((rig) => [rig.photo('a')], [both, both, both, both]),
          'an album of photos': (
            (rig) => [rig.photo('a'), rig.photo('b')],
            [both, both, both, both],
          ),
          'a file': (
            (rig) => [rig.file('a')],
            [replaces, replaces, replaces, replaces],
          ),
        };
    for (final MapEntry(key: name, value: (itemsOf, expected))
        in table.entries) {
      _test(name, (tester) async {
        for (final (index, policy) in _policies.values.indexed) {
          final rig = await _Rig.create(tester, policy: policy);
          final items = itemsOf(rig);
          await rig.sent(
            items,
            form: items.firstOrNull?.kind == AttachKind.file
                ? SendForm.file
                : SendForm.media,
          );
          expect(rig.media.offer.value, isNull, reason: 'nothing is edited');
          rig.begin();
          final offer = rig.media.offer.value!;
          expect(
            (offer.replaces, offer.edits),
            expected[index],
            reason: _policies.keys.elementAt(index),
          );
          rig.input.set.cancelEdit();
          expect(rig.media.offer.value, isNull);
        }
      });
    }

    _test('nothing in a chat that lets no media be edited, and nothing '
        'once the window has passed', (tester) async {
      final rig = await _Rig.create(tester);
      await rig.sent([rig.photo('a')]);
      rig.begin();
      expect(rig.media.offer.value!.replaces, isTrue);

      rig.rights.update(
        (chat) => chat.copyWith(
          editing: chat.editing.copyWith(
            media: const Capability.denied(DenialReason.everyone()),
          ),
        ),
      );
      expect(rig.media.offer.value!.replaces, isFalse);
      expect(rig.media.offer.value!.edits, isFalse);

      rig.rights.update(
        (chat) => chat.copyWith(
          editing: chat.editing.copyWith(media: const Capability.allowed()),
        ),
      );
      expect(rig.media.offer.value!.edits, isTrue);
      rig.now = rig.now.add(const Duration(hours: 49));
      await rig.tester.pump(const Duration(hours: 49));
      expect(rig.media.offer.value!.edits, isFalse);
    });

    _test('the time left is shown from five minutes, and counts', (
      tester,
    ) async {
      for (final (name, policy) in [
        for (final MapEntry(:key, :value) in _policies.entries) (key, value),
      ]) {
        final rig = await _Rig.create(tester, policy: policy);
        await rig.sent([rig.photo('a')]);
        rig.now = rig
            .row()
            .createdAt
            .add(const Duration(hours: 48))
            .add(policy.saveGrace ?? Duration.zero)
            .subtract(const Duration(minutes: 5, seconds: 2));
        rig.begin();
        expect(rig.media.offer.value!.timeLeft, isNull, reason: name);
        rig.now = rig.now.add(const Duration(seconds: 2));
        await tester.pump(const Duration(seconds: 2, milliseconds: 10));
        expect(
          rig.media.offer.value!.timeLeft,
          policy.countdownFrom == null ? null : const Duration(minutes: 5),
          reason: name,
        );
        if (policy.countdownFrom != null) {
          rig.now = rig.now.add(const Duration(seconds: 1));
          await tester.pump(const Duration(seconds: 1, milliseconds: 10));
          expect(
            rig.media.offer.value!.timeLeft,
            const Duration(minutes: 4, seconds: 59),
          );
        }
      }
    });
  });

  group('a file picked', () {
    for (final MapEntry(key: name, value: policy) in _policies.entries) {
      _test('takes the place of one item of an album, with the caption '
          'as one edit, and the draft comes back ($name)', (tester) async {
        final rig = await _Rig.create(tester, policy: policy);
        await rig.sent([rig.photo('a'), rig.photo('b'), rig.photo('c')]);
        rig.input.set.composer.text.text = 'a new message';
        final before = rig.row();
        rig.begin(item: 1);
        rig.media.replace(rig.home).ignore();
        await rig.pumpQueue();
        rig.picks.single.complete(rig.outcome(rig.photo('x'), 'new caption'));
        await rig.rest();

        expect(rig.row().content, 'new caption');
        expect(rig.names(), ['a.png', 'x.png', 'c.png']);
        expect(
          rig.row().media.map((item) => item.id),
          before.media.map((item) => item.id),
        );
        expect(rig.edits, 1);
        expect(rig.outbox.binding.isEditPendingAt(_history), isTrue);
        expect(rig.isEditing, isFalse);
        expect(rig.input.set.composer.text.text, 'a new message');

        await rig.publishAll();
        expect(rig.outbox.binding.isEditPendingAt(_history), isFalse);
        expect(rig.names(), ['a.png', 'x.png', 'c.png']);
        expect(rig.source.newestKnownId, _history, reason: 'nothing was sent');
      });
    }

    _test('joins a text', (tester) async {
      final rig = await _Rig.create(tester);
      await rig.sent([], body: 'words');
      rig.begin();
      rig.media.replace(rig.home).ignore();
      await rig.pumpQueue();
      rig.picks.single.complete(rig.outcome(rig.photo('x'), 'words'));
      await rig.rest();
      expect(rig.names(), ['x.png']);
      expect(rig.row().content, 'words');
    });

    _test('a cancel leaves the message, and the caption goes back to '
        'the field while it is still edited', (tester) async {
      final rig = await _Rig.create(tester);
      await rig.sent([rig.photo('a')]);
      rig.begin();
      rig.media.replace(rig.home).ignore();
      await rig.pumpQueue();
      rig.picks.single.complete(
        const AttachOutcome.cancelled(content.RichText.plain('typed')),
      );
      await rig.rest();
      expect(rig.edits, 0);
      expect(rig.isEditing, isTrue);
      expect(rig.input.set.composer.text.text, 'typed');
    });

    _test('the attach draft of a send is neither read nor touched', (
      tester,
    ) async {
      final rig = await _Rig.create(tester);
      await rig.sent([rig.photo('a')]);
      final drafts = rig.dependencies.editor.edits.drafts;
      final session = (await tester.runAsync(
        () => rig.dependencies.editor.edits.openDraft('chat.1'),
      ))!;
      final selection = AttachSelection(
        policy: rig.attach.attachPolicy,
        limits: const AttachLimits(),
      )..toggle(rig.photo('b'));
      session.follow(selection);
      selection.caption = const content.RichText.plain('to send');
      await rig.rest(80);
      final kept = await tester.runAsync(() => drafts.read('chat.1'));
      expect(kept, isNotNull);

      rig.begin();
      rig.media.replace(rig.home).ignore();
      await rig.pumpQueue();
      rig.picks.single.complete(rig.outcome(rig.photo('x'), 'new'));
      await rig.rest();
      expect(rig.names(), ['x.png']);
      final after = await tester.runAsync(() => drafts.read('chat.1'));
      expect(after!.caption, kept!.caption);
      expect(after.items.map((item) => item.id), [const AttachItemId('b')]);
    });

    _test('a burst on every entry opens one picker', (tester) async {
      final rig = await _Rig.create(tester);
      await rig.sent([rig.photo('a')]);
      rig.begin();
      for (var i = 0; i < 4; i++) {
        rig.media.replace(rig.home).ignore();
        rig.media.edit(rig.home).ignore();
        await tester.pump(const Duration(milliseconds: 20));
      }
      await rig.rest();
      expect(rig.picks, hasLength(1));
      expect(find.byType(EditSurface), findsNothing);
    });
  });

  group('at Done', () {
    Future<_Rig> picking(
      WidgetTester tester, {
      MessageEditPolicy policy = MessageEditPolicy.android,
      List<String> album = const ['a'],
    }) async {
      final rig = await _Rig.create(tester, policy: policy);
      await rig.sent([for (final name in album) rig.photo(name)]);
      rig.begin();
      rig.media.replace(rig.home).ignore();
      await rig.pumpQueue();
      return rig;
    }

    _test('a message deleted meanwhile is told, and nothing is made', (
      tester,
    ) async {
      final rig = await picking(tester);
      rig.outbox.binding.deleteMessages([_history]);
      await rig.pumpQueue();
      expect(rig.isEditing, isFalse);
      rig.picks.single.complete(rig.outcome(rig.photo('x'), 'new'));
      await rig.rest();
      expect(find.text(_strings.messageGone), findsOneWidget);
      expect(rig.edits, 0);
    });

    _test('the window has five minutes of grace on Android; elsewhere '
        'the server decides', (tester) async {
      for (final MapEntry(key: name, value: policy) in _policies.entries) {
        for (final (late, isMade) in [
          (const Duration(hours: 48, minutes: 4), true),
          (const Duration(hours: 48, minutes: 6), policy.saveGrace == null),
        ]) {
          final rig = await picking(tester, policy: policy);
          rig
            ..now = rig.row().createdAt.add(late)
            ..picks.single.complete(rig.outcome(rig.photo('x'), 'new'));
          await rig.rest();
          expect(rig.edits, isMade ? 1 : 0, reason: '$name after $late');
          expect(rig.isEditing, !isMade, reason: name);
          if (!isMade) {
            expect(
              find.text(
                rig.rights.denialText(
                  CapabilityAction.editMedia,
                  const DenialReason.notEditable(EditObstacle.windowPassed),
                ),
              ),
              findsOneWidget,
            );
            expect(rig.input.set.composer.text.text, 'new');
          }
        }
      }
    });

    _test('a kind the chat has denied since is refused with its reason', (
      tester,
    ) async {
      final rig = await picking(tester);
      rig.rights.update(
        (chat) => chat.copyWith(
          sending: chat.sending.copyWith(
            media: SendableMedia(
              allowed: MediaKindSet.of([MediaKind.file]),
              denials: const {MediaKind.photo: DenialReason.everyone()},
            ),
          ),
        ),
      );
      rig.picks.single.complete(rig.outcome(rig.photo('x'), 'new'));
      await rig.rest();
      expect(rig.edits, 0);
      expect(
        find.text(
          rig.rights.denialText(
            CapabilityAction.sendPhoto,
            const DenialReason.everyone(),
          ),
        ),
        findsOneWidget,
      );
    });

    _test('a text is not saved without the right, or after the grace', (
      tester,
    ) async {
      final rig = await _Rig.create(tester);
      await rig.sent([rig.photo('a')]);
      expect(rig.media.maySaveText(_history), isTrue);
      rig.now = rig.row().createdAt.add(const Duration(hours: 48, minutes: 6));
      expect(rig.media.maySaveText(_history), isFalse);
      await tester.pump(const Duration(milliseconds: 300));
      expect(
        find.text(
          rig.rights.denialText(
            CapabilityAction.editText,
            const DenialReason.notEditable(EditObstacle.windowPassed),
          ),
        ),
        findsOneWidget,
      );
    });
  });

  group('the editor', () {
    _test('Done puts the edited picture in its place in the album with '
        "the field's text; the original stays while it is read", (
      tester,
    ) async {
      final rig = await _Rig.create(tester);
      await rig.sent([rig.photo('a'), rig.photo('b'), rig.photo('c')]);
      final before = rig.row();
      final original = File(rig.path('b')).readAsBytesSync();
      rig.begin(item: 1);
      rig.input.set.composer.text.text = 'edited caption';
      await rig.rest(20);
      rig.media.edit(rig.home).ignore();
      await rig.editorOpen();
      expect(rig.input.set.composer.hasFocus, isFalse);
      await rig.draw();
      await rig.save();

      expect(rig.edits, 1);
      expect(rig.row().content, 'edited caption');
      expect(rig.row().media[1], isNot(before.media[1]));
      expect(rig.row().media[0], before.media[0]);
      expect(rig.row().media[2], before.media[2]);
      expect(rig.isEditing, isFalse);
      expect(rig.input.set.composer.hasFocus, isFalse);
      expect(File(rig.path('b')).readAsBytesSync(), original);
      await rig.publishAll();
      expect(rig.outbox.binding.isEditPendingAt(_history), isFalse);
      expect(rig.source.newestKnownId, _history);
    }, variant: _forms);

    final moving =
        <
          ({
            String name,
            int photos,
            ChatCapabilities rights,
            content.MediaItemKind becomes,
          })
        >[
          (
            name: 'alone: an animation takes its place',
            photos: 1,
            rights: const ChatCapabilities(),
            becomes: content.MediaItemKind.animation,
          ),
          (
            name: 'in an album, which holds none: a photo, and it is told',
            photos: 2,
            rights: const ChatCapabilities(),
            becomes: content.MediaItemKind.photo,
          ),
          (
            name: 'where the chat takes none: a photo, and it is told',
            photos: 1,
            rights: _noAnimations(const ChatCapabilities()),
            becomes: content.MediaItemKind.photo,
          ),
        ];
    for (final row in moving) {
      _test('something moving over a photo ${row.name}', (tester) async {
        final rig = await _Rig.create(tester, rights: row.rights);
        await rig.sent([
          for (final name in ['a', 'b'].take(row.photos)) rig.photo(name),
        ]);
        rig.begin();
        await rig.rest(20);
        rig.media.edit(rig.home).ignore();
        await rig.editorOpen();
        await rig.addMoving();
        rig.surface.done();
        await rig.until(() => !rig.media.isBusy);

        expect(rig.edits, 1);
        expect(rig.row().media.first.kind, row.becomes);
        expect(rig.row().media, hasLength(row.photos));
        expect(
          find.text('Анимация здесь не проигрывается'),
          row.becomes == content.MediaItemKind.photo
              ? findsOneWidget
              : findsNothing,
        );
        await rig.publishAll();
      });
    }

    _test('something moving, and the chat has taken no animations since: '
        'refused with its reason', (tester) async {
      final rig = await _Rig.create(tester);
      await rig.sent([rig.photo('a')]);
      final before = rig.row();
      rig.begin();
      await rig.rest(20);
      rig.media.edit(rig.home).ignore();
      await rig.editorOpen();
      await rig.addMoving();
      rig.rights.update(_noAnimations);
      rig.surface.done();
      await rig.until(() => !rig.media.isBusy);
      expect(rig.edits, 0);
      expect(rig.row(), before);
    });

    _test('Done with nothing changed makes no edit and leaves the bar', (
      tester,
    ) async {
      final rig = await _Rig.create(tester);
      await rig.sent([rig.photo('a')]);
      rig.begin();
      rig.media.edit(rig.home).ignore();
      await rig.editorOpen();
      rig.surface.done();
      await rig.until(() => !rig.media.isBusy);
      expect(rig.edits, 0);
      expect(rig.isEditing, isTrue);
      expect(rig.source.newestKnownId, _history);
    });

    _test('Send as new sends the result as a message of its own; the '
        'edited one stays, and a burst sends once', (tester) async {
      final handle = tester.ensureSemantics();
      final rig = await _Rig.create(tester);
      await rig.sent([rig.photo('a')]);
      final before = rig.row();
      rig.begin();
      rig.media.edit(rig.home).ignore();
      await rig.editorOpen();
      await rig.draw();
      expect(
        find.ancestor(of: rig.newButton, matching: find.byType(EditSurface)),
        findsOneWidget,
      );
      for (var i = 0; i < 4; i++) {
        await tester.tap(rig.newButton, warnIfMissed: false);
        await tester.pump(const Duration(milliseconds: 20));
      }
      await rig.until(() => !rig.media.isBusy);
      await rig.pumpQueue();

      expect(rig.edits, 0);
      expect(rig.row(), before);
      expect(rig.source.newestKnownId, _history + 1);
      expect(rig.row(_history + 1).content, 'caption');
      expect(rig.row(_history + 1).media, hasLength(1));
      expect(rig.isEditing, isFalse);
      handle.dispose();
    }, variant: _forms);

    _test('Send as new with nothing changed sends the picture as it is', (
      tester,
    ) async {
      final handle = tester.ensureSemantics();
      final rig = await _Rig.create(tester);
      await rig.sent([rig.photo('a')]);
      rig.begin();
      rig.media.edit(rig.home).ignore();
      await rig.editorOpen();
      await tester.tap(rig.newButton);
      await rig.until(() => !rig.media.isBusy);
      await rig.pumpQueue();
      expect(rig.edits, 0);
      expect(rig.names(_history + 1), ['a.png']);
      handle.dispose();
    });

    for (final (name, holdsFiles) in [
      ("another message's file", true),
      ('bytes alone', false),
    ]) {
      _test('Send as new of $name gives the message a file of its own, which '
          'outlives the send and a failed one', (tester) async {
        final handle = tester.ensureSemantics();
        final rig = await _Rig.create(tester, holdsFiles: holdsFiles);
        await rig.sent([rig.photo('a')]);
        final first = File(rig.path('a'));
        final picture = first.readAsBytesSync();
        rig.tracked.setBytes(
          rig.row().media.single.descriptor.key.mediaKey,
          picture,
        );
        rig.begin();
        rig.media.edit(rig.home).ignore();
        await rig.editorOpen();
        await tester.tap(rig.newButton);
        await rig.until(() => !rig.media.isBusy);
        await rig.pumpQueue();
        final job = rig.transfers.jobs.last;
        // The first message is replaced: its file goes.
        first.deleteSync();

        expect(rig.newest.readAsBytesSync(), picture);
        rig.transfers.setState(
          job.id,
          const PublishJobState.failed(
            stage: PublishStage.upload,
            reason: PublishFailureReason('network'),
            retryable: true,
          ),
        );
        await rig.pumpQueue();
        await rig.rest();
        expect(rig.outbox.binding.isFailedAt(_history + 1), isTrue);
        expect(rig.newest.readAsBytesSync(), picture, reason: 'for a retry');
        expect(
          await rig.outbox.retryAt(_history + 1),
          OutgoingRetryOutcome.retried,
        );
        await rig.publishAll();
        await rig.rest();
        expect(rig.newest.readAsBytesSync(), picture, reason: 'the row shows');
        handle.dispose();
      });
    }

    _test('slow mode holds a new message, told in the editor, and not '
        'the edit', (tester) async {
      final handle = tester.ensureSemantics();
      final rig = await _Rig.create(tester);
      await rig.sent([rig.photo('a')]);
      rig.rights.update(
        (chat) => chat.copyWith(
          slowMode: SlowMode.active(
            interval: const Duration(minutes: 1),
            nextSendAt: rig.now.add(const Duration(seconds: 30)),
          ),
        ),
      );
      rig.begin();
      rig.media.edit(rig.home).ignore();
      await rig.editorOpen();
      await rig.draw();
      await tester.tap(rig.newButton);
      await rig.rest();
      expect(find.byType(EditSurface), findsOneWidget);
      expect(
        find.descendant(
          of: find.byType(EditSurface),
          matching: find.text(
            rig.rights.denialText(
              CapabilityAction.sendNow,
              DenialReason.restricted(
                until: rig.now.add(const Duration(seconds: 30)),
              ),
            ),
          ),
        ),
        findsOneWidget,
      );
      expect(rig.source.newestKnownId, _history);

      await rig.save();
      expect(rig.edits, 1);
      expect(rig.source.newestKnownId, _history);
      handle.dispose();
    }, variant: _forms);

    _test('Send as new is not there where the kind may not be sent', (
      tester,
    ) async {
      final handle = tester.ensureSemantics();
      final rig = await _Rig.create(
        tester,
        rights: const ChatCapabilities(
          writeAccess: WriteAccess.readOnly(),
          editing: EditingCapabilities.unrestricted,
        ),
      );
      rig.rights.set(
        const ChatCapabilities(editing: EditingCapabilities.unrestricted),
      );
      await rig.sent([rig.photo('a')]);
      rig.rights.update(
        (chat) => chat.copyWith(writeAccess: const WriteAccess.readOnly()),
      );
      rig.begin();
      rig.media.edit(rig.home).ignore();
      await rig.editorOpen();
      expect(rig.newButton, findsNothing);
      rig.surface.close();
      await rig.until(() => !rig.media.isBusy);
      handle.dispose();
    });

    for (final (from, open) in <(String, Future<void> Function(_Rig rig))>[
      (
        'the bar',
        (rig) async {
          rig.begin();
          await rig.rest(20);
          rig.media.edit(rig.home).ignore();
        },
      ),
      (
        'the viewer',
        (rig) async => rig.media
            .editFromViewer(
              rig.home,
              _history,
              rig.row().media.single,
              close: () async {},
            )
            .ignore(),
      ),
    ]) {
      _test('from $from it has the form of the platform, with both ways out in '
          'reach', (tester) async {
        final handle = tester.ensureSemantics();
        final rig = await _Rig.create(tester);
        await rig.sent([rig.photo('a')]);
        await open(rig);
        await rig.editorOpen();
        await EditorForms.check(
          tester,
          rest: () async {
            await rig.rest();
            expect(rig.newButton.hitTestable(), findsOneWidget);
            expect(
              find.bySemanticsLabel('Готово').hitTestable(),
              findsOneWidget,
            );
          },
        );
        rig.surface.close();
        await rig.until(() => !rig.media.isBusy);
        expect(rig.input.set.composer.hasFocus, isFalse);
        handle.dispose();
      }, variant: EditorForms.variant);
    }

    _test("in the editor's window Send as new is on the bar, before the word "
        'that finishes', (tester) async {
      final handle = tester.ensureSemantics();
      final rig = await _Rig.create(tester, policy: MessageEditPolicy.desktop);
      await rig.sent([rig.photo('a')]);
      rig.begin();
      rig.media.edit(rig.home).ignore();
      await rig.editorOpen();
      for (final width in [420.0, 1200.0]) {
        tester.view
          ..devicePixelRatio = 1
          ..physicalSize = Size(width, 800);
        await rig.rest();
        final bar = tester.getRect(find.byType(EditorWindowPlate));
        final done = tester.getRect(find.bySemanticsLabel('Готово'));
        final asNew = tester.getRect(rig.newButton);
        expect(bar.width, width == 420 ? 416 : 418);
        expect(asNew.left, greaterThan(bar.center.dx));
        expect(asNew.right, lessThanOrEqualTo(done.left));
        expect(asNew.center.dy, moreOrLessEquals(done.center.dy, epsilon: 1));
        expect(
          find.descendant(
            of: find.byType(EditorWindowPlate),
            matching: find.byType(EditorPill),
          ),
          findsNothing,
        );
      }
      rig.surface.close();
      await rig.until(() => !rig.media.isBusy);
      handle.dispose();
    }, variant: TargetPlatformVariant.only(TargetPlatform.macOS));

    _test('in a wide window the way out stands beside Done too', (
      tester,
    ) async {
      final handle = tester.ensureSemantics();
      final rig = await _Rig.create(tester, policy: MessageEditPolicy.desktop);
      tester.view.physicalSize = const Size(1200, 800);
      await tester.pump();
      await rig.sent([rig.photo('a')]);
      rig.begin();
      rig.media.edit(rig.home).ignore();
      await rig.editorOpen();
      expect(rig.newButton, findsOneWidget);
      final done = tester.getRect(find.bySemanticsLabel('Готово'));
      final asNew = tester.getRect(rig.newButton);
      expect(asNew.center.dy, moreOrLessEquals(done.center.dy, epsilon: 1));
      expect(asNew.left - done.right, inInclusiveRange(0, 16));
      expect(tester.takeException(), isNull);
      rig.surface.close();
      await rig.until(() => !rig.media.isBusy);
      handle.dispose();
    });

    _test('a picture that is not on the device is told', (tester) async {
      for (final policy in _policies.values) {
        final rig = await _Rig.create(tester, policy: policy);
        await rig.sent([rig.photo('a')]);
        File(rig.path('a')).deleteSync();
        rig.begin();
        expect(rig.media.offer.value!.edits, isTrue);
        rig.media.edit(rig.home).ignore();
        await rig.rest();
        expect(find.byType(EditSurface), findsNothing);
        expect(
          find.text(
            rig.rights.denialText(
              CapabilityAction.editMedia,
              const DenialReason.notEditable(EditObstacle.notDownloaded),
            ),
          ),
          findsOneWidget,
        );
        expect(rig.media.isBusy, isFalse);
      }
    });

    _test('a text longer than a caption is told before the editor', (
      tester,
    ) async {
      final rig = await _Rig.create(tester);
      await rig.sent([rig.photo('a')]);
      rig.begin();
      final limit = rig.rights.value.limits.captionLength;
      rig.input.set.composer.text.text = 'x' * (limit + 3);
      rig.media.edit(rig.home).ignore();
      await rig.rest();
      expect(find.text(_strings.captionTooLong(3)), findsOneWidget);
      expect(find.byType(EditSurface), findsNothing);
    });
  });

  group('from the viewer', () {
    _test('the entry stands where the platform has it', (tester) async {
      const expected = {
        'android': true,
        'ios': true,
        'desktop': false,
        'web': true,
      };
      for (final MapEntry(key: name, value: policy) in _policies.entries) {
        final rig = await _Rig.create(tester, policy: policy);
        await rig.sent([rig.photo('a')]);
        expect(
          rig.media.offersViewerEdit(_history, rig.row().media.single),
          expected[name],
          reason: name,
        );
        rig.rights.update(
          (chat) =>
              chat.copyWith(protection: const ChatProtection(save: false)),
        );
        expect(
          rig.media.offersViewerEdit(_history, rig.row().media.single),
          name == 'web',
          reason: '$name, protected',
        );
      }
    });

    _test("keeps the message's text, and closes the viewer only once "
        'the picture is another one', (tester) async {
      final rig = await _Rig.create(tester);
      await rig.sent([rig.photo('a')]);
      rig.input.set.composer.text.text = 'a new message';
      var closed = 0;
      Future<void> open() async {
        await rig.until(() => find.byType(EditSurface).evaluate().isEmpty);
        rig.media
            .editFromViewer(
              rig.home,
              _history,
              rig.row().media.single,
              close: () async => closed++,
            )
            .ignore();
        await rig.editorOpen();
      }

      await open();
      rig.surface.done();
      await rig.until(() => !rig.media.isBusy);
      expect((closed, rig.edits), (0, 0));

      await open();
      await rig.draw();
      rig.surface.done();
      await rig.until(() => !rig.media.isBusy);
      expect((closed, rig.edits), (1, 1));
      expect(rig.row().content, 'caption');
      expect(rig.input.set.composer.text.text, 'a new message');
    });
  });

  group('on a desktop', () {
    final desktop = TargetPlatformVariant.only(TargetPlatform.macOS);

    ConfirmBoxController boxOf(WidgetTester tester) =>
        tester.widget<ConfirmBoxView>(find.byType(ConfirmBoxView)).controller;

    // The bar's edit of a photo, drawn on and done: the box is up.
    Future<_Rig> edited(WidgetTester tester) async {
      final rig = await _Rig.create(tester, policy: MessageEditPolicy.desktop);
      await rig.sent([rig.photo('a'), rig.photo('b')]);
      rig.begin(item: 1);
      rig.input.set.composer.text.text = 'typed';
      rig.media.toggleSpoiler();
      await rig.rest(20);
      rig.media.edit(rig.home).ignore();
      await rig.editorOpen();
      await rig.draw();
      rig.surface.done();
      await rig.until(() => find.byType(ConfirmBoxView).evaluate().isNotEmpty);
      await rig.rest(40);
      return rig;
    }

    _test(
      'Done opens the box with the result, whose Save makes the edit',
      (tester) async {
        final rig = await edited(tester);
        expect(rig.edits, 0, reason: 'nothing is saved yet');
        final box = boxOf(tester);
        expect(box.selection.items.single.edits, isNotNull);
        expect(box.selection.items.single.spoiler, isTrue);
        expect(box.panel.caption.richText.plain, 'typed');
        expect(
          find.byKey(const ValueKey('confirm-box-as-documents')),
          findsNothing,
          reason: 'an album of photos takes no file',
        );

        for (var i = 0; i < 4; i++) {
          await tester.tap(
            find.byKey(const ValueKey('attach-send')),
            warnIfMissed: false,
          );
        }
        await rig.until(() => !rig.media.isBusy);
        tester.takeException();
        expect(rig.edits, 1);
        expect(rig.row().content, 'typed');
        expect(rig.row().media.map((item) => item.spoiler), [false, true]);
        expect(rig.isEditing, isFalse);
        await rig.publishAll();
        expect(rig.outbox.binding.isEditPendingAt(_history), isFalse);
        expect(rig.row().media.map((item) => item.spoiler), [false, true]);
      },
      variant: desktop,
    );

    _test(
      'Cancel in the box leaves the message and gives the text back',
      (tester) async {
        final rig = await edited(tester);
        final before = rig.row();
        boxOf(tester).panel.caption.text.text = 'typed in the box';
        await tester.tap(find.byKey(const ValueKey('confirm-box-cancel')));
        await rig.until(() => !rig.media.isBusy);
        expect(rig.edits, 0);
        expect(rig.row(), before);
        expect(rig.isEditing, isTrue);
        expect(rig.input.set.composer.text.text, 'typed in the box');
      },
      variant: desktop,
    );

    _test(
      'a message deleted meanwhile is told in the box, which stays',
      (tester) async {
        final rig = await edited(tester);
        rig.source.removeMessages([_history], reason: 'test');
        await tester.tap(find.byKey(const ValueKey('attach-send')));
        await rig.rest(20);
        expect(find.byType(ConfirmBoxView), findsOneWidget);
        expect(find.text(_strings.messageGone), findsOneWidget);
        expect(rig.edits, 0);
        await tester.tap(find.byKey(const ValueKey('confirm-box-cancel')));
        await rig.until(() => !rig.media.isBusy);
      },
      variant: desktop,
    );

    _test('a right lost while the box was up is told in it', (tester) async {
      final rig = await edited(tester);
      rig.rights.update(
        (chat) => chat.copyWith(writeAccess: const WriteAccess.readOnly()),
      );
      await tester.tap(find.byKey(const ValueKey('attach-send')));
      await rig.rest(20);
      expect(find.byType(ConfirmBoxView), findsOneWidget);
      expect(
        tester
            .widget<Text>(find.byKey(const ValueKey('confirm-box-error')))
            .data,
        isNotEmpty,
      );
      expect(rig.edits, 0);
      await tester.tap(find.byKey(const ValueKey('confirm-box-cancel')));
      await rig.until(() => !rig.media.isBusy);
    }, variant: desktop);

    _test('a file dropped keeps the spoiler of what it replaces', (
      tester,
    ) async {
      final rig = await _Rig.create(tester, policy: MessageEditPolicy.desktop);
      await rig.sent([rig.photo('a')]);
      rig.begin();
      rig.media.toggleSpoiler();
      rig.media.take(rig.home, [
        IntakeFile(
          source: IntakeSource.path(rig.path('x')),
          name: 'x.png',
          size: 10,
          mimeType: 'image/png',
        ),
      ]).ignore();
      await rig.until(() => find.byType(ConfirmBoxView).evaluate().isNotEmpty);
      await rig.rest(20);
      expect(boxOf(tester).selection.items.single.spoiler, isTrue);
      await tester.tap(find.byKey(const ValueKey('confirm-box-cancel')));
      await rig.until(() => !rig.media.isBusy);
    }, variant: desktop);
  });

  group('the spoiler of the media under the edit', () {
    _test('is offered for a picture, not for a text, a file, or without the '
        'right; it ends with the edit', (tester) async {
      final rig = await _Rig.create(tester, policy: MessageEditPolicy.desktop);
      await rig.sent([rig.photo('a')]);
      rig.begin();
      expect(rig.media.offer.value!.hides, isTrue);
      expect(rig.media.offer.value!.item!.spoiler, isFalse);
      expect(rig.media.spoilersOf(_history), isEmpty);

      rig.media.toggleSpoiler();
      final id = rig.row().media.single.id;
      expect(rig.media.offer.value!.item!.spoiler, isTrue);
      expect(rig.media.spoilersOf(_history), {id: true});
      expect(rig.row().media.single.spoiler, isFalse, reason: 'not saved');
      rig.media.toggleSpoiler();
      expect(rig.media.spoilersOf(_history), isEmpty);

      rig.media.toggleSpoiler();
      rig.input.set.cancelEdit();
      expect(rig.media.spoilersOf(_history), isEmpty);
      rig.begin();
      expect(rig.media.offer.value!.item!.spoiler, isFalse);

      rig.now = rig.now.add(const Duration(days: 3));
      rig.rights.update((chat) => chat.copyWith(slowMode: SlowMode.none));
      rig.input.set.cancelEdit();
      rig.begin();
      expect(rig.media.offer.value!.hides, isFalse);
    });

    for (final (name, items) in [
      ('a text', (_Rig rig) => <AttachItem>[]),
      ('a file', (_Rig rig) => [rig.file('a')]),
    ]) {
      _test('is not offered for $name', (tester) async {
        final rig = await _Rig.create(
          tester,
          policy: MessageEditPolicy.desktop,
        );
        await rig.sent(items(rig), form: SendForm.file);
        rig.begin();
        expect(rig.media.offer.value!.hides, isFalse);
        rig.media.toggleSpoiler();
        expect(rig.media.spoilersOf(_history), isEmpty);
      });
    }
  });

  group('pasted or dropped while a message is edited', () {
    IntakeFile fileOf(_Rig rig, String name, String mimeType) => IntakeFile(
      source: IntakeSource.path(rig.path('x')),
      name: name,
      size: 10,
      mimeType: mimeType,
    );

    _test('is a send while none is', (tester) async {
      final rig = await _Rig.create(tester);
      expect(
        await rig.media.take(rig.home, [fileOf(rig, 'x.png', 'image/png')]),
        isFalse,
      );
      expect(
        await rig.media.takePasted(rig.home, [
          const PastedMedia.file('/x.png'),
        ]),
        isFalse,
      );
    });

    _test('a file goes on in the box, with the text of the '
        'field, and Done puts it in the message', (tester) async {
      final rig = await _Rig.create(tester, policy: MessageEditPolicy.desktop);
      await rig.sent([rig.photo('a')]);
      rig.begin();
      rig.input.set.composer.text.text = 'typed';
      rig.media.take(rig.home, [fileOf(rig, 'x.png', 'image/png')]).ignore();
      await rig.until(() => find.byType(ConfirmBoxView).evaluate().isNotEmpty);
      await rig.rest(20);
      final box = tester
          .widget<ConfirmBoxView>(find.byType(ConfirmBoxView))
          .controller;
      expect(box.selection.items.single.facts.name, 'x.png');
      expect(box.selection.limits.singleSelect, isTrue);
      expect(box.panel.caption.richText.plain, 'typed');
      await tester.tap(find.byKey(const ValueKey('attach-send')));
      await rig.until(() => !rig.media.isBusy);
      // No platform prepares the photo here: it goes out as it is.
      expect(tester.takeException(), isA<CaptureFailed>());
      expect(rig.edits, 1);
      expect(rig.names(), ['x.png']);
      expect(rig.row().content, 'typed');
      expect(rig.isEditing, isFalse);
    });

    _test('several files are refused whole, and told: an edit takes one', (
      tester,
    ) async {
      final rig = await _Rig.create(tester, policy: MessageEditPolicy.desktop);
      await rig.sent([rig.photo('a')]);
      rig.begin();
      final x = fileOf(rig, 'x.png', 'image/png');
      expect(await rig.media.take(rig.home, [x, x]), isTrue);
      await tester.pump(const Duration(milliseconds: 300));
      expect(find.byType(ConfirmBoxView), findsNothing);
      expect(find.text(_strings.onlyOneFile), findsOneWidget);
      expect(rig.isEditing, isTrue);
      expect(rig.edits, 0);
      expect(
        await rig.media.takePasted(rig.home, [
          PastedMedia.file(rig.path('x')),
          PastedMedia.file(rig.path('y')),
        ]),
        isTrue,
      );
      await tester.pump(const Duration(milliseconds: 300));
      expect(find.byType(ConfirmBoxView), findsNothing);
    });

    _test('a kind the message does not take is told, and no box opens', (
      tester,
    ) async {
      final rig = await _Rig.create(tester, policy: MessageEditPolicy.desktop);
      await rig.sent([rig.photo('a'), rig.photo('b')]);
      rig.begin();
      expect(
        await rig.media.take(rig.home, [
          fileOf(rig, 'x.pdf', 'application/pdf'),
        ]),
        isTrue,
      );
      await tester.pump(const Duration(milliseconds: 300));
      expect(find.byType(ConfirmBoxView), findsNothing);
      expect(
        find.text(
          rig.rights.denialText(
            CapabilityAction.editMedia,
            const DenialReason.notEditable(EditObstacle.albumKind),
          ),
        ),
        findsOneWidget,
      );
    });

    _test('a picture goes into an album of files as a file', (tester) async {
      final rig = await _Rig.create(tester, policy: MessageEditPolicy.desktop);
      await rig.sent([rig.file('a'), rig.file('b')], form: SendForm.file);
      rig.begin(item: 1);
      rig.media.take(rig.home, [fileOf(rig, 'x.png', 'image/png')]).ignore();
      await rig.until(() => find.byType(ConfirmBoxView).evaluate().isNotEmpty);
      await rig.rest(20);
      final box = tester
          .widget<ConfirmBoxView>(find.byType(ConfirmBoxView))
          .controller;
      expect(box.selection.items.single.kind, AttachKind.file);
      await tester.tap(find.byKey(const ValueKey('attach-send')));
      await rig.until(() => !rig.media.isBusy);
      expect(rig.names(), ['a.pdf', 'x.png']);
      expect(rig.row().media[1].kind, MediaItemKind.file);
    });

    _test('bytes from the clipboard go the same way', (tester) async {
      final rig = await _Rig.create(tester, policy: MessageEditPolicy.desktop);
      await rig.sent([rig.photo('a')]);
      rig.begin();
      final bytes = Uint8List.fromList(File(rig.path('x')).readAsBytesSync());
      rig.media.takePasted(rig.home, [
        PastedMedia.bytes(bytes, mimeType: 'image/png', name: 'clip.png'),
      ]).ignore();
      await rig.until(() => find.byType(ConfirmBoxView).evaluate().isNotEmpty);
      await rig.rest(20);
      final box = tester
          .widget<ConfirmBoxView>(find.byType(ConfirmBoxView))
          .controller;
      expect(box.selection.items.single.facts.name, 'clip.png');
      Navigator.of(tester.element(find.byType(ConfirmBoxView))).pop();
      await rig.until(() => !rig.media.isBusy);
      expect(rig.edits, 0);
      expect(rig.isEditing, isTrue);
    });
  });
}
