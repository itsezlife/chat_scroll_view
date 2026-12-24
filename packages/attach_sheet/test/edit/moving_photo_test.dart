/// A photo with something moving over it: an animation in every rule of the
/// chat, made into a video from its edit's own files.
///
/// **Seam:** [AttachEditor] and [AttachPreparation] over real files, with a
/// scripted transcoder.
library;

import 'dart:convert';
import 'dart:io';

import 'package:attach_model/attach_model.dart' hide EditFiles;
import 'package:attach_model/testing.dart';
import 'package:attach_sheet/attach_sheet.dart';
import 'package:content_model/content_model.dart';
import 'package:content_model/testing.dart';
import 'package:flutter/widgets.dart' hide RichText;
import 'package:flutter_test/flutter_test.dart';
import 'package:mpx_capture/mpx_capture.dart';
import 'package:mpx_capture/testing.dart';
import 'package:mpx_core/mpx_core.dart';
import 'package:mpx_editor/mpx_editor.dart' show EditFiles, MotionLoss;
import 'package:mpx_editor/testing.dart';
import 'package:mpx_library/testing.dart';

import 'attach_edit_driver.dart';

final _photo = FakeMediaLibrary.assetAt(0);

void main() {
  late AttachEditDriver d;
  late FakeMovingContent content;
  late FakeTranscoder transcoder;

  AttachEditor editor({bool video = true}) => d.editor(
    video: video ? d.videos() : null,
    entityPicture: (_, _) async => content.picture(),
  );

  Future<void> start(WidgetTester tester) async {
    d = await AttachEditDriver.create(tester);
    content = FakeMovingContent();
    transcoder = FakeTranscoder(steps: 2);
  }

  Future<AttachItem> moving(WidgetTester tester) async {
    await start(tester);
    await d.move(editor(), _photo);
    return d.selection.items.single;
  }

  AttachPreparation preparation({String edits = 'edits'}) {
    final output = Directory('${d.root.path}/out')..createSync();
    return AttachPreparation.withPreparer(
      MediaPreparer(
        codec: FakePreparationCodec(),
        transcoder: transcoder,
        outputDirectory: output.path,
      ),
      PreparationPolicy.forPlatform(TargetPlatform.android),
      library: d.library,
      edits: EditFiles.directory('${d.root.path}/$edits'),
    );
  }

  Future<PreparedMedia> run(
    AttachItem item, {
    SendOptions options = const SendOptions(),
    String edits = 'edits',
  }) {
    // As the job's input comes back after a restart.
    const codec = PreparationInputCodec();
    final input = codec.decode(
      jsonDecode(jsonEncode(codec.encode(preparation().inputOf(item)!)))
          as Map<String, Object?>,
    );
    return AttachMediaPreparation(
      () => preparation(edits: edits),
    ).prepare(input, AttachPreparation.intentOf(item, options)).result;
  }

  Future<String> codeOf(AttachItem item) => d.real(() async {
    try {
      await run(item);
    } on PreparationFailed catch (error) {
      return error.code;
    }
    return 'prepared';
  });

  testWidgets('is a muted animation of the selection, and names every file of '
      'its loops', (tester) async {
    final item = await moving(tester);

    expect(item.kind, AttachKind.photo);
    expect(item.effectiveKind, AttachKind.animation);
    expect(AttachEditResults.isMadeAsVideo(item), isTrue);
    final derived = item.derived!;
    expect((derived.muted, derived.animated), (true, true));
    expect(derived.duration, content.duration);
    expect(derived.localKey, isNull);
    final still = AttachEditResults.fileOf(derived.thumbnailKey)!;
    expect(d.names, contains(still.value));
    expect({for (final file in item.edits!.files) file.name}, d.names);
    await d.until(() => content.open == 0);
  });

  testWidgets('goes alone, never in an album with photos', (tester) async {
    final item = await moving(tester);
    final plan = planSend(
      SendRequest(
        items: [AttachItems.photo('a'), item, AttachItems.photo('b')],
        caption: RichText.empty,
      ),
      const AttachPolicy.android(),
      const AttachLimits(),
    );
    expect((plan as SendPlan$Ready).sends, hasLength(3));
  });

  for (final options in const [
    SendOptions(),
    SendOptions(highQuality: true),
    SendOptions(asFiles: true),
  ]) {
    testWidgets('goes as a video, its original not needed: $options', (
      tester,
    ) async {
      final item = await moving(tester);
      d.library.fails = true;

      final media = await d.real(() => run(item, options: options));

      expect(media.kind, PreparedKind.video);
      expect(media.isOriginal, isFalse);
      final edits = transcoder.requests.single.edits!;
      expect(edits.motion!.picture, isNotNull);
      expect(
        edits.files.map((path) => path.split('/').last).toSet(),
        everyElement(isIn(d.names)),
      );
    });
  }

  testWidgets('goes under its name as an MP4', (tester) async {
    final item = await moving(tester);
    final named = AttachItem(
      id: item.id,
      source: item.source,
      kind: item.kind,
      facts: const AttachFacts(name: 'a.JPG'),
      edits: item.edits,
      derived: item.derived,
    );
    expect(AttachPreparation.fileNameOf(named), 'a.mp4');
  });

  testWidgets('its files are read where they are now', (tester) async {
    final item = await moving(tester);
    Directory('${d.root.path}/edits').renameSync('${d.root.path}/moved');
    await d.real(() => run(item, edits: 'moved'));
    expect(
      transcoder.requests.single.edits!.files,
      everyElement(startsWith('${d.root.path}/moved/')),
    );
  });

  testWidgets('without the file of what moves it is not sent as it was', (
    tester,
  ) async {
    final item = await moving(tester);
    final motion = const EditMotionCodec().decode(
      jsonDecode(utf8.decode(item.edits!.motion!)) as Map<String, Object?>,
    );
    File(
      '${d.root.path}/edits/${motion.overlays.first.loop.value}',
    ).deleteSync();
    expect(await codeOf(item), PreparationFailed.missingFile);
    expect(transcoder.requests, isEmpty);
  });

  testWidgets('with a motion that cannot be read it is not sent as it was', (
    tester,
  ) async {
    final item = await moving(tester);
    final edits = item.edits!;
    for (final motion in [
      null,
      const [1, 2, 3],
    ]) {
      final damaged = item.copyWith(
        edits: ItemEdits(
          recipe: edits.recipe,
          settings: edits.settings,
          files: edits.files,
          motion: motion,
        ),
      );
      expect(await codeOf(damaged), PreparationFailed.unsupportedEdits);
    }
    expect(transcoder.requests, isEmpty);
  });

  testWidgets('a restored draft keeps what moves, and a drawing after it is '
      'over the same photo', (tester) async {
    final item = await moving(tester);
    final store = AttachDraftStore(FakeKeyValueStore(), files: d.files.drafts);
    await d.real(() => store.write('chat', d.selection.draft));
    final restored = (await d.real(() => store.read('chat')))!.items.single;
    expect(restored, item);

    d.sent = item.edits!.files.toSet();
    d.selection = AttachSelection(
      policy: const AttachPolicy.android(),
      limits: const AttachLimits(),
    )..toggle(restored);
    await d.edit(editor(), _photo);
    final again = d.selection.items.single;
    expect(again.effectiveKind, AttachKind.animation);
    expect(again.edits!.motion, isNotNull);
    expect(again.edits!.recipe, isNot(item.edits!.recipe));
  });

  testWidgets('sent, its loops are kept with it and go with it', (
    tester,
  ) async {
    await start(tester);
    final made = editor();
    await d.move(made, _photo);
    final item = d.selection.items.single;
    d.sent = item.edits!.files.toSet();
    await d.real(made.dispose);
    final sent = AttachSentEdits(
      storage: FakeKeyValueStore(),
      files: d.files,
      encoder: d.encoder,
    );
    await d.real(() => sent.keep(item));
    expect(await d.real(() => sent.filesOf(d.sent)), d.sent);
    expect({for (final file in d.sent) file.name}, d.names);

    final files = d.sent;
    d.sent = const {};
    await d.real(() => sent.drop(files));
    expect(d.names, isEmpty);
  });

  testWidgets('dropped, every file of it goes', (tester) async {
    await start(tester);
    final made = editor();
    await d.move(made, _photo);
    expect(d.names, isNotEmpty);
    made.drop(d.selection.items.single);
    await d.until(() => d.names.isEmpty);
  });

  group('stands still', () {
    final refusals = <String, (bool, AttachLimits)>{
      'where no video can be made': (false, const AttachLimits()),
      'where the selection takes no animations': (
        true,
        const AttachLimits(allowedKinds: {AttachKind.photo, AttachKind.video}),
      ),
    };
    for (final MapEntry(key: name, value: (video, limits))
        in refusals.entries) {
      testWidgets('$name, and the loss is told', (tester) async {
        await start(tester);
        d.selection = AttachSelection(
          policy: const AttachPolicy.android(),
          limits: limits,
        );
        final file = AttachItem(
          id: const AttachItemId('file:1'),
          source: AttachSource.file(d.picture),
          kind: AttachKind.photo,
          facts: const AttachFacts(name: 'a.png', mimeType: 'image/png'),
        );
        d.selection.toggle(file);
        final told = <MotionLoss>[];
        final made = editor(video: video)..onMotionLost = told.add;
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
        final open = made.open(
          tester.element(find.byKey(const ValueKey('home'))),
          file,
        );
        await d.editInRoute(made, change: AttachEditDriver.addMoving);

        expect(await open, isTrue);
        expect(told, [MotionLoss.still]);
        final item = d.selection.items.single;
        expect(item.effectiveKind, AttachKind.photo);
        expect(item.edits!.motion, isNull);
        await tester.pumpAndSettle(const Duration(seconds: 5));
      });
    }
  });
}
