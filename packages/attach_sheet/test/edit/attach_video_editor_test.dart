/// The attach editor on videos: what was changed on the page is on the item,
/// whatever ends the visit, and the item says what will be sent.
///
/// **Seam:** `AttachEditor` over a selection, with scripted players and real
/// files in a temporary directory.
library;

import 'dart:async';
import 'dart:typed_data';

import 'package:attach_model/attach_model.dart';
import 'package:attach_sheet/attach_sheet.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mpx_core/mpx_core.dart';
import 'package:mpx_core/testing.dart';
import 'package:mpx_editor/mpx_editor.dart';
import 'package:mpx_library/mpx_library.dart';
import 'package:mpx_library/testing.dart';
import 'package:mpx_ui/mpx_ui.dart';

import 'attach_edit_driver.dart';

const Duration _s = Duration(seconds: 1);
final _video = FakeMediaLibrary.assetAt(3);
final _next = FakeMediaLibrary.assetAt(7);
final AttachItem _item = AttachPickerSelection.itemOf(_video);

/// What was changed, and what the item says of it.
enum _Change {
  trim,
  mute,
  quality;

  void make(VideoEditController tools) => switch (this) {
    trim => tools.moveHandle(VideoHandle.end, _s * 8),
    mute => tools.toggleMute(),
    quality => tools.selectStep(CompressionPreset.side854),
  };

  void isOn(AttachItem item) {
    expect(item.isEdited, isTrue);
    final derived = item.derived!;
    final recipe = AttachEditResults.resultOf(item)!.recipe;
    switch (this) {
      case trim:
        expect(derived.duration, _s * 8);
        expect(recipe.video!.trim!.end, _s * 8);
        expect(item.effectiveKind, AttachKind.video);
      case mute:
        expect(derived.muted, isTrue);
        expect(item.effectiveKind, AttachKind.animation);
      case quality:
        expect(derived.dimensions?.width, 854);
        expect(recipe.isEmpty, isTrue);
        expect(derived.duration, _s * 20);
    }
    expect(derived.localKey, isNull, reason: 'there is no file of it yet');
    expect(derived.byteSize, isPositive);
  }
}

/// What ends the visit.
enum _End { send, next, page }

