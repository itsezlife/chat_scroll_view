/// The pictures the user makes for the app: from a picked photo through the
/// editor to where the app shows them, and after a restart.
///
/// **Seam:** the settings page and [AppPictures] over the app's test
/// dependencies with a real folder for the edits; the editor is driven through
/// the controller its surface holds.
library;

import 'dart:async';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:chat_scroll_view/chat_scroll_view.dart'
    show
        ChatEmojiBody,
        ChatEmojiPolicy,
        ChatPreImeBackBinding,
        ChatSelectionController;
import 'package:chat_scroll_view_example/src/backend/fake/fixtures/animated_emoji_pack.dart';
import 'package:chat_scroll_view_example/src/backend/fake/fixtures/bundled_documents.dart';
import 'package:chat_scroll_view_example/src/common/config/app_config.dart';
import 'package:chat_scroll_view_example/src/common/l10n/generated/app_localizations.dart';
import 'package:chat_scroll_view_example/src/common/model/sticker_message_body.dart';
import 'package:chat_scroll_view_example/src/feature/app/widget/app_chrome.dart';
import 'package:chat_scroll_view_example/src/feature/app/widget/chat_width_theme.dart';
import 'package:chat_scroll_view_example/src/feature/initialization/model/dependencies.dart';
import 'package:chat_scroll_view_example/src/feature/media_editor/controller/app_pictures.dart';
import 'package:chat_scroll_view_example/src/feature/media_editor/controller/editor_content.dart';
import 'package:chat_scroll_view_example/src/feature/media_editor/widget/editor_surfaces_screen.dart';
import 'package:chat_scroll_view_example/src/feature/message/model/large_emoji_policy.dart';
import 'package:chat_scroll_view_example/src/feature/message/model/message_body_context.dart';
import 'package:chat_scroll_view_example/src/feature/message/model/message_editability.dart';
import 'package:chat_scroll_view_example/src/feature/message/widget/emoji_message.dart';
import 'package:chat_scroll_view_example/src/feature/message/widget/message_markdown_theme.dart';
import 'package:chat_scroll_view_example/src/feature/settings/model/settings_groups.dart';
import 'package:chat_scroll_view_example/src/feature/settings/widget/pictures_settings_section.dart';
import 'package:chat_scroll_view_example/src/feature/settings/widget/settings_page.dart';
import 'package:chat_scroll_view_example/src/feature/wallpaper/data/app_wallpaper.dart';
import 'package:chat_scroll_view_example/src/feature/wallpaper/widget/app_wallpaper_scope.dart';
import 'package:chat_wallpaper/chat_wallpaper.dart';
import 'package:chrome_foundation/chrome_foundation.dart';
import 'package:chrome_foundation/testing.dart';
import 'package:content_assets/content_assets.dart';
import 'package:content_model/content_model.dart';
import 'package:content_model/testing.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart' show RenderRepaintBoundary;
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mpx_core/mpx_core.dart';
import 'package:mpx_core/testing.dart';
import 'package:mpx_editor/mpx_editor.dart';
import 'package:mpx_library/mpx_library.dart';
import 'package:mpx_library/testing.dart';

import '../../../support/editor_forms.dart';
import '../../../support/test_dependencies.dart';
import '../../../support/test_l10n.dart';

const _wallpaper = WallpaperChoice.mask;

/// Writes every still as a PNG, which this process reads again.
final class _PngEncoder implements PixelEncoder {
  @override
  Set<StillFormat> get formats => const {StillFormat.jpeg, StillFormat.png};

  @override
  Future<EncodedPixels> encode(
    PixelImage pixels, {
    required StillFormat format,
    int quality = 87,
    bool alpha = false,
    String? outputPath,
  }) async {
    final PixelImage(:rgba, size: MediaDimensions(:width, :height)) = pixels;
    final straight = Uint8List.fromList(rgba);
    if (!alpha) {
      for (var at = 3; at < straight.length; at += 4) {
        straight[at] = 0xFF;
      }
    }
    final decoded = Completer<ui.Image>();
    ui.decodeImageFromPixels(
      straight,
      width,
      height,
      ui.PixelFormat.rgba8888,
      decoded.complete,
    );
    final image = await decoded.future;
    final png = (await image.toByteData(
      format: ui.ImageByteFormat.png,
    ))!.buffer.asUint8List();
    image.dispose();
    if (outputPath case final path?) {
      File(path)
        ..parent.createSync(recursive: true)
        ..writeAsBytesSync(png);
    }
    return EncodedPixels(
      format: format,
      size: pixels.size,
      byteSize: png.length,
      bytes: outputPath == null ? png : null,
    );
  }
}

