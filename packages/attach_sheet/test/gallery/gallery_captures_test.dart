/// The camera's captures in one open: listed for the picker, selected
/// last, released when the sheet goes without sending them.
///
/// **Seams:** `GalleryCaptures` over an attach selection, a spy for the
/// cache's release; `AttachPickerSelection` reading capture keys.
library;

import 'dart:async';

import 'package:attach_model/attach_model.dart';
import 'package:attach_model/testing.dart';
import 'package:attach_sheet/attach_sheet.dart';
import 'package:attach_sheet/src/gallery/gallery_captures.dart';
import 'package:content_model/content_model.dart' show RichText;
import 'package:flutter_test/flutter_test.dart';
import 'package:mpx_capture/mpx_capture.dart';
import 'package:mpx_core/mpx_core.dart';
import 'package:mpx_library/mpx_library.dart';
import 'package:mpx_library/testing.dart';
import 'package:mpx_ui/mpx_ui.dart';

MediaKey$Local _key(int n) =>
    MediaKey$Local('00000000-0000-4000-8000-${n.toString().padLeft(12, '0')}');

CameraShot _shot(int n, {bool video = false, String? poster}) => CameraShot(
  isVideo: video,
  key: _key(n),
  output: CaptureOutput(
    path: '/gone/$n',
    size: 1000 + n,
    duration: video ? const Duration(seconds: 3) : Duration.zero,
    dimensions: const MediaDimensions(1080, 1920),
    headerRewritten: false,
    posterPath: poster,
  ),
);

