/// An edited video through its preparation: read from where it was picked,
/// with the edits, whatever the entry; never as it was picked.
///
/// **Seam:** `AttachMediaPreparation` over `AttachPreparation.withPreparer`
/// with a scripted transcoder, a fake library and files on disk.
library;

import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:attach_model/attach_model.dart' hide EditFiles;
import 'package:attach_model/testing.dart';
import 'package:attach_sheet/attach_sheet.dart';
import 'package:content_model/content_model.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mpx_capture/mpx_capture.dart';
import 'package:mpx_capture/testing.dart';
import 'package:mpx_core/mpx_core.dart';
import 'package:mpx_editor/mpx_editor.dart' show EditFiles;
import 'package:mpx_library/testing.dart';
import 'package:mpx_ui/mpx_ui.dart' show EditedKeys;

const _video = SourceVideo(
  dimensions: MediaDimensions(1920, 1080),
  duration: Duration(seconds: 20),
  codec: SourceCodec.h264,
  videoBitrate: 8000000,
  frameRate: 30,
);

/// Every path is the same video: a lease's path is not known before it.
final class _AnyVideo implements Transcoder {
  _AnyVideo({Duration stepDelay = Duration.zero})
    : fake = FakeTranscoder(steps: 5, stepDelay: stepDelay);

  final FakeTranscoder fake;

  /// Whether the source of each request was there as it was read.
  final List<bool> sourceWasThere = [];

  @override
  Future<SourceVideo> probe(String path) async => _video;

  @override
  CaptureJob compress(TranscodeRequest request) {
    fake.sources[request.sourcePath] = _video;
    final job = fake.compress(request);
    unawaited(
      job.output.then(
        (_) => sourceWasThere.add(File(request.sourcePath).existsSync()),
        onError: (_) {},
      ),
    );
    return job;
  }
}