/// The settings over one folder and one key-value store, booted as often as
/// asked.
final class _App {
  _App(this.tester, this.root);

  final WidgetTester tester;
  final Directory root;
  final storage = FakeKeyValueStore();
  final intake = FakeFileIntake();
  final segmenter = FakeSubjectSegmenter(
    // The middle of the photo's 80 × 60.
    find: (still) => [
      FakeSubjectSegmenter.rectangle(
        still.size.width ~/ 4,
        still.size.height ~/ 4,
        still.size.width ~/ 2,
        still.size.height ~/ 2,
      ),
    ],
  );
  late Dependencies dependencies;
  late AppPictures pictures;

  /// Whether the app has the library that writes animated stickers.
  bool writesAnimations = false;

  static Future<_App> create(WidgetTester tester, {bool keeps = true}) async {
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
    tester.view
      ..physicalSize = const Size(390, 780)
      ..devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final app = _App(
      tester,
      Directory.systemTemp.createTempSync('demo_pictures_'),
    );
    addTearDown(() => app.root.deleteSync(recursive: true));
    await tester.runAsync(() async {
      final recorder = ui.PictureRecorder();
      ui.Canvas(recorder).drawColor(const Color(0xFF3366CC), BlendMode.src);
      final image = await recorder.endRecording().toImage(80, 60);
      final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
      image.dispose();
      File(app.photo).writeAsBytesSync(bytes!.buffer.asUint8List());
    });
    await app.boot(keeps: keeps);
    return app;
  }

  String get photo => '${root.path}/original.png';
  Directory get edits => Directory('${root.path}/app/attach_edits');

  Set<String> get files => {
    if (edits.existsSync())
      for (final file in edits.listSync()) file.uri.pathSegments.last,
  };

  Future<void> boot({bool keeps = true}) async {
    imageCache
      ..clear()
      ..clearLiveImages();
    final booted = dependencies = (await tester.runAsync(
      () => createTestDependencies(
        storage: storage,
        mediaLibrary: () => null,
        databaseDirectory: keeps ? () async => '${root.path}/app' : null,
      ),
    ))!;
    addTearDown(() => tester.runAsync(() async => booted.dispose()));
    pictures = AppPictures(
      booted.editor,
      intake: () async => intake,
      encoder: _PngEncoder(),
      segmenter: segmenter,
      animationEncoder: () => FakeAnimationEncoder(
        read: (path) => File(path).readAsBytesSync(),
        write: (path, bytes) => File(path).writeAsBytesSync(bytes),
        isAvailable: writesAnimations,
      ),
    );
    await tester.pumpWidget(
      MaterialApp(
        key: UniqueKey(),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        builder: (context, child) => AppChrome(
          dependencies: booted.chrome,
          child: ValueListenableBuilder(
            valueListenable: booted.editor.kept,
            builder: (context, kept, _) => AppWallpaperScope(
              wallpaper: AppWallpaper.of(_wallpaper, kept.wallpaper),
              pictures: {
                if (kept.wallpaper case final picture?)
                  picture.file.name: pictures.imageOf(picture),
              },
              child: MessageMarkdownTheme(child: ChatWidthTheme(child: child!)),
            ),
          ),
        ),
        home: SettingsPage(
          groups: SettingsGroups(
            messages: booted.chatStores.messages,
            clipboard: booted.clipboard,
            pictures: PicturesSettingsGroup(pictures: pictures, name: 'Ann'),
          ),
        ),
      ),
    );
    await rest(20);
  }

  EditorSurfaces$Screen get surfaces =>
      EditorSurfaces$Screen(dependencies.editor);

  BuildContext get home => tester.element(find.byType(SettingsPage));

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

