/// The chat's stickers and emoji over a picture in the media editor.
///
/// **Seam:** [EditorContentSheet.show] and [EditorContent] over the app's
/// test dependencies, inside of the app's chrome.
library;

import 'dart:io';
import 'dart:ui' as ui;

import 'package:chat_scroll_view_example/src/app/app_chrome.dart';
import 'package:chat_scroll_view_example/src/feature/initialization/dependencies.dart';
import 'package:chat_scroll_view_example/src/features/chat/data/animated_emoji_pack.dart';
import 'package:chat_scroll_view_example/src/features/chat/edit/editor_content.dart';
import 'package:chat_scroll_view_example/src/features/chat/edit/editor_content_sheet.dart';
import 'package:chat_scroll_view_example/src/features/chat/input/emoji_panel_page.dart';
import 'package:chat_scroll_view_example/src/features/chat/input/media_panel_pages.dart';
import 'package:chrome_foundation/testing.dart';
import 'package:content_model/content_model.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mpx_core/mpx_core.dart'
    show HostContentHint, HostContentKey, RecipeAssetId;
import 'package:mpx_editor/mpx_editor.dart';
import 'package:mpx_library/mpx_library.dart';
import 'package:mpx_library/testing.dart';
import 'package:panel_pages/panel_pages.dart' show EmojiPage;
import 'package:panel_shell/panel_shell.dart';

import '../../../support/test_dependencies.dart';

void main() {
  late Dependencies dependencies;
  late BuildContext home;
  late FakeFileIntake intake;

  Future<void> pump(WidgetTester tester) async {
    tester.view
      ..physicalSize = const Size(400, 800)
      ..devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    dependencies = (await tester.runAsync(createTestDependencies))!;
    addTearDown(dependencies.dispose);
    intake = FakeFileIntake();
    await tester.pumpWidget(
      MaterialApp(
        builder: (context, child) =>
            AppChrome(dependencies: dependencies, child: child!),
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
  }) => EditContentRequest(
    context: home,
    kind: kind,
    addPhoto: (bytes, {extension = 'png'}) {
      onPhoto?.call(bytes.length);
      return RecipeAssetId('photo.png');
    },
  );

  EditorContent content() =>
      EditorContent(dependencies: dependencies, intake: intake);

  PanelShellController shell(WidgetTester tester) =>
      tester.widget<PanelShell>(find.byType(PanelShell)).controller;

  for (final (kind, first) in [
    (EditContentKind.sticker, MediaPanelPages.stickersId),
    (EditContentKind.emoji, EmojiPanelPage.id),
  ]) {
    testWidgets('asked for ${kind.name}, the sheet opens on them in the '
        "chrome's text; the chat's panel keeps its own page", (tester) async {
      await pump(tester);
      await dependencies.preferences.setSelectedPageId('gif');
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
      expect(dependencies.preferences.selectedPageId, 'gif');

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
    await tester.runAsync(() async {
      final recorder = ui.PictureRecorder();
      ui.Canvas(recorder).drawColor(const Color(0xFF00FF00), BlendMode.src);
      final image = await recorder.endRecording().toImage(30, 20);
      final data = await image.toByteData(format: ui.ImageByteFormat.png);
      image.dispose();
      good.writeAsBytesSync(data!.buffer.asUint8List());
    });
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
}
