/// The chat's stickers and emoji over a picture in the media editor.
///
/// **Seam:** [EditorContentSheet.show] and [EditorContent] over the app's
/// test dependencies, inside of the app's chrome.
library;

import 'dart:io';
import 'dart:ui' as ui;

import 'package:chat_scroll_view_example/src/backend/fake/fixtures/animated_emoji_pack.dart';
import 'package:chat_scroll_view_example/src/common/l10n/generated/app_localizations.dart';
import 'package:chat_scroll_view_example/src/feature/app/widget/app_chrome.dart';
import 'package:chat_scroll_view_example/src/feature/composer/data/emoji_panel_page.dart';
import 'package:chat_scroll_view_example/src/feature/composer/data/media_panel_pages.dart';
import 'package:chat_scroll_view_example/src/feature/initialization/model/dependencies.dart';
import 'package:chat_scroll_view_example/src/feature/media_editor/controller/editor_content.dart';
import 'package:chat_scroll_view_example/src/feature/media_editor/widget/editor_content_popup.dart';
import 'package:chat_scroll_view_example/src/feature/media_editor/widget/editor_content_sheet.dart';
import 'package:chat_scroll_view_example/src/feature/media_editor/widget/editor_surfaces_screen.dart';
import 'package:chrome_foundation/testing.dart';
import 'package:content_model/content_model.dart';
import 'package:content_model/testing.dart' show FakeRichClipboard;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mpx_core/mpx_core.dart'
    show HostContentHint, HostContentKey, RecipeAssetId, SourceSize;
import 'package:mpx_editor/mpx_editor.dart';
import 'package:mpx_library/mpx_library.dart';
import 'package:mpx_library/testing.dart';
import 'package:panel_pages/panel_pages.dart' show EmojiPage;
import 'package:panel_shell/panel_shell.dart';

import '../../../support/test_dependencies.dart';
import '../../../support/test_l10n.dart';