  /// The menu's row [label], from the settings' row [key].
  Future<void> choose(Key key, String label) async {
    await tester.tap(find.byKey(key));
    await rest();
    // The menu's guard against the tap that opened it counts real time.
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 300)),
    );
    await tester.tap(find.text(label));
    await rest(20);
  }

  void pick() => intake.enqueuePick([
    IntakeFile(
      name: 'original.png',
      source: IntakeSource.path(photo),
      size: File(photo).lengthSync(),
    ),
  ]);

  Future<EditSurfaceController> editor() async {
    await until(() => find.byType(EditSurface).evaluate().isNotEmpty);
    final surface = tester
        .widget<EditSurface>(find.byType(EditSurface))
        .controller;
    await until(() => surface.session.value is EditSessionState$Editing);
    await rest();
    return surface;
  }

  Future<void> done(EditSurfaceController surface) async {
    expect(surface.done(), isTrue);
    await until(() => find.byType(EditSurface).evaluate().isEmpty);
    await rest();
  }

  /// What lies behind [bubble].
  static const Color behind = Color(0xFFFF00FF);

  /// Shows a message of the sticker [key]; answers the colour on screen at a
  /// place of it, in parts of its sides.
  Future<Color Function(double x, double y)> bubble(ContentKey key) async {
    final policy = ValueNotifier(const LargeEmojiPolicy(enabled: true));
    final selection = ChatSelectionController();
    addTearDown(() {
      selection.dispose();
      policy.dispose();
    });
    const shot = ValueKey('shot');
    await tester.pumpWidget(
      MaterialApp(
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        builder: (context, child) =>
            AppChrome(dependencies: dependencies.chrome, child: child!),
        home: Center(
          child: RepaintBoundary(
            key: shot,
            child: ColoredBox(
              color: behind,
              child: EmojiMessage(
                messageId: 1,
                emojiOnly: EmojiOnly([EmojiOnlyItem(key)]),
                selection: selection,
                host: MessageBodyContext(
                  documents: BundledDocuments.document,
                  stickerFor: AnimatedEmojiPack.stickerFor,
                  assets: dependencies.assets,
                  policy: policy,
                  describe: dependencies.panel.describe,
                ),
                createdAt: DateTime(2026, 1, 1, 9, 5),
                isOutgoing: true,
                policy: const ChatEmojiPolicy.android(),
              ),
            ),
          ),
        ),
      ),
    );
    await rest(60);
    final boundary = tester.renderObject<RenderRepaintBoundary>(
      find.byKey(shot),
    );
    final picture = tester
        .getRect(find.byType(ChatEmojiBody))
        .shift(-tester.getTopLeft(find.byKey(shot)));
    final (rgba, width) = (await tester.runAsync(() async {
      final image = await boundary.toImage();
      final rgba = await image.toByteData();
      image.dispose();
      return (rgba!, image.width);
    }))!;
    Color at(double x, double y) {
      final start =
          ((picture.top + picture.height * y).toInt() * width +
              (picture.left + picture.width * x).toInt()) *
          4;
      return Color.fromARGB(
        rgba.getUint8(start + 3),
        rgba.getUint8(start),
        rgba.getUint8(start + 1),
        rgba.getUint8(start + 2),
      );
    }

    return at;
  }

  /// The sticker [key] as the chat's own content draws it, 128 on a side.
  Future<int Function(int x, int y)> alphaOf(ContentKey key) async {
    ui.Image? image;
    EditorContent(
      dependencies: dependencies.editor,
      surfaces: EditorSurfaces$Screen(dependencies.editor),
      intake: intake,
    ).picture(HostContentKey(key.encoded), 128).then((made) {
      image = (made! as HostPicture$Still).image;
    }).ignore();
    await until(() => image != null);
    final rgba = (await tester.runAsync(image!.toByteData))!;
    image!.dispose();
    await rest(5);
    int alphaAt(int x, int y) => rgba.getUint8((y * 128 + x) * 4 + 3);
    return alphaAt;
  }
}