void main() {
  late Directory root;
  late Directory output;
  late FakeMediaLibrary library;
  late _AnyVideo transcoder;
  final captured = MediaKey.local('00000000-0000-4000-8000-000000000009');
  var captureLeases = 0;

  setUp(() {
    root = Directory.systemTemp.createTempSync('attach_edited_video_');
    output = Directory('${root.path}/out')..createSync();
    Directory('${root.path}/edits').createSync();
    library = FakeMediaLibrary(assets: 4);
    transcoder = _AnyVideo();
    captureLeases = 0;
    for (final name in ['picked.mov', 'shot.mp4', 'edits/over.png']) {
      File('${root.path}/$name').writeAsStringSync(name);
    }
  });

  tearDown(() async {
    await library.dispose();
    root.deleteSync(recursive: true);
  });

  final trim = VideoTrim(
    const Duration(seconds: 2),
    const Duration(seconds: 8),
  );

  ItemEdits editsOf({bool drawn = false, bool empty = false, List<int>? raw}) {
    final source = RecipeSource(_video.dimensions, duration: _video.duration);
    final recipe = empty
        ? EditRecipe(source: source)
        : EditRecipe(
            source: source,
            video: VideoPart(trim: trim),
          );
    return ItemEdits(
      recipe: raw ?? const EditRecipeBytesCodec().encode(recipe),
      settings: utf8.encode(
        jsonEncode(
          const ExportSettingsCodec().encode(
            const ExportSettings(videoStep: CompressionPreset.side854),
          ),
        ),
      ),
      files: [if (drawn) EditFile('over.png')],
      overlay: drawn ? EditFile('over.png') : null,
    );
  }

  AttachItem itemOf(AttachSource source, ItemEdits edits) => AttachItem(
    id: const AttachItemId('v'),
    source: source,
    kind: AttachKind.video,
    facts: const AttachFacts(name: 'clip.MOV'),
    edits: edits,
    derived: const DerivedOutput(),
  );

  final sources = {
    'the library': () =>
        AttachItems.video(FakeMediaLibrary.assetAt(3).id.value).source,
    'the camera': () => AttachSource.captured(captured.encoded),
    'a picked file': () => AttachSource.file('${root.path}/picked.mov'),
  };

  AttachPreparation attach({String edits = 'edits'}) {
    final prepared = AttachPreparation.withPreparer(
      MediaPreparer(
        codec: FakePreparationCodec(
          videos: {'${output.path}/any': _video.dimensions},
        ),
        transcoder: transcoder,
        outputDirectory: output.path,
      ),
      PreparationPolicy.forPlatform(TargetPlatform.android),
      library: library,
      edits: EditFiles.directory('${root.path}/$edits'),
    );
    return AttachPreparation.started(
      start: prepared.start,
      startRendered: prepared.startRendered,
      library: library,
      editedFile: prepared.editedFile,
      outputDirectory: output.path,
      capturedFile: (key) async {
        if (key != captured) return null;
        captureLeases++;
        return (
          path: '${root.path}/shot.mp4',
          release: () async => captureLeases--,
        );
      },
    );
  }

  // As the job's input comes back after a restart.
  PreparationInput stored(PreparationInput input) =>
      const PreparationInputCodec().decode(
        jsonDecode(jsonEncode(const PreparationInputCodec().encode(input)))
            as Map<String, Object?>,
      );

  Future<PreparedMedia> run(
    AttachItem item, {
    SendOptions options = const SendOptions(),
    String edits = 'edits',
  }) => AttachMediaPreparation(() => attach(edits: edits))
      .prepare(
        stored(attach().inputOf(item)!),
        AttachPreparation.intentOf(item, options),
      )
      .result;

  for (final MapEntry(key: from, value: source) in sources.entries) {
    group('from $from', () {
      for (final options in const [
        SendOptions(),
        SendOptions(highQuality: true),
        SendOptions(asFiles: true),
      ]) {
        test(
          'goes with its edits, its source held to the end: $options',
          () async {
            final media = await run(
              itemOf(source(), editsOf()),
              options: options,
            );

            final plan = transcoder.fake.plans.single;
            expect(plan.duration, trim.duration);
            expect(plan.compression.size.width, 854);
            expect(media.isOriginal, isFalse);
            expect(media.duration, trim.duration);
            expect(transcoder.sourceWasThere, [true]);
            expect((library.openLeases, captureLeases), (0, 0));
          },
        );
      }

      test('a chosen quality alone counts', () async {
        await run(itemOf(source(), editsOf(empty: true)));
        expect(transcoder.fake.plans.single.compression.size.width, 854);
      });

      test('a cancel stops it: no file left, its source let go', () async {
        transcoder = _AnyVideo(stepDelay: const Duration(milliseconds: 5));
        final item = itemOf(source(), editsOf());
        final handle = AttachMediaPreparation(
          attach,
        ).prepare(attach().inputOf(item)!, const PreparationIntent.video());
        final ended = expectLater(
          handle.result,
          throwsA(isA<PreparationCancelled>()),
        );
        final moving = Completer<void>();
        handle.progress.addListener(() {
          if (!moving.isCompleted) moving.complete();
        });
        await moving.future;
        expect(handle.progress.value, inExclusiveRange(0, 1));

        await handle.cancel();
        await ended;

        expect((library.openLeases, captureLeases), (0, 0));
        expect(output.listSync(), isEmpty);
      });
    });
  }

  test('its files are read where they are now, not where they were', () async {
    Directory('${root.path}/moved').createSync();
    File(
      '${root.path}/edits/over.png',
    ).renameSync('${root.path}/moved/over.png');
    final item = itemOf(
      AttachSource.file('${root.path}/picked.mov'),
      editsOf(drawn: true),
    );

    await run(item, edits: 'moved');

    final request = transcoder.fake.requests.single;
    expect(request.edits!.files, {'${root.path}/moved/over.png'});
  });

  test('the still of its edit is the picture of the message', () async {
    File('${root.path}/edits/still.jpg').writeAsStringSync('still');
    final item = itemOf(AttachSource.file('${root.path}/picked.mov'), editsOf())
        .copyWith(
          derived: DerivedOutput(
            thumbnailKey: EditedKeys.keyOf(RecipeAssetId('still.jpg')).encoded,
          ),
        );

    await run(item);

    final request = transcoder.fake.requests.single;
    final edits = request.edits!;
    expect(edits.pathOf(edits.still!), '${root.path}/edits/still.jpg');
  });

  group('is never sent as it was picked', () {
    AttachItem picked(ItemEdits edits) =>
        itemOf(AttachSource.file('${root.path}/picked.mov'), edits);

    Future<String> codeOf(Future<PreparedMedia> result) async {
      try {
        await result;
      } on PreparationFailed catch (error) {
        return error.code;
      }
      fail('It was prepared.');
    }

    test('when its edits cannot be read', () async {
      expect(
        await codeOf(run(picked(editsOf(raw: [1, 2, 3])))),
        PreparationFailed.unsupportedEdits,
      );
      expect(transcoder.fake.requests, isEmpty);
    });

    test('when a file of its edits is gone', () async {
      File('${root.path}/edits/over.png').deleteSync();
      expect(
        await codeOf(run(picked(editsOf(drawn: true)))),
        PreparationFailed.missingFile,
      );
      expect(transcoder.fake.requests, isEmpty);
    });
  });

  test(
    'a long one holds up no photo, and the next video waits for it',
    () async {
      final started = <String>[];
      final gates = <String, Completer<PreparedMedia>>{};
      final preparation = AttachMediaPreparation(
        () => AttachPreparation(
          concurrency: 1,
          prepare: (input, intent) {
            started.add(input.path);
            return (gates[input.path] = Completer()).future;
          },
        ),
      );
      AttachItem video(String name) =>
          itemOf(AttachSource.file(name), editsOf());
      PreparationHandle send(AttachItem item) => preparation.prepare(
        AttachPreparation(
          prepare: (_, _) => throw UnimplementedError(),
        ).inputOf(item)!,
        AttachPreparation.intentOf(item, const SendOptions()),
      );
      final first = send(video('/a.mov'));
      final second = send(video('/b.mov'));
      send(
        const AttachItem(
          id: AttachItemId('p'),
          source: AttachSource.file('/p.jpg'),
          kind: AttachKind.photo,
        ),
      );
      await pumpEventQueue();
      expect(started, unorderedEquals(['/a.mov', '/p.jpg']));

      // One that is stopped as it waits never starts.
      await second.cancel();
      gates['/a.mov']!.complete(
        const PreparedMedia(
          kind: PreparedKind.video,
          path: '/out.mp4',
          isOriginal: false,
          byteSize: 1,
        ),
      );
      await first.result;
      final third = send(video('/c.mov'));
      await pumpEventQueue();
      expect(started.last, '/c.mov');
      expect(started, isNot(contains('/b.mov')));
      expect(third.progress.value, 0);
    },
  );

  test('one whose asset is gone fails without asking for another file, which '
      'would go without the edits', () async {
    final item = itemOf(sources['the library']!(), editsOf());
    library.remove({FakeMediaLibrary.assetAt(3).id});
    await expectLater(
      run(item),
      throwsA(
        isA<PreparationFailed>().having((e) => e.code, 'code', 'unavailable'),
      ),
    );
  });

  test('goes under its name as an MP4', () {
    final item = itemOf(const AttachSource.file('/clip.MOV'), editsOf());
    expect(AttachPreparation.fileNameOf(item), 'clip.mp4');
    expect(AttachPreparation.fileNameOf(item.withoutEdits()), 'clip.MOV');
  });

  test('is left to its job when asked, the other items prepared', () async {
    final prepared = <String>[];
    final done =
        await AttachPreparation(
          prepare: (input, intent) async {
            prepared.add(input.path);
            return const PreparedMedia(
              kind: PreparedKind.photo,
              path: '/out.jpg',
              isOriginal: false,
              byteSize: 1,
            );
          },
        ).prepareAll(
          SendRequest(
            items: [
              itemOf(const AttachSource.file('/v.mov'), editsOf()),
              const AttachItem(
                id: AttachItemId('p'),
                source: AttachSource.file('/p.jpg'),
                kind: AttachKind.photo,
              ),
            ],
            caption: RichText.empty,
          ),
          leavesEditedVideos: true,
        );
    expect(prepared, ['/p.jpg']);
    expect(done.keys, [const AttachItemId('p')]);
  });
}