void main() {
  for (final change in _Change.values) {
    for (final end in _End.values) {
      testWidgets('${change.name} just before ${end.name} is on the item, and '
          'everything is given back', (tester) async {
        final d = await AttachEditDriver.create(tester);
        d.selection.toggle(_item);
        final editor = d.editor(video: d.videos());
        change.make(await d.showVideo(editor, _video));
        switch (end) {
          case _End.send:
            break;
          case _End.next:
            editor.picker.show(_next, policy: EditPolicy.$Android);
          case _End.page:
            editor.picker.closeDesk();
        }
        expect(editor.isBusy, isTrue);

        bool? finished;
        unawaited(editor.settled.then((value) => finished = value));
        await d.until(() => finished != null);

        expect(finished, isTrue);
        expect(editor.isBusy, isFalse);
        change.isOn(d.selection.items.single);
        editor.picker.closeDesk();
        await d.until(() => d.library.lent == 0);
        expect(d.selection.items.single.source, _item.source);
      });
    }
  }

  testWidgets('a video only looked at stays as it was picked', (tester) async {
    final d = await AttachEditDriver.create(tester);
    d.selection.toggle(_item);
    final editor = d.editor(video: d.videos());
    await d.showVideo(editor, _video);
    expect(editor.isBusy, isFalse);
    editor.picker.closeDesk();
    await d.until(() => d.library.lent == 0);
    expect(d.selection.items.single, _item);
  });

  testWidgets('a change that cannot be saved holds the send back; once the '
      'page is gone the loss is told', (tester) async {
    final d = await AttachEditDriver.create(tester);
    d.selection.toggle(_item);
    var told = 0;
    final editor = d.editor(video: d.videos())..onUnfinished = () => told++;
    await d.showVideo(editor, _video);
    // What is drawn is a file, and there is no room for it.
    d.encoder.inner.failure = const PixelEncodeFailed('disk');
    editor.picker.desk.value!.session!.crop.turn();

    bool? finished;
    unawaited(editor.settled.then((value) => finished = value));
    await d.until(() => finished != null);
    expect(finished, isFalse);
    expect(told, 0, reason: 'the page is there and says it');

    editor.picker.closeDesk();
    await d.until(() => told == 1);
    expect(d.selection.items.single.isEdited, isFalse);
    await tester.pump(_s * 4);
  });

  testWidgets('a cover is the picture of the item and its cover', (
    tester,
  ) async {
    final d = await AttachEditDriver.create(tester);
    d.selection.toggle(_item);
    final editor = d.editor(video: d.videos());
    final tools = await d.showVideo(editor, _video);
    tools.toggleMute();
    await d.until(() => d.selection.items.single.isEdited);
    final derived = d.selection.items.single.derived!;
    expect(derived.coverKey, isNull, reason: 'none was chosen');
    expect(
      d.names,
      contains(AttachEditResults.fileOf(derived.thumbnailKey)!.value),
    );
  });

  testWidgets('a restored draft opens its video as it was left', (
    tester,
  ) async {
    final d = await AttachEditDriver.create(tester);
    d.selection.toggle(_item);
    final first = d.editor(video: d.videos());
    final tools = await d.showVideo(first, _video);
    tools
      ..moveHandle(VideoHandle.end, _s * 8)
      ..selectStep(CompressionPreset.side854);
    await d.until(() => d.selection.items.single.isEdited);
    final kept = d.selection.items;
    d.sent = kept.single.edits!.files.toSet();
    await d.real(first.dispose);

    d.selection = AttachSelection(
      policy: const AttachPolicy.android(),
      limits: const AttachLimits(),
    )..restoreDraft(AttachDraft(items: kept));
    final editor = d.editor(video: d.videos());
    await d.showVideo(editor, _video);
    final session = editor.picker.desk.value!.session!;
    expect(session.recipe.value!.video!.trim!.end, _s * 8);
    expect(session.video!.chosenStep, CompressionPreset.side854);
    expect(editor.isBusy, isFalse);
    // Sought to where it was left, it reads that frame after a rest.
    await tester.pump(_s);
  });

  group('a chosen quality is shown over the original', () {
    testWidgets('from the file of the item, on the same players, and given '
        'back with the page', (tester) async {
      final d = await AttachEditDriver.create(tester);
      final excerpts = FakeVideoExcerpts();
      d.selection.toggle(_item);
      final editor = d.editor(video: d.videos(excerpts: excerpts));
      (await d.showVideo(editor, _video))
        ..openQuality()
        ..selectStep(CompressionPreset.side854);
      await d.until(() => excerpts.made.isNotEmpty);
      final excerpt = excerpts.last;
      expect(excerpt.source, d.picture);
      expect(excerpt.edits.settings.videoStep, CompressionPreset.side854);

      excerpt.complete();
      await d.until(() => d.backend.created.length == 2);

      editor.picker.closeDesk();
      await d.until(() => d.library.lent == 0 && excerpts.held.isEmpty);
    });

    testWidgets('and where nothing makes it, only chosen', (tester) async {
      final d = await AttachEditDriver.create(tester);
      d.selection.toggle(_item);
      final editor = d.editor(video: d.videos());
      (await d.showVideo(editor, _video))
        ..openQuality()
        ..selectStep(CompressionPreset.side854);
      await tester.pump(_s * 4);
      expect(d.backend.created, hasLength(1));
    });

    test('its file is found by the players before any other source', () {
      final sources = AttachVideoFiles().route(
        (_) => fail('Nothing else knows it.'),
      );
      expect(
        sources(ExcerptPlayerSources.keyOf('/excerpts/0.mp4')),
        ExcerptPlayerSources.of(ExcerptPlayerSources.keyOf('/excerpts/0.mp4')),
      );
    });
  });

  testWidgets('what was made in a tool still open as the page goes is told '
      'once as lost', (tester) async {
    final d = await AttachEditDriver.create(tester);
    d.selection.toggle(_item);
    var told = 0;
    final editor = d.editor(video: d.videos())..onUnfinished = () => told++;
    await d.showVideo(editor, _video);
    await d.draw(editor, _video);
    editor.picker.closeDesk();
    await d.until(() => d.library.lent == 0);
    await tester.pump(_s * 4);
    expect(told, 1);
    expect(d.selection.items.single.isEdited, isFalse);
  });

  testWidgets("so is what was made in a photo's", (tester) async {
    final d = await AttachEditDriver.create(tester);
    final photo = FakeMediaLibrary.assetAt(1);
    d.selection.toggle(AttachPickerSelection.itemOf(photo));
    var told = 0;
    final editor = d.editor()..onUnfinished = () => told++;
    await d.draw(editor, photo);
    editor.picker.leave(d.page);
    await tester.pump(_s * 4);
    expect(told, 1);
    expect(d.selection.items.single.isEdited, isFalse);
  });

  testWidgets('a capture is held while its page is there', (tester) async {
    final d = await AttachEditDriver.create(tester);
    final key = MediaKey$Local('00000000-0000-4000-8000-000000000001');
    var held = 0;
    final editor = d.editor(
      video: d.videos(),
      capturedFile: (_) async {
        held++;
        return (path: d.picture, release: () async => held--);
      },
    );
    final asset = PickerCapture(
      key: key,
      kind: LibraryAssetKind.video,
      dimensions: const MediaDimensions(1920, 1080),
      duration: _s * 20,
    ).asset;
    d.selection.toggle(AttachPickerSelection.itemOf(asset));
    (await d.showVideo(editor, asset)).toggleMute();
    expect(held, 1);
    editor.picker.closeDesk();
    await d.until(() => held == 0);
    expect(d.probed, [d.picture]);
    expect(d.selection.length, 1);
    expect(d.selection.items.single.effectiveKind, AttachKind.animation);
  });

  group('a video picked as a file', () {
    const file = AttachItem(
      id: AttachItemId('file:1'),
      source: AttachSource.file('/clip.mov'),
      kind: AttachKind.video,
      facts: AttachFacts(duration: Duration(seconds: 20)),
    );

    testWidgets('can be opened only where videos are edited', (tester) async {
      final d = await AttachEditDriver.create(tester);
      expect(d.editor().canOpen(file), isFalse);
      expect(d.editor(video: d.videos()).canOpen(file), isTrue);
    });

    testWidgets('is edited in a route of its own', (tester) async {
      final d = await AttachEditDriver.create(tester);
      final item = AttachItem(
        id: file.id,
        source: AttachSource.file(d.picture),
        kind: file.kind,
        facts: file.facts,
      );
      d.selection.toggle(item);
      final editor = d.editor(video: d.videos());
      await tester.pumpWidget(
        Directionality(
          textDirection: TextDirection.ltr,
          child: MediaQuery(
            data: const MediaQueryData(size: Size(800, 600)),
            child: Navigator(
              onGenerateRoute: (_) => PageRouteBuilder<void>(
                pageBuilder: (_, _, _) =>
                    const SizedBox.expand(key: ValueKey('home')),
              ),
            ),
          ),
        ),
      );
      final open = editor.open(
        tester.element(find.byKey(const ValueKey('home'))),
        item,
      );
      await d.until(() => find.byType(EditSurface).evaluate().isNotEmpty);
      final surface = tester
          .widget<EditSurface>(find.byType(EditSurface))
          .controller;
      await d.until(() => surface.session.value is EditSessionState$Editing);
      expect(d.videoFiles.route((_) => const [])(AttachEditor.keyOf(item)), [
        isNotNull,
      ]);
      surface.session.video!.toggleMute();
      surface.done();
      await d.until(() => !editor.isBusy);
      await tester.pumpAndSettle();
      expect(await open, isTrue);
      expect(d.selection.items.single.effectiveKind, AttachKind.animation);
    });

    test('is found by the players while it is lent, any other as ever', () {
      final files = AttachVideoFiles();
      final sources = files.route((_) => const []);
      final key = AttachEditor.keyOf(file);
      expect(sources(key), isEmpty);
      final unlend = files.lend(key, '/clip.mov');
      expect(sources(key), hasLength(1));
      unlend();
      expect(sources(key), isEmpty);
    });
  });

  testWidgets('a chat whose limit narrows after the editor was made holds '
      'videos to the new one', (tester) async {
    final d = await AttachEditDriver.create(tester);
    final editor = d.editor(video: d.videos());
    d.selection.limits = const AttachLimits(fileSizeLimit: 1000);
    await d.showVideo(editor, _video);
    expect(editor.picker.desk.value!.refusal, isNotNull);
    await tester.pump(_s * 4);
  });

  group('what the item says of an edited video', () {
    DerivedOutput derivedOf(VideoPart part, {double uploadMargin = 1}) {
      const size = MediaDimensions(1920, 1080);
      final recipe = EditRecipe(
        source: const RecipeSource(size, duration: Duration(seconds: 60)),
        video: part,
      );
      return AttachEditResults.itemResultOf(
        EditResult(
          recipe: recipe,
          encoded: Uint8List.fromList(
            const EditRecipeBytesCodec().encode(recipe),
          ),
          settings: const ExportSettings(),
          stillFile: RecipeAssetId('still.jpg'),
          uploadMargin: uploadMargin,
        ),
        source: (
          byteSize: null,
          video: const SourceVideo(
            dimensions: size,
            duration: Duration(seconds: 60),
            codec: SourceCodec.hevc,
            videoBitrate: 8000000,
            frameRate: 25,
            hasAudio: true,
          ),
        ),
      ).derived;
    }

    test('is held to the limit with the margin its editor had', () {
      const part = VideoPart(muted: true);
      final bytes = derivedOf(part).byteSize!;
      expect(derivedOf(part, uploadMargin: 1.5).byteSize, (bytes * 1.5).ceil());
    });

    test('has the chosen cover, unless it goes as an animation', () {
      const cover = VideoCover.frame(Duration(seconds: 3));
      expect(derivedOf(const VideoPart(cover: cover)).coverKey, isNotNull);
      expect(
        derivedOf(const VideoPart(cover: cover, muted: true)).coverKey,
        isNull,
      );
    });
  });

  testWidgets('no cover is offered where the chat takes none', (tester) async {
    final d = await AttachEditDriver.create(tester);
    final without = d.editor(video: d.videos(allowsCover: false));
    final policy = without.picker.policy!(EditPolicy.$Android);
    expect(policy.turnedOff, contains(EditTool.cover));
  });
}