void main() {
  final picture = find.byKey(PicturesSettingsSections.pictureKey);

  for (final (label, name) in [
    ('Выбрать фото', 'the whole editor'),
    ('Только обрезать', 'the crop alone'),
  ]) {
    testWidgets('a profile picture with $name, untouched; it is there after a '
        'restart and its file stays; removed, the file goes', (tester) async {
      final app = await _App.create(tester);
      expect(picture, findsNothing);
      app.pick();
      await app.choose(PicturesSettingsSections.avatarKey, label);
      await app.done(await app.editor());

      final avatar = app.dependencies.editor.kept.value.avatar!;
      expect((avatar.width, avatar.height), (60, 60));
      expect(picture, findsOneWidget);
      expect(app.files, {avatar.file.name});

      await app.boot();
      expect(picture, findsOneWidget);
      expect(app.dependencies.editor.kept.value.avatar, avatar);
      expect(app.files, {avatar.file.name}, reason: 'the sweep knows it');

      await app.choose(PicturesSettingsSections.avatarKey, 'Удалить фото');
      expect(picture, findsNothing);
      await app.boot();
      expect(picture, findsNothing);
      expect(app.files, isEmpty);
    });
  }

  testWidgets('a photo behind the chats, and the usual wallpaper again', (
    tester,
  ) async {
    final app = await _App.create(tester);
    ChatWallpaper? shown() => ChatWallpaperTheme.maybeOf(app.home);
    expect(shown(), AppWallpaper.of(_wallpaper));

    app.pick();
    await app.choose(PicturesSettingsSections.wallpaperKey, 'Выбрать фото');
    await app.done(await app.editor());
    final kept = app.dependencies.editor.kept.value.wallpaper!;
    expect((kept.width, kept.height), (80, 60));
    final wallpaper = ChatWallpaper.picture(
      kept.file.name,
      const Color(0xFF3366CC),
    );
    expect(shown(), wallpaper);
    expect(find.text('Своё фото'), findsOneWidget);
    // Behind the settings' own two messages, as in a chat.
    expect(
      find.descendant(
        of: find.byType(ChatWallpaperView),
        matching: find.byType(RawImage),
      ),
      findsWidgets,
    );

    await app.boot();
    expect(shown(), wallpaper);
    expect(app.files, {kept.file.name});

    await app.choose(
      PicturesSettingsSections.wallpaperKey,
      'Вернуть стандартный',
    );
    expect(shown(), AppWallpaper.of(_wallpaper));
  });

  testWidgets('a sticker cut out by a tap is transparent around it in the '
      "chat's own content, also after a restart", (tester) async {
    final app = await _App.create(tester);
    app.pick();
    ContentKey? made;
    app.pictures
        .createSticker(app.home, surfaces: app.surfaces)
        .then((key) => made = key)
        .ignore();
    final surface = await app.editor();
    expect(surface.enter(EditTool.cutout), isTrue);
    final cutout = surface.session.cutout;
    await app.until(() => cutout.value.offer is CutoutOffer$Ready);
    await app.rest();
    cutout.startPick();
    await tester.tapAt(cutout.canvasCenter!);
    await app.rest(60);
    surface.accept();
    await app.rest();
    await app.done(surface);
    await app.until(() => made != null);

    for (var run = 0; run < 2; run++) {
      final alpha = await app.alphaOf(made!);
      expect(alpha(64, 64), 0xFF);
      expect(alpha(2, 2), 0, reason: 'the clip of a corner');
      expect(alpha(64, 10), 0, reason: 'cut away, inside of the clip');
      expect(alpha(6, 64), 0, reason: 'cut away, inside of the clip');
      final body = StickerMessageBody.ofKey(
        made!,
        describe: app.dependencies.panel.describe,
      )!;
      expect(body, '![Стикер](${made!.encoded})');
      final colour = await app.bubble(made!);
      expect(colour(0.5, 0.5), const Color(0xFF3366CC));
      expect(colour(0.02, 0.02), _App.behind);
      expect(colour(0.5, 0.08), _App.behind);
      expect(
        MessageEditability.canEditBody(
          body,
          describe: app.dependencies.panel.describe,
        ),
        isFalse,
      );
      await app.boot();
    }
  });

  testWidgets(
    'where nothing finds an object, it is erased by hand',
    (tester) async {
      final app = await _App.create(tester);
      app.segmenter.availability.value =
          const SegmentationAvailability.unavailable();
      app.pick();
      ContentKey? made;
      app.pictures
          .createSticker(app.home, surfaces: app.surfaces)
          .then((key) => made = key)
          .ignore();
      final surface = await app.editor();
      expect(surface.enter(EditTool.cutout), isTrue);
      await app.rest();
      final cutout = surface.session.cutout..setBrush(MaskMode.erase);
      await tester.pump();
      final center = cutout.canvasCenter!;
      await tester.dragFrom(
        center - const Offset(60, 0),
        const Offset(120, 0),
        touchSlopX: 0,
        touchSlopY: 0,
      );
      await app.rest();
      surface.accept();
      await app.rest();
      await app.done(surface);
      await app.until(() => made != null);
      final alpha = await app.alphaOf(made!);
      expect(alpha(64, 64), 0);
      expect(alpha(64, 10), 0xFF);
    },
    variant: const TargetPlatformVariant({
      TargetPlatform.android,
      TargetPlatform.windows,
    }),
  );

  for (final writes in [true, false]) {
    testWidgets('a sticker with something moving is '
        '${writes ? 'a video sticker with its still' : 'a still, and it is told'}'
        ', also after a restart', (tester) async {
      final app = await _App.create(tester);
      app
        ..writesAnimations = writes
        ..pick();
      ContentKey? made;
      app.pictures
          .createSticker(app.home, surfaces: app.surfaces)
          .then((key) => made = key)
          .ignore();
      final surface = await app.editor();
      surface.enter(EditTool.brush);
      await app.rest();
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
      await app.rest();
      surface.accept();
      await app.rest();
      await app.done(surface);
      if (!writes) {
        await app.until(() => find.byType(ChromeAlert).evaluate().isNotEmpty);
        expect(find.text('Анимация здесь не проигрывается'), findsOneWidget);
        expectChromeText(tester);
        await app.rest();
        await tester.tap(find.text('Закрыть'));
      }
      await app.until(() => made != null);

      final sticker = app.dependencies.editor.kept.value.stickers.single;
      expect(sticker.animation, writes ? isNotNull : isNull);
      for (var run = 0; run < 2; run++) {
        expect(app.files, {for (final file in sticker.files) file.name});
        final media = app.dependencies.panel.describe(made!)!.mediaDescriptor!;
        expect(media.kind, writes ? MediaKind.video : MediaKind.still);
        expect(media.silentLoop, isFalse);
        Future<String> pathOf(FetchPart part) async {
          final fetched = await app.dependencies.editor.moving.fetcher.fetch(
            FetchRequest(
              descriptor: media,
              part: part,
              priority: AssetPriority.visible,
              cancellation: CancellationToken(),
            ),
          );
          return (fetched as FetchedFile).path;
        }

        expect(
          await pathOf(FetchPart.content),
          endsWith((sticker.animation ?? sticker.file).name),
        );
        if (writes) {
          expect(
            await pathOf(FetchPart.thumbnail),
            endsWith(sticker.file.name),
          );
        }
        await app.boot();
      }
    });
  }

  for (final (name, open) in <(String, void Function(_App app))>[
    (
      'a profile picture',
      (app) => app.pictures.changeAvatar(app.home, surfaces: app.surfaces),
    ),
    (
      'a wallpaper',
      (app) => app.pictures.changeWallpaper(app.home, surfaces: app.surfaces),
    ),
    (
      'a sticker',
      (app) => app.pictures.createSticker(app.home, surfaces: app.surfaces),
    ),
  ]) {
    testWidgets('$name is made in the form of the platform', (tester) async {
      final app = await _App.create(tester);
      app.pick();
      open(app);
      final surface = await app.editor();
      await EditorForms.check(tester, rest: app.rest);
      surface.close();
      await app.until(() => find.byType(EditSurface).evaluate().isEmpty);
      await app.rest();
    }, variant: EditorForms.variant);
  }

  testWidgets('asked for many times at once, one editor opens; closed, '
      'nothing is kept', (tester) async {
    final app = await _App.create(tester);
    app.pick();
    for (var i = 0; i < 4; i++) {
      app.pictures.changeAvatar(app.home, surfaces: app.surfaces).ignore();
    }
    final surface = await app.editor();
    expect(find.byType(EditSurface), findsOneWidget);
    surface.close();
    await app.until(() => find.byType(EditSurface).evaluate().isEmpty);
    await app.rest();
    expect(app.dependencies.editor.kept.value.avatar, isNull);
    expect(app.files, isEmpty);
  });

  testWidgets('where no file can be kept it says why, in the text of the '
      'app', (tester) async {
    final app = await _App.create(tester, keeps: false);
    app.pick();
    await app.choose(PicturesSettingsSections.avatarKey, 'Выбрать фото');
    await app.rest();
    expect(find.byType(EditSurface), findsNothing);
    expect(find.byType(ChromeAlert), findsOneWidget);
    expect(find.text('Редактор недоступен'), findsOneWidget);
    expectChromeText(tester);
    await tester.tap(find.text('Закрыть'));
    await app.rest();
    expect(find.byType(ChromeAlert), findsNothing);
    expectChromeText(tester);
  });

  testWidgets("a changed picture is dropped after the app's own question", (
    tester,
  ) async {
    final app = await _App.create(tester);
    app.pick();
    app.pictures.changeAvatar(app.home, surfaces: app.surfaces).ignore();
    final surface = await app.editor();
    surface.enter(EditTool.brush);
    await app.rest();
    surface.session.paint
      ..addShape(PaintShapeKind.ellipse)
      ..releaseShape();
    expect(surface.cancel(), isTrue);
    await app.rest();
    expect(find.byType(ChromeAlert), findsOneWidget);
    expectChromeText(tester);
    await tester.tap(find.text('Не сохранять'));
    await app.rest();
    expect(surface.value.tool, EditTool.frame);
    expect(app.dependencies.editor.kept.value.avatar, isNull);
  });
}