void main() {
  late Dependencies dependencies;
  late BuildContext home;
  late FakeFileIntake intake;

  Future<Uint8List> pngOf(WidgetTester tester, int width, int height) async =>
      (await tester.runAsync(() async {
        final recorder = ui.PictureRecorder();
        ui.Canvas(recorder).drawColor(const Color(0xFF00FF00), BlendMode.src);
        final image = await recorder.endRecording().toImage(width, height);
        final data = await image.toByteData(format: ui.ImageByteFormat.png);
        image.dispose();
        return data!.buffer.asUint8List();
      }))!;

  Future<void> pump(WidgetTester tester) async {
    TestL10n.speakRussian(tester);
    tester.view
      ..physicalSize = const Size(400, 800)
      ..devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    dependencies = (await tester.runAsync(createTestDependencies))!;
    addTearDown(dependencies.dispose);
    intake = FakeFileIntake();
    await tester.pumpWidget(
      MaterialApp(
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        builder: (context, child) =>
            AppChrome(dependencies: dependencies.chrome, child: child!),
        home: Builder(
          builder: (context) {
            home = context;
            return const SizedBox.expand();
          },
        ),
      ),
    );
  }

  Future<void> rest(WidgetTester tester) async {
    for (var i = 0; i < 20; i++) {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 2)),
      );
      await tester.pump(const Duration(milliseconds: 50));
    }
  }

  EditContentRequest request(
    EditContentKind kind, {
    void Function(int length)? onPhoto,
    Rect? anchor,
  }) => EditContentRequest(
    anchor: anchor,
    context: home,
    kind: kind,
    addPhoto: (bytes, {extension = 'png'}) {
      onPhoto?.call(bytes.length);
      return RecipeAssetId('photo.png');
    },
  );

  EditorContent content() => EditorContent(
    dependencies: dependencies.editor,
    surfaces: EditorSurfaces$Screen(dependencies.editor),
    intake: intake,
  );

  PanelShellController shell(WidgetTester tester) =>
      tester.widget<PanelShell>(find.byType(PanelShell)).controller;

  for (final (kind, first) in [
    (EditContentKind.sticker, MediaPanelPages.stickersId),
    (EditContentKind.emoji, EmojiPanelPage.id),
  ]) {
    testWidgets('asked for ${kind.name}, the sheet opens on them in the '
        "chrome's text; the chat's panel keeps its own page", (tester) async {
      await pump(tester);
      await dependencies.panel.emoji.preferences.setSelectedPageId('gif');
      final picked = content().pick(request(kind));
      await rest(tester);

      expect(shell(tester).selectedPageId.value, first);
      expectChromeText(tester, within: find.byType(EditorContentSheet));

      shell(tester).selectPage(
        first == EmojiPanelPage.id
            ? MediaPanelPages.stickersId
            : EmojiPanelPage.id,
      );
      await rest(tester);
      expect(dependencies.panel.emoji.preferences.selectedPageId, 'gif');

      Navigator.of(home).pop();
      await rest(tester);
      expect(await picked, isNull);
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets('a burst of picks lays one, by its key', (tester) async {
    await pump(tester);
    EntityPick? picked;
    var answers = 0;
    content().pick(request(EditContentKind.emoji)).then((pick) {
      picked = pick;
      answers++;
    }).ignore();
    await rest(tester);
    final key = AnimatedEmojiPack.descriptors.first.key;
    final host = tester.widget<EmojiPage>(find.byType(EmojiPage)).host;

    for (var i = 0; i < 4; i++) {
      host.pick(key, kind: SemanticKind.customEmoji);
    }
    await rest(tester);

    expect(answers, 1);
    expect(find.byType(EditorContentSheet), findsNothing);
    expect(home.mounted, isTrue, reason: 'nothing under the sheet was popped');
    final pick = picked! as EntityPick$Host;
    expect(pick.content, HostContentKey(key.encoded));
    expect(pick.hint, HostContentHint.emoji);
    expect(pick.animated, isTrue);
  });

  testWidgets('an emoji, a sticker of the packs and a key nobody knows, as '
      'they are drawn into the picture', (tester) async {
    await pump(tester);
    final bridge = content();
    Future<ui.Image?> drawn(String key) async {
      final picture = bridge.picture(HostContentKey(key), 64);
      ui.Image? image;
      var isDone = false;
      picture.then((value) {
        image = (value as HostPicture$Still?)?.image;
        isDone = true;
      }).ignore();
      for (var i = 0; !isDone && i < 400; i++) {
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 2)),
        );
        await tester.pump(const Duration(milliseconds: 100));
      }
      expect(isDone, isTrue);
      return image;
    }

    final emoji = await drawn(const ContentKey.unicode('😀').encoded);
    expect((emoji!.width, emoji.height), (64, 64));
    emoji.dispose();
    expect(await drawn('no key of ours'), isNull);
    expect(await drawn(const ContentKey.document('gone').encoded), isNull);
  });

  testWidgets('a photo that cannot be read is told over the editor and '
      'another is asked for', (tester) async {
    await pump(tester);
    final root = Directory.systemTemp.createTempSync('editor_content_');
    addTearDown(() => root.deleteSync(recursive: true));
    final broken = File('${root.path}/broken.jpg')..writeAsStringSync('no');
    final good = File('${root.path}/good.png');
    good.writeAsBytesSync(await pngOf(tester, 30, 20));
    IntakeFile file(File file) => IntakeFile(
      source: IntakeSource.path(file.path),
      name: 'photo',
      size: file.lengthSync(),
    );
    intake
      ..enqueuePick([file(broken)])
      ..enqueuePick([file(good)]);
    EntityPick? picked;
    int? added;
    content()
        .pick(
          request(EditContentKind.photo, onPhoto: (length) => added = length),
        )
        .then((pick) => picked = pick)
        .ignore();
    await rest(tester);

    expect(find.text('Не удалось открыть фото'), findsOneWidget);
    expectChromeText(tester);
    await tester.tap(find.text('Выбрать другое'));
    await rest(tester);

    expect(added, good.lengthSync());
    expect(picked!.size.width, 30);
    expect(picked!.size.height, 20);
  });

  group("beside a desktop's button", () {
    const button = Rect.fromLTWH(180, 700, 40, 40);
    final popup = find.byType(EditorContentPopup);

    for (final (kind, first) in [
      (EditContentKind.sticker, MediaPanelPages.stickersId),
      (EditContentKind.emoji, EmojiPanelPage.id),
    ]) {
      testWidgets('asked for ${kind.name}, the pages float over it; Escape '
          'closes them', (tester) async {
        await pump(tester);
        final picked = content().pick(request(kind, anchor: button));
        await rest(tester);

        expect(find.byType(EditorContentSheet), findsNothing);
        expect(shell(tester).selectedPageId.value, first);
        expectChromeText(tester, within: popup);
        expect(
          tester.getRect(find.byType(PanelShell)),
          const Rect.fromLTWH(27.5, 412, 345, 278),
        );

        await tester.sendKeyEvent(LogicalKeyboardKey.escape);
        await rest(tester);
        expect(popup, findsNothing);
        expect(await picked, isNull);
        expect(home.mounted, isTrue);
        expect(tester.takeException(), isNull);
      }, variant: TargetPlatformVariant.desktop());
    }

    testWidgets(
      'a press beside it closes it and presses nothing',
      (tester) async {
        await pump(tester);
        final picked = content().pick(
          request(EditContentKind.sticker, anchor: button),
        );
        await rest(tester);
        await tester.tapAt(button.center);
        await rest(tester);
        expect(popup, findsNothing);
        expect(await picked, isNull);
      },
      variant: TargetPlatformVariant.only(TargetPlatform.macOS),
    );

    testWidgets(
      'a burst of picks lays one, at once',
      (tester) async {
        await pump(tester);
        final answers = <EntityPick?>[];
        content()
            .pick(request(EditContentKind.emoji, anchor: button))
            .then(answers.add)
            .ignore();
        await rest(tester);
        final key = AnimatedEmojiPack.descriptors.first.key;
        final host = tester.widget<EmojiPage>(find.byType(EmojiPage)).host;
        for (var i = 0; i < 4; i++) {
          host.pick(key, kind: SemanticKind.customEmoji);
        }
        await tester.pump();
        expect(
          [for (final pick in answers) (pick! as EntityPick$Host).content],
          [HostContentKey(key.encoded)],
        );
        await rest(tester);
        expect(popup, findsNothing);
        expect(answers, hasLength(1));
        expect(tester.takeException(), isNull);
      },
      variant: TargetPlatformVariant.only(TargetPlatform.macOS),
    );

    testWidgets(
      'a burst of taps opens one, and the next tap opens another',
      (tester) async {
        await pump(tester);
        final answers = <EntityPick?>[];
        final bridge = content();
        void tap() => bridge
            .pick(request(EditContentKind.sticker, anchor: button))
            .then(answers.add)
            .ignore();
        for (var i = 0; i < 4; i++) {
          tap();
        }
        await rest(tester);
        expect(popup, findsOneWidget);
        expect(answers, [null, null, null]);

        await tester.sendKeyEvent(LogicalKeyboardKey.escape);
        await rest(tester);
        expect(popup, findsNothing);
        expect(answers, hasLength(4));

        tap();
        await rest(tester);
        expect(popup, findsOneWidget);
        await tester.sendKeyEvent(LogicalKeyboardKey.escape);
        await rest(tester);
        expect(tester.takeException(), isNull);
      },
      variant: TargetPlatformVariant.only(TargetPlatform.macOS),
    );

    testWidgets('a phone keeps the sheet', (tester) async {
      await pump(tester);
      content().pick(request(EditContentKind.sticker, anchor: button)).ignore();
      await rest(tester);
      expect(popup, findsNothing);
      expect(find.byType(EditorContentSheet), findsOneWidget);
      Navigator.of(home).pop();
      await rest(tester);
    }, variant: TargetPlatformVariant.mobile());
  });

  testWidgets('a paste gives the first picture of the clipboard, as data or as '
      'a file, and nothing where it holds none', (tester) async {
    await pump(tester);
    final root = Directory.systemTemp.createTempSync('editor_paste_');
    addTearDown(() => root.deleteSync(recursive: true));
    final file = File('${root.path}/a.png')
      ..writeAsBytesSync(await pngOf(tester, 30, 20));
    final notes = File('${root.path}/a.txt')..writeAsStringSync('no');
    final clipboard = dependencies.clipboard as FakeRichClipboard;
    Future<EntityPick?> paste() => tester.runAsync<EntityPick?>(
      () => content().paste(
        EditPasteRequest(
          context: home,
          addPhoto: (bytes, {extension = 'png'}) => RecipeAssetId('photo.png'),
        ),
      ),
    );

    clipboard.putMedia([
      PastedMedia.file(notes.path),
      PastedMedia.file(file.path),
    ]);
    expect((await paste())!.size, SourceSize(30, 20));
    clipboard.putMedia([
      PastedMedia.bytes(await pngOf(tester, 8, 4), mimeType: 'image/png'),
    ]);
    expect((await paste())!.size, SourceSize(8, 4));
    clipboard.putPlainText('words');
    expect(await paste(), isNull);
  });
}