void main() {
  late AttachSelection selection;
  late List<AttachInteraction> interactions;
  late List<MediaKey$Local> released;
  late GalleryCaptures captures;

  setUp(() {
    selection = AttachSelection(
      policy: const AttachPolicy.android(),
      limits: const AttachLimits(),
    );
    interactions = [];
    released = [];
    captures = GalleryCaptures(
      selection: selection,
      release: released.add,
      onRefused: interactions.add,
      now: () => DateTime(2026, 11, 21),
    );
  });

  tearDown(() => captures.dispose());

  test('a shot joins the list, in the order taken, with its facts', () {
    captures
      ..add(_shot(1))
      ..add(_shot(2, video: true));
    expect(captures.list.value.map((c) => c.key), [_key(1), _key(2)]);
    final video = captures.list.value.last;
    expect(video.kind, LibraryAssetKind.video);
    expect(video.duration, const Duration(seconds: 3));
    expect(video.dimensions, const MediaDimensions(1080, 1920));
    expect(video.byteSize, 1002);
    expect(video.created, DateTime(2026, 11, 21));
    expect(captures.list.value.first.duration, isNull);
  });

  test('the captures of a restored draft are listed in the order taken, keep '
      'their numbers, and one removed is told', () {
    final first = GalleryCaptures.itemOf(
      PickerCapture(
        key: _key(1),
        kind: LibraryAssetKind.photo,
        created: DateTime(2026, 11, 20),
      ),
    );
    final second = GalleryCaptures.itemOf(
      PickerCapture(
        key: _key(2),
        kind: LibraryAssetKind.video,
        created: DateTime(2026, 11, 21),
      ),
    );
    selection
      ..toggle(second)
      ..toggle(AttachItems.photo('picked'))
      ..toggle(first);
    final removed = <MediaKey$Local>[];
    captures = GalleryCaptures(
      selection: selection,
      release: released.add,
      onRemoved: removed.add,
    )..restore();
    expect(captures.list.value.map((c) => (c.key, c.kind)), [
      (_key(1), LibraryAssetKind.photo),
      (_key(2), LibraryAssetKind.video),
    ]);
    expect(selection.orderOf(second.id), 1);
    captures.remove(_shot(2, video: true));
    expect(removed, [_key(2)]);
    expect(released, [_key(2)]);
  });

  test('a shot is selected last, as local media by its key', () {
    selection.toggle(AttachItems.photo('picked'));
    captures.add(_shot(1, video: true));
    final item = selection.items.last;
    expect(selection.orderOf(item.id), 2);
    expect(item.source, AttachSource.captured(_key(1).encoded));
    expect(item.kind, AttachKind.video);
    expect(item.facts.byteSize, 1001);
  });

  test('a capture the selection refuses stays in the grid, unselected, and '
      'the refusal goes to the host', () {
    selection = AttachSelection(
      policy: const AttachPolicy.android(),
      limits: const AttachLimits(allowedKinds: {AttachKind.photo}),
    );
    captures = GalleryCaptures(
      selection: selection,
      release: released.add,
      onRefused: interactions.add,
    );
    captures.add(_shot(1, video: true));
    expect(selection.isEmpty, isTrue);
    expect(captures.list.value, hasLength(1));
    expect(interactions, [
      const AttachInteraction.refused(AttachRefusal.kindNotAllowed),
    ]);
  });

  test('a shot removed from the camera strip leaves the list and the '
      'selection, and its bytes go', () {
    final shot = _shot(1);
    captures
      ..add(shot)
      ..add(_shot(2));
    captures.remove(shot);
    expect(captures.list.value.map((c) => c.key), [_key(2)]);
    expect(selection.contains(GalleryCaptures.idOf(_key(1))), isFalse);
    expect(selection.contains(GalleryCaptures.idOf(_key(2))), isTrue);
    expect(released, [_key(1)]);
  });

  test('the sheet going without a send releases every capture and clears '
      'the list', () {
    captures
      ..add(_shot(1))
      ..add(_shot(2));
    captures.discard();
    expect(released, [_key(1), _key(2)]);
    expect(captures.list.value, isEmpty);
  });

  test('a send keeps what it carries and releases the rest', () {
    captures
      ..add(_shot(1))
      ..add(_shot(2));
    captures.discard(sent: {GalleryCaptures.idOf(_key(2))});
    expect(released, [_key(1)]);
  });

  group('the shots a send saves to the gallery', () {
    AttachItem sentOf(int n, {AttachTimer? timer}) => GalleryCaptures.itemOf(
      captures.captureOf(_key(n))!,
    ).copyWith(timer: timer);

    List<MediaKey$Local> keys(Iterable<PickerCapture> list) => [
      for (final c in list) c.key,
    ];

    setUp(() {
      captures
        ..add(_shot(1))
        ..add(_shot(2, video: true))
        ..add(_shot(3));
      // The third is taken off the selection: unsent, still held.
      selection.remove(GalleryCaptures.idOf(_key(3)));
    });

    test('Android: every shot the open holds, sent or not, on a send from '
        'the camera; none on a send from the sheet', () {
      final sent = [sentOf(1), sentOf(2)];
      expect(
        keys(
          captures.toSave(
            CaptureGallerySave.everyCaptureOnCameraSend,
            sent: sent,
            fromCamera: true,
          ),
        ),
        [_key(1), _key(2), _key(3)],
      );
      expect(
        captures.toSave(
          CaptureGallerySave.everyCaptureOnCameraSend,
          sent: sent,
          fromCamera: false,
        ),
        isEmpty,
      );
    });

    test('iOS: the shots the send carries, wherever it was pressed', () {
      for (final fromCamera in [true, false]) {
        expect(
          keys(
            captures.toSave(
              CaptureGallerySave.sentCaptures,
              sent: [sentOf(2), AttachItems.photo('library')],
              fromCamera: fromCamera,
            ),
          ),
          [_key(2)],
        );
      }
    });

    test('a shot sent with a timer is never saved; none on a policy that '
        'saves none', () {
      final sent = [sentOf(1, timer: const AttachTimer.once()), sentOf(2)];
      for (final rule in [
        CaptureGallerySave.everyCaptureOnCameraSend,
        CaptureGallerySave.sentCaptures,
      ]) {
        expect(
          keys(captures.toSave(rule, sent: sent, fromCamera: true)),
          isNot(contains(_key(1))),
        );
      }
      expect(
        captures.toSave(CaptureGallerySave.none, sent: sent, fromCamera: true),
        isEmpty,
      );
    });

    test('an unsent shot being saved is held past the discard and released '
        'once its save is done', () {
      captures.discard(
        sent: {GalleryCaptures.idOf(_key(1))},
        saving: {_key(3)},
      );
      expect(released, [_key(2)]);
      captures.saveDone(_key(3));
      expect(released, [_key(2), _key(3)]);
      // A sent shot's bytes stay for its upload, saved or not.
      captures.saveDone(_key(1));
      expect(released, [_key(2), _key(3)]);
    });
  });

  test("the grid's selection reads a capture's key: checked, numbered, "
      'toggled', () {
    final library = FakeMediaLibrary(assets: 3);
    addTearDown(library.dispose);
    final picker = AttachPickerSelection(
      selection: selection,
      source: library,
      captures: captures,
    );
    selection.toggle(AttachItems.photo('picked'));
    captures.add(_shot(1));
    expect(picker.keys, contains(_key(1)));
    expect(picker.orderOf(_key(1)), 2);
    expect(picker.toggle(_key(1)), isA<PickerToggle$Deselected>());
    expect(picker.orderOf(_key(1)), isNull);
    expect(
      picker.toggle(_key(1)),
      isA<PickerToggle$Selected>().having((t) => t.order, 'order', 2),
    );
  });

  test('a capture is prepared from its file in the capture cache, the '
      'lease released after', () async {
    final released = <String>[];
    final inputs = <String>[];
    final preparation = AttachPreparation(
      prepare: (input, intent) async {
        inputs.add(input.path);
        return const PreparedMedia(
          kind: PreparedKind.photo,
          path: '/out.jpg',
          isOriginal: false,
          byteSize: 1,
        );
      },
      capturedFile: (key) async => (
        path: '/store/${key.uuid}',
        release: () async => released.add(key.uuid),
      ),
    );
    captures.add(_shot(1));
    final done = await preparation.prepareAll(
      SendRequest(items: selection.items, caption: RichText.empty),
    );
    expect(inputs, ['/store/${_key(1).uuid}']);
    expect(released, [_key(1).uuid]);
    expect(done.keys, [GalleryCaptures.idOf(_key(1))]);
  });

  test('a capture with no file to lease is left out', () async {
    final preparation = AttachPreparation(
      prepare: (input, intent) async => fail('nothing to prepare'),
      capturedFile: (key) async => null,
    );
    captures.add(_shot(1));
    final done = await preparation.prepareAll(
      SendRequest(items: selection.items, caption: RichText.empty),
    );
    expect(done, isEmpty);
  });

  group('the capture flow (the camera, its viewer, back)', () {
    test("the session's shots stay off the strip until add-photo; then "
        'they and each later shot show, oldest first', () {
      captures
        ..cameraOpened()
        ..add(_shot(1));
      expect(captures.shots.value, isEmpty, reason: 'no layout change yet');
      expect(captures.list.value, hasLength(1));
      captures.addMore();
      expect(captures.shots.value.map((s) => s.key), [_key(1)]);
      captures.add(_shot(2, video: true));
      expect(captures.shots.value.map((s) => s.key), [_key(1), _key(2)]);
      captures.remove(_shot(1));
      expect(captures.shots.value.map((s) => s.key), [_key(2)]);
      captures.discard();
      expect(captures.shots.value, isEmpty);
    });

    test('a later camera session shows its shots at once while the strip '
        'already shows kept ones', () {
      captures
        ..cameraOpened()
        ..add(_shot(1))
        ..addMore()
        ..cameraClosed()
        ..cameraOpened()
        ..add(_shot(2));
      expect(captures.shots.value.map((s) => s.key), [_key(1), _key(2)]);
    });

    test('back discards the hidden shots too: the strip stays empty', () {
      captures
        ..cameraOpened()
        ..add(_shot(1))
        ..viewerClosed();
      expect(captures.shots.value, isEmpty);
      expect(captures.list.value, isEmpty);
      expect(released, [_key(1)]);
    });

    test('the first shot marks the taking cancellable; back from its viewer '
        'discards it from the captures, the shots, the selection and the '
        'cache', () {
      captures.add(_shot(1));
      expect(captures.cancelTakingPhotos, isTrue);
      captures.viewerClosed();
      expect(captures.list.value, isEmpty);
      expect(captures.shots.value, isEmpty);
      expect(selection.items, isEmpty);
      expect(released, [_key(1)]);
      expect(captures.cancelTakingPhotos, isFalse);
    });

    test('back from the counter discards every shot of the camera session, '
        'not only a lone one', () {
      captures
        ..cameraOpened()
        ..add(_shot(1))
        ..addMore()
        ..add(_shot(2))
        ..add(_shot(3, video: true))
        ..viewerOpenedFromCamera()
        ..viewerClosed();
      expect(captures.shots.value, isEmpty);
      expect(captures.list.value, isEmpty);
      expect(selection.items, isEmpty);
      expect(released, [_key(1), _key(2), _key(3)]);
    });

    test("an earlier camera session's shots stay: only this session's go", () {
      captures
        ..cameraOpened()
        ..add(_shot(1))
        ..addMore()
        ..cameraClosed()
        ..cameraOpened()
        // Not the open's first shot: no viewer opens on it.
        ..add(_shot(2))
        ..viewerOpenedFromCamera()
        ..viewerClosed();
      expect(captures.shots.value.map((s) => s.key), [_key(1)]);
      expect(selection.items, hasLength(1));
      expect(released, [_key(2)]);
    });

    test('add-photo, then more shots: back without the counter keeps them '
        'all', () {
      captures
        ..cameraOpened()
        ..add(_shot(1))
        ..addMore()
        ..add(_shot(2))
        ..viewerClosed();
      expect(captures.shots.value, hasLength(2));
      expect(released, isEmpty);
    });

    test('add-photo clears the mark: back after it keeps the one shot', () {
      captures
        ..add(_shot(1))
        ..addMore()
        ..viewerClosed();
      expect(captures.shots.value, hasLength(1));
      expect(selection.items, hasLength(1));
      expect(released, isEmpty);
    });

    test('the counter over one shot marks it cancellable again', () {
      captures
        ..add(_shot(1))
        ..addMore()
        ..viewerOpenedFromCamera()
        ..viewerClosed();
      expect(captures.shots.value, isEmpty);
      expect(released, [_key(1)]);
    });

    test('a shot the user unchecked is still the one back discards', () {
      captures.add(_shot(1));
      selection.remove(GalleryCaptures.idOf(_key(1)));
      captures.viewerClosed();
      expect(captures.shots.value, isEmpty);
      expect(released, [_key(1)]);
    });
  });

  group("a recording's poster", () {
    late List<CameraShot> asked;
    late Completer<MediaKey$Local?> kept;

    setUp(() {
      asked = [];
      kept = Completer();
      captures.dispose();
      captures = GalleryCaptures(
        selection: selection,
        release: released.add,
        keepPoster: (shot) {
          asked.add(shot);
          return kept.future;
        },
      );
    });

    test('a recording lands once its poster is kept, as its thumbnail; a '
        'photo after it waits its turn', () async {
      captures
        ..add(_shot(1, video: true, poster: '/gone/1.jpg'))
        ..add(_shot(2));
      expect(asked.map((s) => s.key), [_key(1)]);
      expect(captures.list.value, isEmpty, reason: 'in the order taken');
      kept.complete(_key(91));
      await pumpEventQueue();
      expect(captures.list.value.map((c) => c.key), [_key(1), _key(2)]);
      expect(captures.list.value.first.thumbnail, _key(91));
      expect(captures.list.value.last.thumbnail, isNull);
      expect(selection.items, hasLength(2));
    });

    test('a photo, or a recording with no poster, asks for none', () {
      captures
        ..add(_shot(1))
        ..add(_shot(2, video: true));
      expect(asked, isEmpty);
      expect(captures.list.value, hasLength(2));
    });

    test(
      'the poster goes with its capture: a removal, a discard, back',
      () async {
        captures.add(_shot(1, video: true, poster: '/gone/1.jpg'));
        kept.complete(_key(91));
        await pumpEventQueue();
        captures.remove(_shot(1, video: true));
        expect(released, [_key(1), _key(91)]);
      },
    );

    test(
      'a poster kept after the sheet went is released with its shot',
      () async {
        captures
          ..add(_shot(1, video: true, poster: '/gone/1.jpg'))
          ..discard();
        kept.complete(_key(91));
        await pumpEventQueue();
        expect(captures.list.value, isEmpty);
        expect(released, containsAll([_key(1), _key(91)]));
      },
    );

    test(
      'a poster that fails leaves the recording without a thumbnail',
      () async {
        captures.add(_shot(1, video: true, poster: '/gone/1.jpg'));
        kept.completeError(StateError('no room'));
        await pumpEventQueue();
        expect(captures.list.value.single.thumbnail, isNull);
      },
    );

    group('picks mixed with library items, as the preview reads them', () {
      late FakeMediaLibrary library;
      late AttachPickerSelection picker;
      MediaKey libraryKey(int i) =>
          LibraryKeys.keyOf(FakeMediaLibrary.assetAt(i).id);

      setUp(() async {
        library = FakeMediaLibrary(assets: 6);
        picker = AttachPickerSelection(
          selection: selection,
          source: library,
          captures: captures,
        );
        // The grid pages the album through the picker's library.
        await picker.library.page(
          FakeMediaLibrary.allMedia,
          offset: 0,
          limit: 6,
        );
        picker.toggle(libraryKey(0));
        captures.add(_shot(1, video: true, poster: '/gone/1.jpg'));
        kept.complete(_key(91));
        await pumpEventQueue();
        picker.toggle(libraryKey(3));
        captures.add(_shot(2));
      });

      tearDown(() => library.dispose());

      test('the order runs over library items and captures alike', () {
        expect(picker.keys, [libraryKey(0), _key(1), libraryKey(3), _key(2)]);
      });

      test("a capture's asset carries its thumbnail: a recording's poster, "
          "a photo's own key", () {
        final video = picker.assetOf(_key(1))!;
        expect(PickerCaptureKeys.isCapture(video), isTrue);
        expect(PickerCaptureKeys.keyOf(video), _key(1));
        expect(PickerCaptureKeys.thumbnailKeyOf(video, 200), _key(91));
        expect(video.duration, const Duration(seconds: 3));
        final photo = picker.assetOf(_key(2))!;
        expect(PickerCaptureKeys.thumbnailKeyOf(photo, 200), _key(2));
        expect(picker.assetOf(libraryKey(3)), FakeMediaLibrary.assetAt(3));
      });

      test('a move takes the place among all the picks, captures '
          'included', () {
        picker.move(_key(2), 0);
        expect(picker.keys, [_key(2), libraryKey(0), _key(1), libraryKey(3)]);
        picker.move(libraryKey(0), 3);
        expect(picker.keys, [_key(2), _key(1), libraryKey(3), libraryKey(0)]);
        picker.move(_key(1), 2);
        expect(picker.keys, [_key(2), libraryKey(3), _key(1), libraryKey(0)]);
      });

      test('a file keeps its place while the picks move around it', () {
        selection.toggle(AttachItems.file('file'));
        picker.move(_key(2), 0);
        expect(picker.keys, [_key(2), libraryKey(0), _key(1), libraryKey(3)]);
        expect(selection.items.last.id, AttachItems.file('file').id);
      });

      test("the viewer's album holds every pick in order, so a pick opens "
          'at its own place', () async {
        final page = await picker.library.page(
          AttachPickerSelection.selectedAlbum,
          offset: 0,
          limit: 10,
        );
        expect([
          for (final asset in page.assets) PickerCaptureKeys.keyOf(asset),
        ], picker.keys);
        for (final (i, key) in picker.keys.indexed) {
          expect(picker.selectedIndexOf(key), i);
        }
        expect(picker.selectedAlbumNow.count, 4);
      });
    });
  });
}
