/// The chat's attach button with the photo editor: what an edit sends, what a
/// cancel leaves, and what comes back after the app was closed in between.
///
/// **Seam:** [ChatAttach.open] and [ChatAttach.openBox] over the app's test
/// dependencies with a real folder for the edits; the editor is driven
/// through the controller the open surface holds.
library;

import 'dart:async';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:attach_model/attach_model.dart';
import 'package:attach_model/testing.dart';
import 'package:attach_sheet/attach_sheet.dart';
import 'package:bulletins/bulletins.dart';
import 'package:chat_composer/chat_composer.dart';
import 'package:chat_scroll_view/chat_scroll_view.dart'
    show ChatPreImeBackBinding;
import 'package:chat_scroll_view_example/src/common/l10n/generated/app_localizations.dart';
import 'package:chat_scroll_view_example/src/common/model/outgoing_source.dart';
import 'package:chat_scroll_view_example/src/feature/app/widget/app_chrome.dart';
import 'package:chat_scroll_view_example/src/feature/chat/model/chat_action_outcome.dart';
import 'package:chat_scroll_view_example/src/feature/composer/controller/chat_attach.dart';
import 'package:chat_scroll_view_example/src/feature/composer/widget/attach_surfaces_screen.dart';
import 'package:chat_scroll_view_example/src/feature/composer/widget/box_emoji_popup.dart';
import 'package:chat_scroll_view_example/src/feature/initialization/model/dependencies.dart';
import 'package:chrome_foundation/testing.dart';
import 'package:content_model/content_model.dart' as content;
import 'package:content_model/testing.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mpx_core/mpx_core.dart';
import 'package:mpx_core/testing.dart';
import 'package:mpx_editor/mpx_editor.dart';
import 'package:mpx_library/mpx_library.dart';
import 'package:mpx_library/testing.dart' show FakeDropSource;
import 'package:mpx_transfer/mpx_transfer.dart'
    show PublishSource, PublishSource$Prepare;
import 'package:mpx_ui/mpx_ui.dart';
import 'package:panel_pages/panel_pages.dart' show EmojiPage;
import 'package:panel_presentation/panel_presentation.dart';

import '../../../support/chat_actions_fake.dart';
import '../../../support/editor_forms.dart';
import '../../../support/test_dependencies.dart';
import '../../../support/test_l10n.dart';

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

typedef _Sent = ({
  List<PlannedSend> sends,
  Map<AttachItemId, String> inputs,
  Set<AttachItemId> edited,
  Completer<void> journaled,
});

/// Notes what is sent; each send ends as the test lets it.
final class _Sends extends ChatActions$Fake {
  _Sends(this.sent);

  final List<_Sent> sent;

  @override
  Future<ChatActionOutcome> sendPlanned(
    List<PlannedSend> sends, {
    required Map<AttachItemId, PreparedMedia> prepared,
    required Map<AttachItemId, PublishSource> sources,
    required List<List<Rect?>> origins,
  }) async {
    final journaled = Completer<void>();
    sent.add((
      sends: sends,
      inputs: {
        for (final MapEntry(:key, :value) in sources.entries)
          if (value case PublishSource$Prepare(:final input)) key: input.path,
      },
      edited: {
        for (final MapEntry(:key, :value) in sources.entries)
          if (value case PublishSource$Prepare(
            input: PreparationInput(edits: _?),
          ))
            key,
      },
      journaled: journaled,
    ));
    await journaled.future;
    return const ChatActionOutcome.quiet();
  }
}

/// The app over one folder and one key-value store, booted as often as asked.
final class _App {
  _App(this.tester, this.root);

  final WidgetTester tester;
  final Directory root;
  final storage = FakeKeyValueStore();
  final sent = <_Sent>[];
  // One for each surface that takes files.
  final drops = <FakeDropSource>[];
  late Dependencies dependencies;
  late ComposerController composer;
  late ChatAttach attach;
  late BuildContext home;

  String get picture => '${root.path}/original.png';
  Directory get edits => Directory('${root.path}/app/attach_edits');

  Set<String> get files => {
    if (edits.existsSync())
      for (final file in edits.listSync()) file.uri.pathSegments.last,
  };

  static Future<_App> create(WidgetTester tester) async {
    final messenger = tester.binding.defaultBinaryMessenger;
    for (final name in [
      'dev.mpx.device_signals',
      'dev.mpx.library',
      'dev.mpx.library/events',
      'dev.mpx.library/files',
      'plugins.flutter.io/path_provider',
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
    final app = _App(
      tester,
      Directory.systemTemp.createTempSync('chat_attach_edit_'),
    );
    addTearDown(() => app.root.deleteSync(recursive: true));
    await tester.runAsync(() async {
      final recorder = ui.PictureRecorder();
      ui.Canvas(recorder).drawColor(const Color(0xFF3366CC), BlendMode.src);
      final image = await recorder.endRecording().toImage(80, 60);
      final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
      image.dispose();
      File(app.picture).writeAsBytesSync(bytes!.buffer.asUint8List());
    });
    await app.boot();
    return app;
  }

  /// The app started over what it left on the device.
  Future<void> boot() async {
    final booted = dependencies = (await tester.runAsync(
      () => createTestDependencies(
        storage: storage,
        // No device library: the file page alone, and no plugin asked.
        mediaLibrary: () => null,
        databaseDirectory: () async => '${root.path}/app',
      ),
    ))!;
    addTearDown(() => tester.runAsync(() async => booted.dispose()));
    final text = composer = ComposerController();
    addTearDown(text.dispose);
    final bulletins = BulletinController(
      policy: const BulletinPolicy.android(),
    );
    addTearDown(bulletins.dispose);
    attach = ChatAttach(
      dependencies: booted.chat.attach,
      drops: () => (drops..add(FakeDropSource())).last,
      composer: text,
      bulletins: BulletinSurfaces()..register(bulletins),
      chatKey: () => 'chat.1',
      encoder: _DiskEncoder(),
      actions: _Sends(sent),
      l10n: () => TestL10n.ru,
      surfaces: AttachSurfaces$Screen(booted.editor),
    );
    await tester.pumpWidget(
      MaterialApp(
        key: UniqueKey(),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        builder: (context, child) =>
            AppChrome(dependencies: booted.chrome, child: child!),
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
  }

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

  AttachSheet get sheet => tester.widget(find.byType(AttachSheet));

  Future<void> open() async {
    attach.open(home).ignore();
    await until(() => find.byType(AttachSheet).evaluate().isNotEmpty);
    await rest(20);
  }

  AttachEditor get editor => tester
      .widget<AttachCaptionBar>(
        find.byType(AttachCaptionBar, skipOffstage: false).first,
      )
      .controller
      .editor!;

  AttachSheetController get controller => AttachSheetController.of(
    tester.element(find.byType(AttachCaptionBar, skipOffstage: false).first),
  );

  /// Edits [item] in the editor of the open sheet.
  Future<void> edit(AttachItem item) async {
    final editor = this.editor;
    editor.open(tester.element(find.byType(AttachSheet)), item).ignore();
    await until(() => find.byType(EditSurface).evaluate().isNotEmpty);
    final surface = tester
        .widget<EditSurface>(find.byType(EditSurface))
        .controller;
    await until(() => surface.session.value is EditSessionState$Editing);
    surface.enter(EditTool.brush);
    await rest();
    surface.session.paint
      ..addShape(PaintShapeKind.ellipse)
      ..releaseShape();
    surface.accept();
    await rest();
    surface.done();
    await until(() => !editor.isBusy);
    await rest();
  }

  Future<void> close(AttachOutcome outcome) async {
    controller.close(outcome).ignore();
    await until(() => find.byType(AttachSheet).evaluate().isEmpty);
    await rest(20);
  }

  AttachOutcome send() => AttachOutcome.send(
    SendRequest(
      items: sheet.selection.itemsToSend,
      caption: sheet.selection.caption,
      options: const SendOptions(),
    ),
  );
}

void main() {
  AttachItem photoOf(_App app) => AttachItem(
    id: const AttachItemId('picked'),
    kind: AttachKind.photo,
    source: AttachSource.file(app.picture),
    facts: const AttachFacts(name: 'original.png'),
  );

  String renderedOf(AttachItem item) =>
      AttachEditResults.fileOf(item.derived?.localKey)!.value;

  testWidgets('what is sent is prepared from the edited file, which stays; '
      'the draft ends once the send is journaled, not before', (tester) async {
    final app = await _App.create(tester);
    final original = File(app.picture).readAsBytesSync();
    await app.open();
    await app.edit(photoOf(app));
    final item = app.sheet.selection.items.single;
    final rendered = renderedOf(item);
    expect(app.files, contains(rendered));

    await app.close(app.send());

    final sent = app.sent.single;
    expect(sent.inputs.values.single, item.derived!.localKey);
    expect(
      app.files,
      contains(rendered),
      reason: 'nothing names it yet but the open that has closed',
    );
    expect(
      await app.dependencies.editor.edits.drafts.read('chat.1'),
      isNotNull,
    );

    // What the outbox journaled names the file from here on.
    app.dependencies.account.outbox.media.know(
      app.dependencies.account.outbox.media.mint(),
      OutgoingSource.key(MediaKey.parse(item.derived!.localKey!)),
    );
    sent.journaled.complete();
    await app.rest();

    expect(await app.dependencies.editor.edits.drafts.read('chat.1'), isNull);
    expect(app.files, {rendered}, reason: 'the recipe and the rest went');
    expect(File(app.picture).readAsBytesSync(), original);
  });

  testWidgets('a cancel lets the draft and its files go', (tester) async {
    final app = await _App.create(tester);
    await app.open();
    await app.edit(photoOf(app));
    expect(app.files, isNotEmpty);

    await app.close(const AttachOutcome.cancelled());

    expect(app.files, isEmpty);
    await app.open();
    expect(app.sheet.selection.items, isEmpty);
  });

  testWidgets('closed by the system, the app comes back with what was picked '
      'and edited, which can be edited again and sent', (tester) async {
    final app = await _App.create(tester);
    await app.open();
    await app.edit(photoOf(app));
    app.sheet.selection
      ..toggle(AttachItems.file('gone'))
      ..caption = const content.RichText.plain('look');
    await app.rest(100);
    final rendered = renderedOf(app.sheet.selection.items.first);

    // No outcome: the process ends with the sheet up.
    await app.boot();
    await app.rest();
    expect(app.files, contains(rendered), reason: 'the sweep of the start');
    await app.open();

    final selection = app.sheet.selection;
    final item = selection.items.single;
    expect(item.id, const AttachItemId('picked'), reason: 'the other is gone');
    expect(renderedOf(item), rendered);
    expect(selection.caption.plain, 'look');
    expect(app.editor.edited(item).edits, item.edits);

    await app.edit(item);
    final again = renderedOf(app.sheet.selection.items.single);
    expect(again, isNot(rendered));
    await app.close(app.send());
    expect(app.sent.single.inputs.values.single, contains(again));
  });

  testWidgets('the box hands its photos over prepared and an edited video to '
      'its job, with the edits', (tester) async {
    final app = await _App.create(tester);
    const photo = AttachItem(
      id: AttachItemId('p'),
      kind: AttachKind.photo,
      source: AttachSource.file('/p.jpg'),
    );
    final video = AttachItem(
      id: const AttachItemId('v'),
      kind: AttachKind.video,
      source: const AttachSource.file('/v.mov'),
      edits: ItemEdits(
        recipe: const EditRecipeBytesCodec().encode(
          EditRecipe(
            source: const RecipeSource(
              MediaDimensions(1920, 1080),
              duration: Duration(seconds: 20),
            ),
            video: const VideoPart(muted: true),
          ),
        ),
      ),
      derived: const DerivedOutput(muted: true),
    );
    app.attach = ChatAttach(
      dependencies: app.dependencies.chat.attach,
      drops: () => null,
      composer: app.composer,
      bulletins: app.attach.bulletins,
      actions: app.attach.actions,
      l10n: () => TestL10n.ru,
      surfaces: AttachSurfaces$Screen(app.dependencies.editor),
      picker: (_) async => AttachOutcome.send(
        SendRequest(
          items: [photo, video],
          caption: content.RichText.empty,
          options: const SendOptions(),
        ),
        prepared: {
          photo.id: const PreparedMedia(
            kind: PreparedKind.photo,
            path: '/out.jpg',
            isOriginal: false,
            byteSize: 1,
          ),
        },
      ),
    );
    app.attach.open(app.home).ignore();
    await app.until(() => app.sent.isNotEmpty);
    final sent = app.sent.single;
    expect(sent.inputs, {video.id: '/v.mov'});
    expect(sent.edited, {video.id});
    expect(sent.sends, hasLength(2), reason: 'an animation leaves the album');
  });

  testWidgets('a send refused by the plan keeps the picks for the next open', (
    tester,
  ) async {
    final app = await _App.create(tester);
    await app.open();
    await app.edit(photoOf(app));
    final item = app.sheet.selection.items.single;

    await app.close(
      AttachOutcome.send(
        SendRequest(
          items: const [],
          caption: content.RichText.empty,
          options: const SendOptions(),
        ),
      ),
    );

    expect(app.sent, isEmpty);
    await app.open();
    expect(app.sheet.selection.items.single, item);
  });

  testWidgets('the edited photo is drawn by its key wherever the app draws '
      'one', (tester) async {
    final app = await _App.create(tester);
    await app.open();
    await app.edit(photoOf(app));
    final item = app.sheet.selection.items.single;
    // The fake encoder writes no picture: a real one takes its place.
    File(
      '${app.edits.path}/${renderedOf(item)}',
    ).writeAsBytesSync(File(app.picture).readAsBytesSync());

    final key = MediaKey.parse(item.derived!.localKey!);
    // As every surface does with the picture it is given.
    final assets = app.dependencies.assets.media
      ..know(MediaDescriptor(key: key, kind: MediaKind.still));

    final binding = assets.attach(
      key,
      const AssetSpec(pixelWidth: 40, pixelHeight: 30),
      const AssetProfile(),
    );
    await app.until(() => binding.readiness.isFinal);
    expect(EditedKeys.read(binding.key), isNotNull);
    binding.detach();
  });

  testWidgets('files dropped while the box is opening join it; the box edits '
      'its photos', (tester) async {
    final app = await _App.create(tester);
    // The test font is wider than the box's own.
    tester.platformDispatcher.textScaleFactorTestValue = 0.7;
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    IntakeFile file(String name) => IntakeFile(
      source: IntakeSource.path(
        File(app.picture).copySync('${app.root.path}/$name').path,
      ),
      name: name,
      size: 10,
      mimeType: 'image/png',
    );

    app.attach.openBox(app.home, [file('a.png')]).ignore();
    app.attach.openBox(app.home, [file('b.png')]).ignore();
    await app.until(() => find.byType(ConfirmBoxView).evaluate().isNotEmpty);
    await app.rest();

    final box = tester
        .widget<ConfirmBoxView>(find.byType(ConfirmBoxView))
        .controller;
    expect(
      [for (final item in box.selection.items) item.facts.name],
      ['a.png', 'b.png'],
    );
    expect(box.canEdit(box.selection.items.first), isTrue);
  });

  testWidgets(
    'a photo of the box is edited in the form of the platform; closed, the '
    'box is there and its caption has the keyboard no more than before',
    (tester) async {
      final app = await _App.create(tester);
      tester.platformDispatcher.textScaleFactorTestValue = 0.7;
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      app.attach.openBox(app.home, [
        IntakeFile(
          source: IntakeSource.path(app.picture),
          name: 'a.png',
          size: 10,
          mimeType: 'image/png',
        ),
      ]).ignore();
      await app.until(() => find.byType(ConfirmBoxView).evaluate().isNotEmpty);
      await app.rest();
      final box = tester
          .widget<ConfirmBoxView>(find.byType(ConfirmBoxView))
          .controller;
      final item = box.selection.items.single;
      box.edit(tester.element(find.byType(ConfirmBoxView)), item).ignore();
      await app.until(() => find.byType(EditSurface).evaluate().isNotEmpty);
      final surface = tester
          .widget<EditSurface>(find.byType(EditSurface))
          .controller;
      await app.until(() => surface.session.value is EditSessionState$Editing);
      expect(tester.testTextInput.isVisible, isFalse);
      await EditorForms.check(tester, rest: app.rest);

      surface.close();
      await app.until(() => find.byType(EditSurface).evaluate().isEmpty);
      await app.rest();
      expect(find.byType(ConfirmBoxView), findsOneWidget);
      expect(tester.testTextInput.isVisible, isFalse);
    },
    variant: EditorForms.variant,
  );

  testWidgets(
    'the open box takes what is dropped on it and pasted into its caption, '
    'and its emoji button types into the caption',
    (tester) async {
      final app = await _App.create(tester);
      tester.view.physicalSize = const Size(900, 900);
      tester.platformDispatcher.textScaleFactorTestValue = 0.7;
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      IntakeFile file(String name) => IntakeFile(
        source: IntakeSource.path(
          File(app.picture).copySync('${app.root.path}/$name').path,
        ),
        name: name,
        size: 10,
        mimeType: 'image/png',
      );
      app.attach.openBox(app.home, [file('a.png')]).ignore();
      await app.until(() => find.byType(ConfirmBoxView).evaluate().isNotEmpty);
      await app.rest();
      final box = tester
          .widget<ConfirmBoxView>(find.byType(ConfirmBoxView))
          .controller;

      app.drops.last.drop([
        file('b.png'),
      ], at: tester.getCenter(find.byKey(const ValueKey('confirm-box'))));
      await app.rest();
      final pasted = file('c.png').source as IntakeSource$Path;
      box
          .panel
          .caption
          .onPastedMedia!([
            content.PastedMedia.file(pasted.path, mimeType: 'image/png'),
            const content.PastedMedia.file(
              '/none/d.png',
              mimeType: 'image/png',
            ),
          ])
          .ignore();
      await app.until(() => box.selection.length == 3);
      expect(
        [for (final item in box.selection.items) item.facts.name],
        ['a.png', 'b.png', 'c.png'],
      );

      await tester.tap(find.byKey(const ValueKey('confirm-box-emoji')));
      await app.rest();
      expect(box.popup!.isOpen.value, isTrue);
      expect(find.byType(EmojiPage), findsOneWidget);
      expectChromeText(tester, within: find.byType(PanelPresentationView));
      (box.popup! as BoxEmojiPopup).shell
          .hostFor('emoji')
          .pick(
            const content.ContentKey.unicode('😀'),
            kind: content.SemanticKind.unicodeEmoji,
          );
      await tester.pump();
      expect(box.panel.caption.text.text, '😀');
      expect(box.popup!.close(), isTrue);
      await app.rest();
      expect(find.byType(EmojiPage), findsNothing);
      // The draft is written a moment after the typing.
      await tester.pump(const Duration(seconds: 1));
      await app.rest();
    },
    variant: TargetPlatformVariant.only(TargetPlatform.macOS),
  );
}
